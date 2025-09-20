using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.CrossCutting;

namespace EscPosDummyPrinter.Business
{
    public interface ITextProcessor
    {
        ProcessedText ProcessCommands(List<ParseResult> commands, System.Text.Encoding encoding);
        string FormatForPdf(ProcessedText text, PdfSettings pdfSettings);
    }

    public class TextProcessor : ITextProcessor
    {
        private readonly ILogger _logger;

        public TextProcessor(ILogger logger)
        {
            _logger = logger ?? throw new ArgumentNullException(nameof(logger));
        }

        public ProcessedText ProcessCommands(List<ParseResult> commands, System.Text.Encoding encoding)
        {
            var processedText = new ProcessedText
            {
                DetectedEncoding = encoding
            };

            var textBuilder = new StringBuilder();
            int currentPosition = 0;

            processedText.AddLog($"テキスト処理開始: {commands.Count} コマンド");

            foreach (var command in commands)
            {
                switch (command.Type)
                {
                    case CommandType.Text:
                        if (!string.IsNullOrEmpty(command.TextContent))
                        {
                            textBuilder.Append(command.TextContent);
                            currentPosition += command.TextContent.Length;
                        }
                        break;

                    case CommandType.LineBreak:
                        var lineBreakCount = Math.Max(1, command.LineBreakCount);
                        for (int i = 0; i < lineBreakCount; i++)
                        {
                            textBuilder.AppendLine();
                            processedText.LineBreaks.Add(currentPosition + i);
                            processedText.TotalLines++;
                        }
                        currentPosition += lineBreakCount;
                        break;

                    case CommandType.PageBreak:
                        textBuilder.AppendLine();
                        textBuilder.AppendLine("--- ページ区切り ---");
                        textBuilder.AppendLine();

                        processedText.PageBreaks.Add(currentPosition);
                        processedText.TotalPages++;
                        processedText.TotalLines += 3;
                        currentPosition += 20; // 区切り文字の概算長
                        break;

                    case CommandType.TabControl:
                        var tabSpaces = command.TextContent ?? "    ";
                        textBuilder.Append(tabSpaces);
                        currentPosition += tabSpaces.Length;
                        break;

                    case CommandType.FormatControl:
                        // 書式制御は無視（ログのみ）
                        _logger.LogDebug($"書式制御をスキップ: {command.Command?.Description}", component: "TextProcessor");
                        break;

                    case CommandType.Barcode:
                    case CommandType.QrCode:
                    case CommandType.Image:
                        // グラフィック要素はテキスト表現で置換
                        var placeholder = GetGraphicsPlaceholder(command.Type);
                        textBuilder.AppendLine(placeholder);
                        processedText.TotalLines++;
                        currentPosition += placeholder.Length + 1;
                        processedText.AddLog($"グラフィック要素を置換: {command.Type}");
                        break;

                    case CommandType.Unknown:
                        _logger.LogWarning($"不明コマンドをスキップ: {command.Command?.Description}", component: "TextProcessor");
                        break;
                }
            }

            processedText.Content = textBuilder.ToString();
            processedText.AddLog($"テキスト処理完了: {processedText.TotalLines}行, {processedText.TotalPages}ページ");

            return processedText;
        }

        public string FormatForPdf(ProcessedText text, PdfSettings pdfSettings)
        {
            if (string.IsNullOrEmpty(text.Content))
                return string.Empty;

            var lines = text.Content.Split(new[] { '\r', '\n' }, StringSplitOptions.None);
            var formattedLines = new List<string>();
            int maxColumns = pdfSettings.ColumnsPerLine;

            _logger.LogDebug($"PDF用テキスト整形開始: {lines.Length}行, 最大{maxColumns}桁", component: "TextProcessor");

            foreach (var line in lines)
            {
                if (string.IsNullOrEmpty(line))
                {
                    formattedLines.Add(string.Empty);
                    continue;
                }

                // 長い行の自動分割
                if (line.Length <= maxColumns)
                {
                    formattedLines.Add(line);
                }
                else
                {
                    var wrappedLines = WrapText(line, maxColumns);
                    formattedLines.AddRange(wrappedLines);
                }
            }

            text.AddLog($"PDF整形完了: {formattedLines.Count}行に調整");
            return string.Join(Environment.NewLine, formattedLines);
        }

        private List<string> WrapText(string text, int maxColumns)
        {
            var wrappedLines = new List<string>();
            int currentIndex = 0;

            while (currentIndex < text.Length)
            {
                int remainingLength = text.Length - currentIndex;
                int lineLength = Math.Min(maxColumns, remainingLength);

                // 単語境界での分割を試行
                if (lineLength < remainingLength)
                {
                    int lastSpaceIndex = text.LastIndexOf(' ', currentIndex + lineLength, lineLength);
                    if (lastSpaceIndex > currentIndex)
                    {
                        lineLength = lastSpaceIndex - currentIndex;
                    }
                }

                string lineText = text.Substring(currentIndex, lineLength);
                wrappedLines.Add(lineText);
                currentIndex += lineLength;

                // スペースをスキップ
                while (currentIndex < text.Length && text[currentIndex] == ' ')
                {
                    currentIndex++;
                }
            }

            return wrappedLines;
        }

        private string GetGraphicsPlaceholder(CommandType type)
        {
            switch (type)
            {
                case CommandType.Barcode:
                    return "[バーコード]";
                case CommandType.QrCode:
                    return "[QRコード]";
                case CommandType.Image:
                    return "[画像]";
                default:
                    return "[グラフィック要素]";
            }
        }

        private int GetDisplayWidth(char c)
        {
            // 日本語文字（全角）は2桁、その他は1桁として計算
            if (c >= 0x3000 && c <= 0x9FAF) // 日本語文字範囲（簡易判定）
            {
                return 2;
            }
            return 1;
        }

        private int CalculateDisplayWidth(string text)
        {
            return text.Sum(GetDisplayWidth);
        }
    }
}