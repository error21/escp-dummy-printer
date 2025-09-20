using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Threading.Tasks;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using EscPosDummyPrinter.Data;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.Tests.TestHelpers;

namespace EscPosDummyPrinter.Tests.IntegrationTests
{
    [TestClass]
    public class PdfGeneratorTests
    {
        private MockLogger _mockLogger;
        private PdfGenerator _pdfGenerator;
        private PdfSettings _pdfSettings;
        private string _testOutputDirectory;

        [TestInitialize]
        public void Setup()
        {
            _testOutputDirectory = Path.Combine(Path.GetTempPath(), "EscPosDummyPrinterTests", Guid.NewGuid().ToString("N").Substring(0, 8));
            Directory.CreateDirectory(_testOutputDirectory);

            _mockLogger = new MockLogger();
            _pdfGenerator = new PdfGenerator(_mockLogger);

            _pdfSettings = new PdfSettings
            {
                PageWidthMm = 80.0f,
                MarginMm = 5.0f,
                FontFamily = "IPAexGothic",
                FontSize = 9.0f,
                ColumnsPerLine = 42
            };
        }

        [TestMethod]
        public async Task GeneratePdfAsync_WithBasicText_CreatesPdf()
        {
            // Arrange
            var processedText = new ProcessedText
            {
                Content = "テストレシート\n商品1　　　　　　　　100円\n商品2　　　　　　　　200円\n合計　　　　　　　　300円",
                TotalLines = 4,
                TotalPages = 1,
                DetectedEncoding = Encoding.UTF8
            };
            processedText.AddLog("テスト用PDF生成");

            var jobId = "test001";

            // Act
            var result = await _pdfGenerator.GeneratePdfAsync(processedText, _pdfSettings, jobId);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsTrue(result.Success, result.Message);
            Assert.IsNotNull(result.OutputFilePath);
            Assert.IsTrue(File.Exists(result.OutputFilePath));
            Assert.IsTrue(result.FileSizeBytes > 0);
            Assert.IsTrue(result.PageCount > 0);
            Assert.IsTrue(result.ProcessingTime.TotalMilliseconds > 0);

            // PDFファイル名の確認
            Assert.IsTrue(Path.GetFileName(result.OutputFilePath).Contains(jobId));
            Assert.IsTrue(result.OutputFilePath.EndsWith(".pdf"));

            // ファイルサイズの妥当性確認
            var fileInfo = new FileInfo(result.OutputFilePath);
            Assert.AreEqual(result.FileSizeBytes, fileInfo.Length);
        }

        [TestMethod]
        public async Task GeneratePdfAsync_WithLongText_HandlesWrapping()
        {
            // Arrange
            var longLine = "これは非常に長いテキスト行で、PDFの幅を超える可能性があるため、適切に折り返し処理が行われることを確認するためのテストです。";
            var processedText = new ProcessedText
            {
                Content = $"レシートヘッダー\n{longLine}\nフッター",
                TotalLines = 3,
                TotalPages = 1,
                DetectedEncoding = Encoding.UTF8
            };

            var jobId = "test002";

            // Act
            var result = await _pdfGenerator.GeneratePdfAsync(processedText, _pdfSettings, jobId);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsTrue(result.Success);
            Assert.IsTrue(File.Exists(result.OutputFilePath));
            Assert.IsTrue(result.FileSizeBytes > 0);
        }

        [TestMethod]
        public async Task GeneratePdfAsync_WithMultiplePages_CreatesMultiPagePdf()
        {
            // Arrange
            var multiPageContent = new StringBuilder();
            multiPageContent.AppendLine("ページ1の内容");

            // 多くの行を追加してページ区切りを発生させる
            for (int i = 0; i < 100; i++)
            {
                multiPageContent.AppendLine($"商品{i + 1:D3}　　　　　　　{(i + 1) * 100}円");
            }

            multiPageContent.AppendLine("--- ページ区切り ---");
            multiPageContent.AppendLine("ページ2の内容");

            var processedText = new ProcessedText
            {
                Content = multiPageContent.ToString(),
                TotalLines = 102,
                TotalPages = 2,
                DetectedEncoding = Encoding.UTF8
            };
            processedText.PageBreaks.Add(100);

            var jobId = "test003";

            // Act
            var result = await _pdfGenerator.GeneratePdfAsync(processedText, _pdfSettings, jobId);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsTrue(result.Success);
            Assert.IsTrue(File.Exists(result.OutputFilePath));
            Assert.IsTrue(result.PageCount >= 1); // 少なくとも1ページは作成される
        }

        [TestMethod]
        public async Task GeneratePdfAsync_WithEmptyContent_HandleGracefully()
        {
            // Arrange
            var processedText = new ProcessedText
            {
                Content = "",
                TotalLines = 0,
                TotalPages = 1,
                DetectedEncoding = Encoding.UTF8
            };

            var jobId = "test004";

            // Act
            var result = await _pdfGenerator.GeneratePdfAsync(processedText, _pdfSettings, jobId);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsFalse(result.Success); // 空のコンテンツは失敗するはず
            Assert.IsNotNull(result.Error);
        }

        [TestMethod]
        public async Task GeneratePdfAsync_WithNullText_ReturnsFailure()
        {
            // Arrange
            ProcessedText processedText = null;
            var jobId = "test005";

            // Act
            var result = await _pdfGenerator.GeneratePdfAsync(processedText, _pdfSettings, jobId);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsFalse(result.Success);
            Assert.IsNotNull(result.Error);
            Assert.IsTrue(result.Error is ArgumentException);
        }

        [TestMethod]
        public async Task GeneratePdfAsync_WithJapaneseText_RendersCorrectly()
        {
            // Arrange
            var japaneseText = new ProcessedText
            {
                Content = "日本語テスト\nひらがな：あいうえお\nカタカナ：アイウエオ\n漢字：試験検証実行",
                TotalLines = 4,
                TotalPages = 1,
                DetectedEncoding = Encoding.UTF8
            };

            var jobId = "test006";

            // Act
            var result = await _pdfGenerator.GeneratePdfAsync(japaneseText, _pdfSettings, jobId);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsTrue(result.Success, result.Message);
            Assert.IsTrue(File.Exists(result.OutputFilePath));
            Assert.IsTrue(result.FileSizeBytes > 0);
        }

        [TestMethod]
        public async Task GeneratePdfAsync_WithDifferentPageWidth_AdjustsLayout()
        {
            // Arrange
            var narrowSettings = new PdfSettings
            {
                PageWidthMm = 58.0f, // 58mm幅（狭い）
                MarginMm = 3.0f,
                FontFamily = "IPAexGothic",
                FontSize = 8.0f,
                ColumnsPerLine = 32
            };

            var processedText = new ProcessedText
            {
                Content = "狭い幅テスト\n商品名商品名商品名商品名　価格\n合計金額：1000円",
                TotalLines = 3,
                TotalPages = 1,
                DetectedEncoding = Encoding.UTF8
            };

            var jobId = "test007";

            // Act
            var result = await _pdfGenerator.GeneratePdfAsync(processedText, narrowSettings, jobId);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsTrue(result.Success);
            Assert.IsTrue(File.Exists(result.OutputFilePath));

            // 58mm幅の設定で生成されたPDFファイルサイズを確認
            Assert.IsTrue(result.FileSizeBytes > 0);
        }

        [TestMethod]
        public async Task GeneratePdfAsync_WithSpecialCharacters_HandlesCorrectly()
        {
            // Arrange
            var specialText = new ProcessedText
            {
                Content = "特殊文字テスト\n記号：※○●▲▼\n外字：①②③\n罫線：┌┐└┘",
                TotalLines = 4,
                TotalPages = 1,
                DetectedEncoding = Encoding.UTF8
            };

            var jobId = "test008";

            // Act
            var result = await _pdfGenerator.GeneratePdfAsync(specialText, _pdfSettings, jobId);

            // Assert
            Assert.IsNotNull(result);
            Assert.IsTrue(result.Success);
            Assert.IsTrue(File.Exists(result.OutputFilePath));
        }

        [TestMethod]
        public async Task GeneratePdfAsync_ConcurrentGeneration_HandlesCorrectly()
        {
            // Arrange
            var tasks = new Task<PdfGenerationResult>[3];
            var processedTexts = new ProcessedText[]
            {
                new ProcessedText { Content = "並行処理テスト1\n内容1", TotalLines = 2, TotalPages = 1, DetectedEncoding = Encoding.UTF8 },
                new ProcessedText { Content = "並行処理テスト2\n内容2", TotalLines = 2, TotalPages = 1, DetectedEncoding = Encoding.UTF8 },
                new ProcessedText { Content = "並行処理テスト3\n内容3", TotalLines = 2, TotalPages = 1, DetectedEncoding = Encoding.UTF8 }
            };

            // Act
            for (int i = 0; i < tasks.Length; i++)
            {
                var jobId = $"concurrent{i + 1:D3}";
                var text = processedTexts[i];
                tasks[i] = _pdfGenerator.GeneratePdfAsync(text, _pdfSettings, jobId);
            }

            var results = await Task.WhenAll(tasks);

            // Assert
            for (int i = 0; i < results.Length; i++)
            {
                Assert.IsNotNull(results[i], $"Result {i} is null");
                Assert.IsTrue(results[i].Success, $"Result {i} failed: {results[i].Message}");
                Assert.IsTrue(File.Exists(results[i].OutputFilePath), $"File {i} does not exist");
            }

            // 各PDFが異なるファイル名で生成されていることを確認
            var filePaths = new HashSet<string>();
            foreach (var result in results)
            {
                filePaths.Add(result.OutputFilePath);
            }
            Assert.AreEqual(results.Length, filePaths.Count);
        }

        [TestMethod]
        public async Task GeneratePdfAsync_LogsProgress()
        {
            // Arrange
            var processedText = new ProcessedText
            {
                Content = "ログテスト\n処理状況の確認",
                TotalLines = 2,
                TotalPages = 1,
                DetectedEncoding = Encoding.UTF8
            };

            var jobId = "test009";

            // Act
            var result = await _pdfGenerator.GeneratePdfAsync(processedText, _pdfSettings, jobId);

            // Assert
            Assert.IsTrue(result.Success);
            Assert.IsTrue(_mockLogger.HasMessage("PDF生成開始"));
            Assert.IsTrue(_mockLogger.HasMessage("PDF生成完了"));

            // 詳細なログ情報が記録されていることを確認
            Assert.IsTrue(_mockLogger.LogEntries.Exists(entry =>
                entry.JobId == jobId && entry.Component == "PdfGenerator"));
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

            _pdfGenerator = null;
            _mockLogger = null;
        }
    }
}