using System;
using System.Diagnostics;
using System.IO;
using System.Threading.Tasks;
using PdfSharp.Drawing;
using PdfSharp.Pdf;
using PdfSharp.Fonts;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.CrossCutting;

namespace EscPosDummyPrinter.Data
{
    public interface IPdfGenerator
    {
        Task<PdfGenerationResult> GeneratePdfAsync(ProcessedText text, PdfSettings settings, string jobId);
        void SetLayout(PdfSettings layout);
    }

    public class PdfGenerator : IPdfGenerator
    {
        private readonly ILogger _logger;
        private PdfSettings _currentSettings;
        private static bool _fontResolverInitialized = false;

        public PdfGenerator(ILogger logger)
        {
            _logger = logger ?? throw new ArgumentNullException(nameof(logger));
            InitializeFontResolver();
        }

        private void InitializeFontResolver()
        {
            if (!_fontResolverInitialized)
            {
                try
                {
                    // グローバルフォントリゾルバーを設定
                    GlobalFontSettings.FontResolver = new JapaneseFontResolver(_logger);
                    _fontResolverInitialized = true;
                    _logger.LogInfo("日本語フォントリゾルバーを初期化しました", component: "PdfGenerator");
                }
                catch (Exception ex)
                {
                    _logger.LogError("フォントリゾルバー初期化エラー", ex, component: "PdfGenerator");
                }
            }
        }

        public void SetLayout(PdfSettings layout)
        {
            _currentSettings = layout ?? throw new ArgumentNullException(nameof(layout));
        }

        public async Task<PdfGenerationResult> GeneratePdfAsync(ProcessedText text, PdfSettings settings, string jobId)
        {
            var stopwatch = Stopwatch.StartNew();

            try
            {
                _logger.LogInfo($"PDF生成開始", jobId: jobId, component: "PdfGenerator");

                if (text == null || string.IsNullOrEmpty(text.Content))
                {
                    return PdfGenerationResult.CreateFailure(new ArgumentException("テキストが空です"));
                }

                var result = await Task.Run(() => GeneratePdfInternal(text, settings, jobId));
                stopwatch.Stop();

                if (result.Success)
                {
                    result.ProcessingTime = stopwatch.Elapsed;
                    _logger.LogInfo($"PDF生成完了",
                        jobId: jobId,
                        component: "PdfGenerator",
                        properties: new System.Collections.Generic.Dictionary<string, object>
                        {
                            { "OutputFile", result.OutputFilePath },
                            { "FileSize", result.FileSizeBytes },
                            { "PageCount", result.PageCount },
                            { "ProcessingTimeMs", result.ProcessingTime.TotalMilliseconds }
                        });
                }

                return result;
            }
            catch (Exception ex)
            {
                stopwatch.Stop();
                _logger.LogError("PDF生成エラー", ex, jobId: jobId, component: "PdfGenerator");
                return PdfGenerationResult.CreateFailure(ex);
            }
        }

        private PdfGenerationResult GeneratePdfInternal(ProcessedText text, PdfSettings settings, string jobId)
        {
            try
            {
                // 日本語フォントリゾルバーを初期化
                InitializeFontResolver();

                // PDF文書の作成
                var document = new PdfDocument();
                document.Info.Title = $"Receipt - {jobId}";
                document.Info.Creator = "ESC/POS Dummy Printer";
                document.Info.CreationDate = DateTime.Now;

                // ページサイズの設定（80mm幅をポイントに変換）
                var pageWidth = XUnit.FromMillimeter(settings.PageWidthMm);
                var pageHeight = XUnit.FromMillimeter(297); // A4高さをベース
                var margin = XUnit.FromMillimeter(settings.MarginMm);

                // 日本語対応フォント設定（強制的にIPAexGothicを使用）
                string fontFamily = "IPAexGothic"; // 確実に日本語フォントを使用
                _logger.LogInfo($"使用フォント: {fontFamily} (元: {settings.FontFamily}) - 強制日本語フォント", component: "PdfGenerator", jobId: jobId);

                // フォントリゾルバーが正しく動作しているか確認
                XFont font;
                try
                {
                    font = new XFont(fontFamily, settings.FontSize, XFontStyle.Regular);
                    _logger.LogInfo($"フォント作成成功: {fontFamily} ({settings.FontSize}pt)", component: "PdfGenerator", jobId: jobId);
                }
                catch (Exception fontEx)
                {
                    _logger.LogError($"フォント作成エラー: {fontFamily}", fontEx, component: "PdfGenerator", jobId: jobId);
                    // フォールバック：システム標準フォントを試行
                    font = new XFont("Arial", settings.FontSize, XFontStyle.Regular);
                }

                var lineHeight = font.Height * 1.2; // 行間を少し広く

                // テキストを行に分割
                var lines = text.Content.Split(new[] { '\r', '\n' }, StringSplitOptions.None);
                var linesPerPage = (int)((pageHeight - margin * 2) / lineHeight);

                int currentPage = 0;
                int currentLine = 0;

                while (currentLine < lines.Length)
                {
                    // 新しいページを作成
                    var page = document.AddPage();
                    page.Width = pageWidth;
                    page.Height = pageHeight;

                    var gfx = XGraphics.FromPdfPage(page);

                    try
                    {
                        // ヘッダー描画（ページ情報）
                        var headerY = margin.Point;
                        if (currentPage > 0 || text.TotalPages > 1)
                        {
                            var headerFont = new XFont(fontFamily, settings.FontSize * 0.8, XFontStyle.Regular);
                            var headerText = $"Page {currentPage + 1} - Job: {jobId}";
                            gfx.DrawString(headerText, headerFont, XBrushes.Gray, margin, headerY);
                            headerY += lineHeight;
                        }

                        // テキスト内容の描画
                        var currentY = headerY + margin.Point;
                        int linesOnPage = 0;

                        while (currentLine < lines.Length && linesOnPage < linesPerPage)
                        {
                            var line = lines[currentLine];

                            // ページ区切りマーカーの特別処理
                            if (line.Contains("--- ページ区切り ---"))
                            {
                                // ページ区切りは確実に日本語フォントで表示
                                var separatorFont = new XFont(fontFamily, settings.FontSize, XFontStyle.Bold);
                                _logger.LogDebug($"ページ区切り描画: {line} (フォント: {fontFamily})", component: "PdfGenerator", jobId: jobId);
                                gfx.DrawString(line, separatorFont, XBrushes.DarkBlue, margin, currentY);
                                currentY += lineHeight * 1.5; // 区切り線は少し間隔を広く
                                currentLine++;
                                linesOnPage++;
                                break; // ページ区切り後は新しいページに
                            }

                            // 通常のテキスト行
                            if (!string.IsNullOrEmpty(line))
                            {
                                // 日本語文字が含まれているかチェック
                                bool containsJapanese = System.Text.RegularExpressions.Regex.IsMatch(line, @"[\u3040-\u309F\u30A0-\u30FF\u4E00-\u9FAF]");
                                if (containsJapanese)
                                {
                                    _logger.LogDebug($"日本語テキスト描画: {line.Substring(0, Math.Min(20, line.Length))}... (フォント: {fontFamily})", component: "PdfGenerator", jobId: jobId);
                                }

                                // 長い行の自動折り返しチェック
                                if (NeedsWrapping(line, settings.ColumnsPerLine))
                                {
                                    var wrappedLines = WrapLongLine(line, settings.ColumnsPerLine);
                                    foreach (var wrappedLine in wrappedLines)
                                    {
                                        if (linesOnPage >= linesPerPage) break;

                                        gfx.DrawString(wrappedLine, font, XBrushes.Black, margin, currentY);
                                        currentY += lineHeight;
                                        linesOnPage++;
                                    }
                                }
                                else
                                {
                                    gfx.DrawString(line, font, XBrushes.Black, margin, currentY);
                                    currentY += lineHeight;
                                    linesOnPage++;
                                }
                            }
                            else
                            {
                                // 空行
                                currentY += lineHeight;
                                linesOnPage++;
                            }

                            currentLine++;
                        }

                        // フッター描画（タイムスタンプ）
                        var footerY = pageHeight.Point - margin.Point;
                        var footerFont = new XFont(fontFamily, settings.FontSize * 0.8, XFontStyle.Regular);
                        var timestamp = DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss");
                        gfx.DrawString($"Generated: {timestamp}", footerFont, XBrushes.Gray, margin, footerY);
                    }
                    finally
                    {
                        gfx.Dispose();
                    }

                    currentPage++;
                }

                // ファイル保存
                var outputPath = GenerateOutputPath(jobId);
                EnsureDirectoryExists(Path.GetDirectoryName(outputPath));

                document.Save(outputPath);
                document.Close();

                var fileInfo = new FileInfo(outputPath);
                _logger.LogInfo($"PDFファイル保存完了: {outputPath} ({fileInfo.Length} bytes)", component: "PdfGenerator", jobId: jobId);
                
                return PdfGenerationResult.CreateSuccess(
                    outputPath,
                    fileInfo.Length,
                    currentPage,
                    TimeSpan.Zero);
            }
            catch (Exception ex)
            {
                _logger.LogError("PDF生成内部エラー", ex, component: "PdfGenerator", jobId: jobId);
                return PdfGenerationResult.CreateFailure(ex);
            }
        }

        private string GetJapaneseFontFamily(string originalFontFamily)
        {
            // 日本語フォントマッピング
            var fontMapping = new System.Collections.Generic.Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
            {
                { "Arial", "IPAexGothic" },
                { "MS Gothic", "IPAexGothic" },
                { "MSGothic", "IPAexGothic" },
                { "ＭＳ ゴシック", "IPAexGothic" },
                { "Courier New", "IPAexMincho" },
                { "Times New Roman", "IPAexMincho" }
            };

            if (fontMapping.TryGetValue(originalFontFamily, out string japaneseFontFamily))
            {
                _logger.LogDebug($"フォントマッピング: {originalFontFamily} -> {japaneseFontFamily}", component: "PdfGenerator");
                return japaneseFontFamily;
            }

            // デフォルトは IPAexGothic
            _logger.LogDebug($"デフォルトフォント使用: {originalFontFamily} -> IPAexGothic", component: "PdfGenerator");
            return "IPAexGothic";
        }

        private bool NeedsWrapping(string line, int maxColumns)
        {
            return line.Length > maxColumns;
        }

        private string[] WrapLongLine(string line, int maxColumns)
        {
            var result = new System.Collections.Generic.List<string>();
            int startIndex = 0;

            while (startIndex < line.Length)
            {
                int length = Math.Min(maxColumns, line.Length - startIndex);

                // 単語境界での分割を試行
                if (startIndex + length < line.Length)
                {
                    int lastSpace = line.LastIndexOf(' ', startIndex + length, length);
                    if (lastSpace > startIndex)
                    {
                        length = lastSpace - startIndex;
                    }
                }

                result.Add(line.Substring(startIndex, length));
                startIndex += length;

                // スペースをスキップ
                while (startIndex < line.Length && line[startIndex] == ' ')
                {
                    startIndex++;
                }
            }

            return result.ToArray();
        }

        private string GenerateOutputPath(string jobId)
        {
            var timestamp = DateTime.Now.ToString("yyyyMMdd-HHmmss");
            var fileName = $"receipt-{timestamp}-{jobId}.pdf";
            return Path.Combine(@"C:\out", fileName);
        }

        private void EnsureDirectoryExists(string directoryPath)
        {
            if (!Directory.Exists(directoryPath))
            {
                Directory.CreateDirectory(directoryPath);
                _logger.LogInfo($"出力ディレクトリを作成: {directoryPath}", component: "PdfGenerator");
            }
        }
    }
}