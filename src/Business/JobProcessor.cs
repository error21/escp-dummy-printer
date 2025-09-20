using System;
using System.Threading.Tasks;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.CrossCutting;
using EscPosDummyPrinter.Data;

namespace EscPosDummyPrinter.Business
{
    public interface IJobProcessor
    {
        Task<bool> ProcessPrintJobAsync(PrintJob job, AppSettings settings);
    }

    public class JobProcessor : IJobProcessor
    {
        private readonly IEscPosParser _escPosParser;
        private readonly ITextProcessor _textProcessor;
        private readonly IPdfGenerator _pdfGenerator;
        private readonly IFileManager _fileManager;
        private readonly ILogger _logger;

        public JobProcessor(
            IEscPosParser escPosParser,
            ITextProcessor textProcessor,
            IPdfGenerator pdfGenerator,
            IFileManager fileManager,
            ILogger logger)
        {
            _escPosParser = escPosParser ?? throw new ArgumentNullException(nameof(escPosParser));
            _textProcessor = textProcessor ?? throw new ArgumentNullException(nameof(textProcessor));
            _pdfGenerator = pdfGenerator ?? throw new ArgumentNullException(nameof(pdfGenerator));
            _fileManager = fileManager ?? throw new ArgumentNullException(nameof(fileManager));
            _logger = logger ?? throw new ArgumentNullException(nameof(logger));
        }

        public async Task<bool> ProcessPrintJobAsync(PrintJob job, AppSettings settings)
        {
            try
            {
                _logger.LogInfo($"印刷ジョブ処理開始",
                    jobId: job.JobId,
                    component: "JobProcessor",
                    properties: new System.Collections.Generic.Dictionary<string, object>
                    {
                        { "DataSize", job.TotalBytes },
                        { "ClientEndpoint", job.ClientEndpoint }
                    });

                job.Status = PrintJobStatus.Processing;
                job.AddLog("ESC/POS解析開始");

                // Step 1: ESC/POS データの解析
                var commands = _escPosParser.ParseAllCommands(job.RawData);
                var encoding = _escPosParser.DetectEncoding(job.RawData);

                job.AddLog($"ESC/POS解析完了: {commands.Count}コマンド, エンコーディング: {encoding.EncodingName}");

                _logger.LogDebug($"ESC/POS解析完了",
                    jobId: job.JobId,
                    component: "JobProcessor",
                    properties: new System.Collections.Generic.Dictionary<string, object>
                    {
                        { "CommandCount", commands.Count },
                        { "Encoding", encoding.EncodingName }
                    });

                // Step 2: テキスト処理
                job.AddLog("テキスト処理開始");
                var processedText = _textProcessor.ProcessCommands(commands, encoding);
                var formattedText = _textProcessor.FormatForPdf(processedText, settings.Output.Pdf);

                // 最終的なテキストを更新
                processedText.Content = formattedText;

                job.AddLog($"テキスト処理完了: {processedText.TotalLines}行, {processedText.TotalPages}ページ");

                _logger.LogDebug($"テキスト処理完了",
                    jobId: job.JobId,
                    component: "JobProcessor",
                    properties: new System.Collections.Generic.Dictionary<string, object>
                    {
                        { "TotalLines", processedText.TotalLines },
                        { "TotalPages", processedText.TotalPages }
                    });

                // Step 3: PDF生成
                job.AddLog("PDF生成開始");
                var pdfResult = await _pdfGenerator.GeneratePdfAsync(processedText, settings.Output.Pdf, job.JobId);

                if (!pdfResult.Success)
                {
                    job.MarkFailed(pdfResult.Error);
                    _logger.LogError("PDF生成失敗", pdfResult.Error, jobId: job.JobId, component: "JobProcessor");
                    return false;
                }

                job.AddLog($"PDF生成完了: {pdfResult.OutputFilePath}");
                job.OutputFilePath = pdfResult.OutputFilePath;

                // Step 4: RAWデータ保存（オプション）
                if (settings.Output.SaveRawData)
                {
                    job.AddLog("RAWデータ保存開始");
                    try
                    {
                        var rawDataPath = await _fileManager.SaveRawDataAsync(job.RawData, job.JobId);
                        job.AddLog($"RAWデータ保存完了: {rawDataPath}");
                    }
                    catch (Exception ex)
                    {
                        _logger.LogWarning("RAWデータ保存失敗", ex, jobId: job.JobId, component: "JobProcessor");
                        job.AddLog($"RAWデータ保存失敗: {ex.Message}");
                        // RAWデータ保存の失敗は致命的ではないため処理続行
                    }
                }

                // 処理完了
                job.MarkCompleted(pdfResult.OutputFilePath);

                _logger.LogInfo($"印刷ジョブ処理完了",
                    jobId: job.JobId,
                    component: "JobProcessor",
                    properties: new System.Collections.Generic.Dictionary<string, object>
                    {
                        { "OutputFile", job.OutputFilePath },
                        { "ProcessingTimeMs", (job.CompletedAt - job.ReceivedAt)?.TotalMilliseconds },
                        { "PdfFileSize", pdfResult.FileSizeBytes },
                        { "PdfPageCount", pdfResult.PageCount }
                    });

                return true;
            }
            catch (Exception ex)
            {
                job.MarkFailed(ex);
                _logger.LogError("印刷ジョブ処理エラー", ex, jobId: job.JobId, component: "JobProcessor");
                return false;
            }
        }
    }
}