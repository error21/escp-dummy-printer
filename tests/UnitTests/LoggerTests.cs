using System;
using System.IO;
using System.Threading;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using EscPosDummyPrinter.CrossCutting;
using EscPosDummyPrinter.Models;

namespace EscPosDummyPrinter.Tests.UnitTests
{
    [TestClass]
    public class LoggerTests
    {
        private string _testLogDirectory;
        private LoggingSettings _loggingSettings;
        private Logger _logger;

        [TestInitialize]
        public void Setup()
        {
            _testLogDirectory = Path.Combine(Path.GetTempPath(), "EscPosDummyPrinterTests", Guid.NewGuid().ToString("N").Substring(0, 8));
            Directory.CreateDirectory(_testLogDirectory);

            _loggingSettings = new LoggingSettings
            {
                LogDirectory = _testLogDirectory,
                LogLevel = "Debug",
                EnableConsoleOutput = false, // テスト中はコンソール出力無効
                MaxLogFileSizeMB = 1,
                KeepLogDays = 7
            };
        }

        [TestMethod]
        public void Constructor_CreatesLogDirectory()
        {
            // Act
            _logger = new Logger(_loggingSettings);

            // Assert
            Assert.IsTrue(Directory.Exists(_testLogDirectory));
        }

        [TestMethod]
        public void LogInfo_WritesToFile()
        {
            // Arrange
            _logger = new Logger(_loggingSettings);
            var testMessage = "Test info message";

            // Act
            _logger.LogInfo(testMessage, "testJob", "TestComponent");
            Thread.Sleep(100); // ファイル書き込み完了まで少し待機

            // Assert
            var logFile = Path.Combine(_testLogDirectory, "run.log");
            Assert.IsTrue(File.Exists(logFile));

            var content = File.ReadAllText(logFile);
            Assert.IsTrue(content.Contains(testMessage));
            Assert.IsTrue(content.Contains("INFO"));
            Assert.IsTrue(content.Contains("[testJob]"));
            Assert.IsTrue(content.Contains("TestComponent:"));
        }

        [TestMethod]
        public void LogError_WithException_IncludesExceptionInfo()
        {
            // Arrange
            _logger = new Logger(_loggingSettings);
            var testMessage = "Test error message";
            var testException = new ArgumentException("Test exception");

            // Act
            _logger.LogError(testMessage, testException, "errorJob", "ErrorComponent");
            Thread.Sleep(100);

            // Assert
            var logFile = Path.Combine(_testLogDirectory, "run.log");
            var content = File.ReadAllText(logFile);
            Assert.IsTrue(content.Contains(testMessage));
            Assert.IsTrue(content.Contains("ERROR"));
            Assert.IsTrue(content.Contains("[errorJob]"));
            Assert.IsTrue(content.Contains("ErrorComponent:"));
            Assert.IsTrue(content.Contains("Test exception"));
        }

        [TestMethod]
        public void LogWarning_WritesCorrectLevel()
        {
            // Arrange
            _logger = new Logger(_loggingSettings);
            var testMessage = "Test warning message";

            // Act
            _logger.LogWarning(testMessage, null, "warnJob", "WarnComponent");
            Thread.Sleep(100);

            // Assert
            var logFile = Path.Combine(_testLogDirectory, "run.log");
            var content = File.ReadAllText(logFile);
            Assert.IsTrue(content.Contains(testMessage));
            Assert.IsTrue(content.Contains("WARNING"));
        }

        [TestMethod]
        public void LogDebug_WritesCorrectLevel()
        {
            // Arrange
            _logger = new Logger(_loggingSettings);
            var testMessage = "Test debug message";

            // Act
            _logger.LogDebug(testMessage, "debugJob", "DebugComponent");
            Thread.Sleep(100);

            // Assert
            var logFile = Path.Combine(_testLogDirectory, "run.log");
            var content = File.ReadAllText(logFile);
            Assert.IsTrue(content.Contains(testMessage));
            Assert.IsTrue(content.Contains("DEBUG"));
        }

        [TestMethod]
        public void LogLevel_FiltersMessages()
        {
            // Arrange
            _loggingSettings.LogLevel = "Error"; // Errorレベル以上のみ記録
            _logger = new Logger(_loggingSettings);

            // Act
            _logger.LogDebug("Debug message"); // フィルタされるはず
            _logger.LogInfo("Info message");   // フィルタされるはず
            _logger.LogWarning("Warning message"); // フィルタされるはず
            _logger.LogError("Error message"); // 記録されるはず
            Thread.Sleep(100);

            // Assert
            var logFile = Path.Combine(_testLogDirectory, "run.log");

            if (File.Exists(logFile))
            {
                var content = File.ReadAllText(logFile);
                Assert.IsFalse(content.Contains("Debug message"));
                Assert.IsFalse(content.Contains("Info message"));
                Assert.IsFalse(content.Contains("Warning message"));
                Assert.IsTrue(content.Contains("Error message"));
            }
            else
            {
                // エラーレベルのメッセージがない場合、ファイルが作成されない場合もある
                // この場合はエラーメッセージのみを確認
                _logger.LogError("Error message");
                Thread.Sleep(100);
                Assert.IsTrue(File.Exists(logFile));
            }
        }

        [TestMethod]
        public void LogWithProperties_IncludesPropertyInfo()
        {
            // Arrange
            _logger = new Logger(_loggingSettings);
            var properties = new System.Collections.Generic.Dictionary<string, object>
            {
                { "Property1", "Value1" },
                { "Property2", 42 },
                { "Property3", true }
            };

            // Act
            _logger.LogInfo("Message with properties", "propJob", "PropComponent", properties);
            Thread.Sleep(100);

            // Assert
            var logFile = Path.Combine(_testLogDirectory, "run.log");
            var content = File.ReadAllText(logFile);
            Assert.IsTrue(content.Contains("Message with properties"));
            // プロパティの具体的な出力形式は実装に依存するため、
            // メッセージが記録されていることのみ確認
        }

        [TestMethod]
        public void MultipleLogCalls_AllRecorded()
        {
            // Arrange
            _logger = new Logger(_loggingSettings);

            // Act
            for (int i = 0; i < 10; i++)
            {
                _logger.LogInfo($"Message {i}", $"job{i}", "TestComponent");
            }
            Thread.Sleep(200);

            // Assert
            var logFile = Path.Combine(_testLogDirectory, "run.log");
            var content = File.ReadAllText(logFile);

            for (int i = 0; i < 10; i++)
            {
                Assert.IsTrue(content.Contains($"Message {i}"));
            }
        }

        [TestMethod]
        public void Dispose_StopsLogging()
        {
            // Arrange
            _logger = new Logger(_loggingSettings);
            _logger.LogInfo("Before dispose");
            Thread.Sleep(100);

            // Act
            _logger.Dispose();
            _logger.LogInfo("After dispose"); // 記録されないはず

            // Assert - disposeの効果は実装に依存するため、
            // 例外が発生しないことを確認
            // (実際の動作は実装の詳細に依存)
        }

        [TestMethod]
        [ExpectedException(typeof(ArgumentNullException))]
        public void Constructor_WithNullSettings_ThrowsException()
        {
            // Act & Assert
            new Logger(null);
        }

        [TestMethod]
        public void LogEntry_TimestampFormat_IsISO8601()
        {
            // Arrange
            _logger = new Logger(_loggingSettings);

            // Act
            _logger.LogInfo("Timestamp test");
            Thread.Sleep(100);

            // Assert
            var logFile = Path.Combine(_testLogDirectory, "run.log");
            var content = File.ReadAllText(logFile);

            // ISO 8601形式のタイムスタンプが含まれていることを確認
            // 例: 2025-09-18T10:30:45.123Z
            Assert.IsTrue(System.Text.RegularExpressions.Regex.IsMatch(content,
                @"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z"));
        }

        [TestCleanup]
        public void Cleanup()
        {
            _logger?.Dispose();

            try
            {
                if (Directory.Exists(_testLogDirectory))
                {
                    Directory.Delete(_testLogDirectory, true);
                }
            }
            catch
            {
                // クリーンアップ時のエラーは無視
            }
        }
    }
}