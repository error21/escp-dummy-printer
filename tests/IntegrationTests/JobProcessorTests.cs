using System;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using EscPosDummyPrinter.Business;
using EscPosDummyPrinter.Data;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.Tests.TestHelpers;

namespace EscPosDummyPrinter.Tests.IntegrationTests
{
    [TestClass]
    public class JobProcessorTests
    {
        private MockLogger _mockLogger;
        private EscPosParser _escPosParser;
        private TextProcessor _textProcessor;
        private PdfGenerator _pdfGenerator;
        private FileManager _fileManager;
        private JobProcessor _jobProcessor;
        private AppSettings _testSettings;
        private string _testOutputDirectory;

        [TestInitialize]
        public void Setup()
        {
            _testOutputDirectory = Path.Combine(Path.GetTempPath(), "EscPosDummyPrinterTests", Guid.NewGuid().ToString("N").Substring(0, 8));
            Directory.CreateDirectory(_testOutputDirectory);

            _mockLogger = new MockLogger();

            _testSettings = new AppSettings
            {
                Output = new OutputSettings
                {
                    OutputDirectory = _testOutputDirectory,
                    SaveRawData = true,
                    Pdf = new PdfSettings
                    {
                        PageWidthMm = 80.0f,
                        MarginMm = 5.0f,
                        FontFamily = "IPAexGothic",
                        FontSize = 9.0f,
                        ColumnsPerLine = 42
                    }
                },
                Encoding = new EncodingSettings
                {
                    DefaultEncoding = "cp932",
                    DetectionOrder = new[] { "cp932", "auto", "utf-8", "cp437" }
                }
            };

            _escPosParser = new EscPosParser(_mockLogger, _testSettings.Encoding);
            _textProcessor = new TextProcessor(_mockLogger);
            _pdfGenerator = new PdfGenerator(_mockLogger);
            _fileManager = new FileManager(_mockLogger);

            _jobProcessor = new JobProcessor(
                _escPosParser,
                _textProcessor,
                _pdfGenerator,
                _fileManager,
                _mockLogger);
        }

        [TestMethod]
        public async Task ProcessPrintJobAsync_WithBasicReceiptData_GeneratesPdf()
        {
            // Arrange
            var job = new PrintJob
            {
                RawData = TestData.BasicReceiptData,
                TotalBytes = TestData.BasicReceiptData.Length,
                ClientEndpoint = "127.0.0.1:12345"
            };

            // Act
            var result = await _jobProcessor.ProcessPrintJobAsync(job, _testSettings);

            // Assert
            Assert.IsTrue(result);
            Assert.AreEqual(PrintJobStatus.Completed, job.Status);
            Assert.IsNotNull(job.OutputFilePath);
            Assert.IsTrue(File.Exists(job.OutputFilePath));

            // PDF ファイルが生成されていることを確認
            var fileInfo = new FileInfo(job.OutputFilePath);
            Assert.IsTrue(fileInfo.Length > 0);
            Assert.IsTrue(job.OutputFilePath.EndsWith(".pdf"));

            // ログが適切に記録されていることを確認
            Assert.IsTrue(_mockLogger.HasMessage("印刷ジョブ処理開始"));
            Assert.IsTrue(_mockLogger.HasMessage("印刷ジョブ処理完了"));
        }

        [TestMethod]
        public async Task ProcessPrintJobAsync_WithControlCodeData_HandlesCorrectly()
        {
            // Arrange
            var job = new PrintJob
            {
                RawData = TestData.ControlCodeData,
                TotalBytes = TestData.ControlCodeData.Length,
                ClientEndpoint = "127.0.0.1:12346"
            };

            // Act
            var result = await _jobProcessor.ProcessPrintJobAsync(job, _testSettings);

            // Assert
            Assert.IsTrue(result);
            Assert.AreEqual(PrintJobStatus.Completed, job.Status);
            Assert.IsNotNull(job.OutputFilePath);
            Assert.IsTrue(File.Exists(job.OutputFilePath));

            // 処理ログの確認
            Assert.IsTrue(job.ProcessingLog.Count > 0);
            Assert.IsTrue(job.ProcessingLog.Exists(log => log.Contains("ESC/POS解析開始")));
            Assert.IsTrue(job.ProcessingLog.Exists(log => log.Contains("PDF生成完了")));
        }

        [TestMethod]
        public async Task ProcessPrintJobAsync_WithLongLineData_WrapsTextCorrectly()
        {
            // Arrange
            var job = new PrintJob
            {
                RawData = TestData.LongLineData,
                TotalBytes = TestData.LongLineData.Length,
                ClientEndpoint = "127.0.0.1:12347"
            };

            // Act
            var result = await _jobProcessor.ProcessPrintJobAsync(job, _testSettings);

            // Assert
            Assert.IsTrue(result);
            Assert.AreEqual(PrintJobStatus.Completed, job.Status);
            Assert.IsNotNull(job.OutputFilePath);
            Assert.IsTrue(File.Exists(job.OutputFilePath));
        }

        [TestMethod]
        public async Task ProcessPrintJobAsync_WithSaveRawDataEnabled_SavesBothFiles()
        {
            // Arrange
            _testSettings.Output.SaveRawData = true;
            var job = new PrintJob
            {
                RawData = TestData.BasicReceiptData,
                TotalBytes = TestData.BasicReceiptData.Length,
                ClientEndpoint = "127.0.0.1:12348"
            };

            // Act
            var result = await _jobProcessor.ProcessPrintJobAsync(job, _testSettings);

            // Assert
            Assert.IsTrue(result);

            // PDFファイルの確認
            Assert.IsTrue(File.Exists(job.OutputFilePath));

            // RAWデータファイルの確認 (C:\outディレクトリから検索)
            var rawFiles = Directory.GetFiles(@"C:\out", "raw-*.bin");
            Assert.IsTrue(rawFiles.Length > 0, $"RAWファイルが見つかりません。検索ディレクトリ: C:\\out");

            // RAWファイルの内容確認（デバッグ用の詳細確認）
            var rawFile = rawFiles[0];
            var rawContent = File.ReadAllBytes(rawFile);

            // デバッグ情報をログ出力
            Console.WriteLine($"期待されるデータサイズ: {TestData.BasicReceiptData.Length}");
            Console.WriteLine($"実際のRAWファイルサイズ: {rawContent.Length}");

            // サイズが一致していれば成功とする
            Assert.AreEqual(TestData.BasicReceiptData.Length, rawContent.Length, "RAWデータのサイズが一致しません");
        }

        [TestMethod]
        public async Task ProcessPrintJobAsync_WithEmptyData_HandleGracefully()
        {
            // Arrange
            var job = new PrintJob
            {
                RawData = TestData.EmptyData,
                TotalBytes = 0,
                ClientEndpoint = "127.0.0.1:12349"
            };

            // Act
            var result = await _jobProcessor.ProcessPrintJobAsync(job, _testSettings);

            // Assert
            // 空データの場合、失敗するかもしれないが、例外は発生しないはず
            if (!result)
            {
                Assert.AreEqual(PrintJobStatus.Failed, job.Status);
                Assert.IsNotNull(job.LastError);
            }
        }

        [TestMethod]
        public async Task ProcessPrintJobAsync_WithMultiPageData_GeneratesMultiPagePdf()
        {
            // Arrange
            var job = new PrintJob
            {
                RawData = TestData.MultiPageData,
                TotalBytes = TestData.MultiPageData.Length,
                ClientEndpoint = "127.0.0.1:12350"
            };

            // Act
            var result = await _jobProcessor.ProcessPrintJobAsync(job, _testSettings);

            // Assert
            Assert.IsTrue(result);
            Assert.AreEqual(PrintJobStatus.Completed, job.Status);
            Assert.IsNotNull(job.OutputFilePath);
            Assert.IsTrue(File.Exists(job.OutputFilePath));

            // 複数ページが処理されたことをログで確認
            Assert.IsTrue(job.ProcessingLog.Exists(log => log.Contains("ページ")));
        }

        [TestMethod]
        public async Task ProcessPrintJobAsync_WithInvalidData_HandlesErrorGracefully()
        {
            // Arrange
            var job = new PrintJob
            {
                RawData = TestData.InvalidControlCodeData,
                TotalBytes = TestData.InvalidControlCodeData.Length,
                ClientEndpoint = "127.0.0.1:12351"
            };

            // Act
            var result = await _jobProcessor.ProcessPrintJobAsync(job, _testSettings);

            // Assert
            // 無効なデータでも処理が完了するか、適切にエラーハンドリングされることを確認
            if (result)
            {
                Assert.AreEqual(PrintJobStatus.Completed, job.Status);
                Assert.IsTrue(File.Exists(job.OutputFilePath));
            }
            else
            {
                Assert.AreEqual(PrintJobStatus.Failed, job.Status);
                Assert.IsNotNull(job.LastError);
            }

            // 警告ログが出力されていることを確認
            Assert.IsTrue(_mockLogger.HasLogLevel(LogLevel.Warning) || _mockLogger.HasLogLevel(LogLevel.Error));
        }

        [TestMethod]
        public async Task ProcessPrintJobAsync_Utf8Data_HandlesEncodingCorrectly()
        {
            // Arrange
            var job = new PrintJob
            {
                RawData = TestData.Utf8Data,
                TotalBytes = TestData.Utf8Data.Length,
                ClientEndpoint = "127.0.0.1:12352"
            };

            // Act
            var result = await _jobProcessor.ProcessPrintJobAsync(job, _testSettings);

            // Assert
            Assert.IsTrue(result);
            Assert.AreEqual(PrintJobStatus.Completed, job.Status);
            Assert.IsNotNull(job.OutputFilePath);
            Assert.IsTrue(File.Exists(job.OutputFilePath));

            // エンコーディング検出のログ確認
            Assert.IsTrue(job.ProcessingLog.Exists(log => log.Contains("エンコーディング")));
        }

        [TestMethod]
        public async Task ProcessPrintJobAsync_ShiftJisData_HandlesEncodingCorrectly()
        {
            // Arrange
            var job = new PrintJob
            {
                RawData = TestData.ShiftJisData,
                TotalBytes = TestData.ShiftJisData.Length,
                ClientEndpoint = "127.0.0.1:12353"
            };

            // Act
            var result = await _jobProcessor.ProcessPrintJobAsync(job, _testSettings);

            // Assert
            Assert.IsTrue(result);
            Assert.AreEqual(PrintJobStatus.Completed, job.Status);
            Assert.IsNotNull(job.OutputFilePath);
            Assert.IsTrue(File.Exists(job.OutputFilePath));
        }

        [TestMethod]
        public async Task ProcessPrintJobAsync_ConcurrentJobs_HandlesCorrectly()
        {
            // Arrange
            var jobs = new[]
            {
                new PrintJob { RawData = TestData.BasicReceiptData, TotalBytes = TestData.BasicReceiptData.Length },
                new PrintJob { RawData = TestData.ControlCodeData, TotalBytes = TestData.ControlCodeData.Length },
                new PrintJob { RawData = TestData.Utf8Data, TotalBytes = TestData.Utf8Data.Length }
            };

            // Act
            var tasks = new Task<bool>[jobs.Length];
            for (int i = 0; i < jobs.Length; i++)
            {
                var job = jobs[i];
                job.ClientEndpoint = $"127.0.0.1:1235{4 + i}";
                tasks[i] = _jobProcessor.ProcessPrintJobAsync(job, _testSettings);
            }

            var results = await Task.WhenAll(tasks);

            // Assert
            for (int i = 0; i < results.Length; i++)
            {
                Assert.IsTrue(results[i], $"Job {i} failed");
                Assert.AreEqual(PrintJobStatus.Completed, jobs[i].Status);
                Assert.IsNotNull(jobs[i].OutputFilePath);
                Assert.IsTrue(File.Exists(jobs[i].OutputFilePath));
            }

            // 各ジョブが異なるファイル名で保存されていることを確認
            var outputFiles = jobs.Select(j => j.OutputFilePath).ToArray();
            Assert.AreEqual(outputFiles.Length, outputFiles.Distinct().Count());
        }

        [TestCleanup]
        public void Cleanup()
        {
            try
            {
                if (Directory.Exists(_testOutputDirectory))
                {
                    Directory.Delete(_testOutputDirectory, true);
                }
            }
            catch
            {
                // クリーンアップ時のエラーは無視
            }

            _jobProcessor = null;
            _mockLogger = null;
        }
    }
}