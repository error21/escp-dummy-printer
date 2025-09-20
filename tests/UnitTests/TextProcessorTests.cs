using System;
using System.Collections.Generic;
using System.Text;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using EscPosDummyPrinter.Business;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.Tests.TestHelpers;

namespace EscPosDummyPrinter.Tests.UnitTests
{
    [TestClass]
    public class TextProcessorTests
    {
        private MockLogger _mockLogger;
        private TextProcessor _processor;

        [TestInitialize]
        public void Setup()
        {
            _mockLogger = new MockLogger();
            _processor = new TextProcessor(_mockLogger);
        }

        [TestMethod]
        public void ProcessCommands_WithTextCommands_ConcatenatesText()
        {
            // Arrange
            var commands = new List<ParseResult>
            {
                CreateTextCommand("Hello"),
                CreateTextCommand(" "),
                CreateTextCommand("World")
            };
            var encoding = Encoding.UTF8;

            // Act
            var result = _processor.ProcessCommands(commands, encoding);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual("Hello World", result.Content);
            Assert.AreEqual(encoding, result.DetectedEncoding);
        }

        [TestMethod]
        public void ProcessCommands_WithLineBreaks_AddsNewLines()
        {
            // Arrange
            var commands = new List<ParseResult>
            {
                CreateTextCommand("Line 1"),
                CreateLineBreakCommand(),
                CreateTextCommand("Line 2"),
                CreateLineBreakCommand()
            };
            var encoding = Encoding.UTF8;

            // Act
            var result = _processor.ProcessCommands(commands, encoding);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsTrue(result.Content.Contains("Line 1"));
            Assert.IsTrue(result.Content.Contains("Line 2"));
            Assert.AreEqual(3, result.TotalLines); // 元の1行 + 2つの改行
            Assert.AreEqual(2, result.LineBreaks.Count);
        }

        [TestMethod]
        public void ProcessCommands_WithPageBreaks_AddsPageSeparators()
        {
            // Arrange
            var commands = new List<ParseResult>
            {
                CreateTextCommand("Page 1"),
                CreatePageBreakCommand(),
                CreateTextCommand("Page 2")
            };
            var encoding = Encoding.UTF8;

            // Act
            var result = _processor.ProcessCommands(commands, encoding);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsTrue(result.Content.Contains("Page 1"));
            Assert.IsTrue(result.Content.Contains("--- ページ区切り ---"));
            Assert.IsTrue(result.Content.Contains("Page 2"));
            Assert.AreEqual(2, result.TotalPages);
            Assert.AreEqual(1, result.PageBreaks.Count);
        }

        [TestMethod]
        public void ProcessCommands_WithTabControl_AddsSpaces()
        {
            // Arrange
            var commands = new List<ParseResult>
            {
                CreateTextCommand("Text"),
                CreateTabCommand(),
                CreateTextCommand("Tabbed")
            };
            var encoding = Encoding.UTF8;

            // Act
            var result = _processor.ProcessCommands(commands, encoding);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsTrue(result.Content.Contains("Text    Tabbed"));
        }

        [TestMethod]
        public void ProcessCommands_WithFormatControl_IgnoresCommands()
        {
            // Arrange
            var commands = new List<ParseResult>
            {
                CreateTextCommand("Text"),
                CreateFormatControlCommand(),
                CreateTextCommand("More Text")
            };
            var encoding = Encoding.UTF8;

            // Act
            var result = _processor.ProcessCommands(commands, encoding);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual("TextMore Text", result.Content);
            // 書式制御コマンドが無視されたことをログで確認
            Assert.IsTrue(_mockLogger.HasLogLevel(LogLevel.Debug));
        }

        [TestMethod]
        public void ProcessCommands_WithBarcodeCommands_ReplacesWithPlaceholder()
        {
            // Arrange
            var commands = new List<ParseResult>
            {
                CreateTextCommand("Product:"),
                CreateBarcodeCommand(),
                CreateQrCodeCommand(),
                CreateImageCommand()
            };
            var encoding = Encoding.UTF8;

            // Act
            var result = _processor.ProcessCommands(commands, encoding);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsTrue(result.Content.Contains("Product:"));
            Assert.IsTrue(result.Content.Contains("[バーコード]"));
            Assert.IsTrue(result.Content.Contains("[QRコード]"));
            Assert.IsTrue(result.Content.Contains("[画像]"));
        }

        [TestMethod]
        public void ProcessCommands_WithMultipleLineBreaks_HandlesCorrectly()
        {
            // Arrange
            var commands = new List<ParseResult>
            {
                CreateTextCommand("Text"),
                CreateLineBreakCommand(3) // 3行改行
            };
            var encoding = Encoding.UTF8;

            // Act
            var result = _processor.ProcessCommands(commands, encoding);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual(4, result.TotalLines); // 元の1行 + 3行改行
            Assert.AreEqual(3, result.LineBreaks.Count);
        }

        [TestMethod]
        public void FormatForPdf_WithShortLines_KeepsOriginal()
        {
            // Arrange
            var processedText = new ProcessedText
            {
                Content = "Short line\nAnother short line"
            };
            var pdfSettings = new PdfSettings
            {
                ColumnsPerLine = 42
            };

            // Act
            var result = _processor.FormatForPdf(processedText, pdfSettings);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsTrue(result.Contains("Short line"));
            Assert.IsTrue(result.Contains("Another short line"));
        }

        [TestMethod]
        public void FormatForPdf_WithLongLines_WrapsText()
        {
            // Arrange
            var longLine = "This is a very long line that exceeds the maximum column width and should be wrapped";
            var processedText = new ProcessedText
            {
                Content = longLine
            };
            var pdfSettings = new PdfSettings
            {
                ColumnsPerLine = 20 // 短い行幅でテスト
            };

            // Act
            var result = _processor.FormatForPdf(processedText, pdfSettings);

            // Assert
            Assert.IsNotNull(result);
            var lines = result.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
            Assert.IsTrue(lines.Length > 1); // 複数行に分割されている
            foreach (var line in lines)
            {
                Assert.IsTrue(line.Length <= pdfSettings.ColumnsPerLine);
            }
        }

        [TestMethod]
        public void FormatForPdf_WithEmptyContent_ReturnsEmpty()
        {
            // Arrange
            var processedText = new ProcessedText
            {
                Content = ""
            };
            var pdfSettings = new PdfSettings();

            // Act
            var result = _processor.FormatForPdf(processedText, pdfSettings);

            // Assert
            Assert.AreEqual(string.Empty, result);
        }

        [TestMethod]
        public void ProcessCommands_WithEmptyCommands_ReturnsEmptyContent()
        {
            // Arrange
            var commands = new List<ParseResult>();
            var encoding = Encoding.UTF8;

            // Act
            var result = _processor.ProcessCommands(commands, encoding);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual(string.Empty, result.Content);
            Assert.AreEqual(1, result.TotalLines);
            Assert.AreEqual(1, result.TotalPages);
        }

        // ヘルパーメソッド
        private ParseResult CreateTextCommand(string text)
        {
            return new ParseResult
            {
                Type = CommandType.Text,
                TextContent = text,
                Command = new EscPosCommand { Type = CommandType.Text, TextContent = text }
            };
        }

        private ParseResult CreateLineBreakCommand(int count = 1)
        {
            return new ParseResult
            {
                Type = CommandType.LineBreak,
                LineBreakCount = count,
                Command = new EscPosCommand { Type = CommandType.LineBreak, LineBreakCount = count }
            };
        }

        private ParseResult CreatePageBreakCommand()
        {
            return new ParseResult
            {
                Type = CommandType.PageBreak,
                Command = new EscPosCommand { Type = CommandType.PageBreak }
            };
        }

        private ParseResult CreateTabCommand()
        {
            return new ParseResult
            {
                Type = CommandType.TabControl,
                TextContent = "    ",
                Command = new EscPosCommand { Type = CommandType.TabControl, TextContent = "    " }
            };
        }

        private ParseResult CreateFormatControlCommand()
        {
            return new ParseResult
            {
                Type = CommandType.FormatControl,
                Command = new EscPosCommand { Type = CommandType.FormatControl, Description = "Format control" }
            };
        }

        private ParseResult CreateBarcodeCommand()
        {
            return new ParseResult
            {
                Type = CommandType.Barcode,
                Command = new EscPosCommand { Type = CommandType.Barcode }
            };
        }

        private ParseResult CreateQrCodeCommand()
        {
            return new ParseResult
            {
                Type = CommandType.QrCode,
                Command = new EscPosCommand { Type = CommandType.QrCode }
            };
        }

        private ParseResult CreateImageCommand()
        {
            return new ParseResult
            {
                Type = CommandType.Image,
                Command = new EscPosCommand { Type = CommandType.Image }
            };
        }

        [TestCleanup]
        public void Cleanup()
        {
            _processor = null;
            _mockLogger = null;
        }
    }
}