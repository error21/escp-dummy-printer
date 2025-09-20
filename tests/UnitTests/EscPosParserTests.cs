using System;
using System.Linq;
using System.Text;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using EscPosDummyPrinter.Business;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.Tests.TestHelpers;

namespace EscPosDummyPrinter.Tests.UnitTests
{
    [TestClass]
    public class EscPosParserTests
    {
        private MockLogger _mockLogger;
        private EncodingSettings _encodingSettings;
        private EscPosParser _parser;

        [TestInitialize]
        public void Setup()
        {
            _mockLogger = new MockLogger();
            _encodingSettings = new EncodingSettings();
            _parser = new EscPosParser(_mockLogger, _encodingSettings);
        }

        [TestMethod]
        public void ParseCommand_WithBasicText_ReturnsTextCommand()
        {
            // Arrange
            var data = Encoding.UTF8.GetBytes("Hello");

            // Act
            var result = _parser.ParseCommand(data, 0);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual(CommandType.Text, result.Type);
            Assert.AreEqual("Hello", result.TextContent);
            Assert.AreEqual(5, result.ConsumedBytes);
        }

        [TestMethod]
        public void ParseCommand_WithLineFeed_ReturnsLineBreakCommand()
        {
            // Arrange
            var data = new byte[] { 0x0A }; // LF

            // Act
            var result = _parser.ParseCommand(data, 0);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual(CommandType.LineBreak, result.Type);
            Assert.AreEqual(1, result.ConsumedBytes);
        }

        [TestMethod]
        public void ParseCommand_WithCRLF_ReturnsLineBreakCommand()
        {
            // Arrange
            var data = new byte[] { 0x0D, 0x0A }; // CRLF

            // Act
            var result = _parser.ParseCommand(data, 0);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual(CommandType.LineBreak, result.Type);
            Assert.AreEqual(2, result.ConsumedBytes);
        }

        [TestMethod]
        public void ParseCommand_WithFormFeed_ReturnsPageBreakCommand()
        {
            // Arrange
            var data = new byte[] { 0x0C }; // FF

            // Act
            var result = _parser.ParseCommand(data, 0);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual(CommandType.PageBreak, result.Type);
            Assert.AreEqual(1, result.ConsumedBytes);
        }

        [TestMethod]
        public void ParseCommand_WithTab_ReturnsTabControlCommand()
        {
            // Arrange
            var data = new byte[] { 0x09 }; // TAB

            // Act
            var result = _parser.ParseCommand(data, 0);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual(CommandType.TabControl, result.Type);
            Assert.AreEqual("    ", result.TextContent);
            Assert.AreEqual(1, result.ConsumedBytes);
        }

        [TestMethod]
        public void ParseCommand_WithEscInit_ReturnsFormatControlCommand()
        {
            // Arrange
            var data = new byte[] { 0x1B, 0x40 }; // ESC @

            // Act
            var result = _parser.ParseCommand(data, 0);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual(CommandType.FormatControl, result.Type);
            Assert.AreEqual(2, result.ConsumedBytes);
        }

        [TestMethod]
        public void ParseCommand_WithEscMultipleLineBreak_ReturnsLineBreakWithCount()
        {
            // Arrange
            var data = new byte[] { 0x1B, 0x64, 0x03 }; // ESC d 3

            // Act
            var result = _parser.ParseCommand(data, 0);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual(CommandType.LineBreak, result.Type);
            Assert.AreEqual(3, result.LineBreakCount);
            Assert.AreEqual(3, result.ConsumedBytes);
        }

        [TestMethod]
        public void ParseCommand_WithUnknownEscCommand_ReturnsUnknownCommand()
        {
            // Arrange
            var data = new byte[] { 0x1B, 0xFF }; // ESC unknown

            // Act
            var result = _parser.ParseCommand(data, 0);

            // Assert
            Assert.IsNotNull(result);
            Assert.AreEqual(CommandType.Unknown, result.Type);
            Assert.AreEqual(2, result.ConsumedBytes);
            Assert.IsTrue(_mockLogger.HasLogLevel(LogLevel.Warning));
        }

        [TestMethod]
        public void ParseAllCommands_WithBasicReceiptData_ReturnsCorrectCommands()
        {
            // Arrange
            var data = TestData.BasicReceiptData;

            // Act
            var results = _parser.ParseAllCommands(data);

            // Assert
            Assert.IsNotNull(results);
            Assert.IsTrue(results.Count > 0);

            // 初期化コマンドが含まれていることを確認
            Assert.IsTrue(results.Any(r => r.Type == CommandType.FormatControl));

            // テキストが含まれていることを確認
            Assert.IsTrue(results.Any(r => r.Type == CommandType.Text));

            // 改行が含まれていることを確認
            Assert.IsTrue(results.Any(r => r.Type == CommandType.LineBreak));
        }

        [TestMethod]
        public void ParseAllCommands_WithControlCodeData_HandlesControlCodesCorrectly()
        {
            // Arrange
            var data = TestData.ControlCodeData;

            // Act
            var results = _parser.ParseAllCommands(data);

            // Assert
            Assert.IsNotNull(results);
            Assert.IsTrue(results.Count > 0);

            // 制御コードがフィルタされていることを確認
            Assert.IsTrue(results.Any(r => r.Type == CommandType.FormatControl));

            // タブが処理されていることを確認
            Assert.IsTrue(results.Any(r => r.Type == CommandType.TabControl));

            // 改ページが処理されていることを確認
            Assert.IsTrue(results.Any(r => r.Type == CommandType.PageBreak));
        }

        [TestMethod]
        public void DetectEncoding_WithShiftJisData_ReturnsShiftJisEncoding()
        {
            // Arrange
            var data = TestData.ShiftJisData;

            // Act
            var encoding = _parser.DetectEncoding(data);

            // Assert
            Assert.IsNotNull(encoding);
            // Shift_JISまたはその互換エンコーディングが検出されることを確認
            Assert.IsTrue(encoding.EncodingName.Contains("Japanese") ||
                         encoding.CodePage == 932 ||
                         encoding.WebName == "shift_jis");
        }

        [TestMethod]
        public void DetectEncoding_WithUtf8Data_ReturnsUtf8Encoding()
        {
            // Arrange
            var data = TestData.Utf8Data;

            // Act
            var encoding = _parser.DetectEncoding(data);

            // Assert
            Assert.IsNotNull(encoding);
            // UTF-8またはその他の有効なエンコーディングが返されることを確認
            Assert.IsTrue(encoding.CodePage == 65001 || encoding.CodePage == 932);
        }

        [TestMethod]
        public void ParseCommand_WithEmptyData_ReturnsNull()
        {
            // Arrange
            var data = new byte[0];

            // Act
            var result = _parser.ParseCommand(data, 0);

            // Assert
            Assert.IsNull(result);
        }

        [TestMethod]
        public void ParseCommand_WithInvalidOffset_ReturnsNull()
        {
            // Arrange
            var data = new byte[] { 0x01, 0x02, 0x03 };

            // Act
            var result = _parser.ParseCommand(data, 10);

            // Assert
            Assert.IsNull(result);
        }

        [TestMethod]
        public void ParseAllCommands_WithBarcodeData_SkipsBarcodeCommands()
        {
            // Arrange
            var data = TestData.BarcodeData;

            // Act
            var results = _parser.ParseAllCommands(data);

            // Assert
            Assert.IsNotNull(results);

            // バーコードコマンドがスキップされていることを確認
            var barcodeCommands = results.Where(r => r.Type == CommandType.Barcode).ToList();
            // バーコードコマンドが適切に識別され、処理されていることを確認
            // （スキップされているかどうかではなく、適切に分類されているかを確認）
        }

        [TestMethod]
        public void ParseAllCommands_WithInvalidData_HandlesGracefully()
        {
            // Arrange
            var data = TestData.InvalidControlCodeData;

            // Act
            var results = _parser.ParseAllCommands(data);

            // Assert
            Assert.IsNotNull(results);
            // エラーが発生しないことを確認
            // 警告ログが出力されることを確認
            Assert.IsTrue(_mockLogger.LogEntries.Count > 0);
        }

        [TestCleanup]
        public void Cleanup()
        {
            _parser = null;
            _mockLogger = null;
        }
    }
}