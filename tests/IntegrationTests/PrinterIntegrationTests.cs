using System;
using System.Collections.Generic;
using System.Drawing.Printing;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using EscPosDummyPrinter.Network;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.Business;
using EscPosDummyPrinter.Data;
using EscPosDummyPrinter.Tests.TestHelpers;

namespace EscPosDummyPrinter.Tests.IntegrationTests
{
    [TestClass]
    public class PrinterIntegrationTests
    {
        private MockLogger _mockLogger;
        private NetworkSettings _networkSettings;
        private ConnectionManager _connectionManager;
        private TcpServer _tcpServer;
        private const string PRINTER_NAME = "EPSON TM-m30";
        private const int SERVER_PORT = 9100;

        [TestInitialize]
        public void Setup()
        {
            _mockLogger = new MockLogger();

            _networkSettings = new NetworkSettings
            {
                BindAddress = "127.0.0.1",
                Port = SERVER_PORT,
                MaxConnections = 5,
                ConnectionTimeoutMs = 30000
            };

            _connectionManager = new ConnectionManager(_networkSettings, _mockLogger);
            _tcpServer = new TcpServer(_networkSettings, _connectionManager, _mockLogger);
        }

        [TestMethod]
        [TestCategory("IntegrationTests")]
        public async Task PrintToTmM30_ReceivesDataCorrectly()
        {
            // Arrange
            if (!IsPrinterInstalled(PRINTER_NAME))
            {
                Assert.Inconclusive($"プリンター '{PRINTER_NAME}' がインストールされていません。");
                return;
            }

            PrintDataReceivedEventArgs receivedEventArgs = null;
            var eventReceived = new ManualResetEvent(false);
            var pdfGenerated = new ManualResetEvent(false);
            string generatedPdfPath = null;

            // JobProcessorを統合してPDF生成まで実行
            var appSettings = new AppSettings();
            var encodingSettings = new EncodingSettings
            {
                DefaultEncoding = "cp932",
                DetectionOrder = new[] { "cp932", "auto", "utf-8", "cp437" }
            };

            var jobProcessor = new JobProcessor(
                new EscPosParser(_mockLogger, encodingSettings),
                new TextProcessor(_mockLogger),
                new PdfGenerator(_mockLogger),
                new FileManager(_mockLogger),
                _mockLogger
            );

            _tcpServer.PrintDataReceived += async (sender, e) =>
            {
                receivedEventArgs = e;
                eventReceived.Set();

                try
                {
                    // PDF生成まで実行
                    var success = await jobProcessor.ProcessPrintJobAsync(e.Job, appSettings);
                    if (success && !string.IsNullOrEmpty(e.Job.OutputFilePath))
                    {
                        generatedPdfPath = e.Job.OutputFilePath;
                        pdfGenerated.Set();
                    }
                }
                catch (Exception ex)
                {
                    Console.WriteLine($"PDF生成エラー: {ex.Message}");
                }
            };

            await _tcpServer.StartAsync();

            var testText = "=== プリンター統合テスト ===\n" +
                          "日時: " + DateTime.Now.ToString("yyyy/MM/dd HH:mm:ss") + "\n" +
                          "テストデータ: Hello World\n" +
                          "日本語: こんにちは世界\n" +
                          "=== テスト終了 ===\n";

            // Act
            try
            {
                await PrintTextToPrinter(PRINTER_NAME, testText);

                // データ受信を待機
                var eventTriggered = eventReceived.WaitOne(TimeSpan.FromSeconds(10));
                Assert.IsTrue(eventTriggered, "印刷データが受信されませんでした");

                // PDF生成を待機
                var pdfCreated = pdfGenerated.WaitOne(TimeSpan.FromSeconds(15));

                // Assert
                Assert.IsNotNull(receivedEventArgs, "受信イベントが null です");
                Assert.IsNotNull(receivedEventArgs.Job, "PrintJob が null です");
                Assert.IsTrue(receivedEventArgs.Job.TotalBytes > 0, "受信データが空です");

                var receivedText = Encoding.UTF8.GetString(receivedEventArgs.Job.RawData);
                Console.WriteLine($"受信データサイズ: {receivedEventArgs.Job.TotalBytes} bytes");
                Console.WriteLine($"受信テキスト: {receivedText}");

                // PDF生成の確認
                if (pdfCreated && !string.IsNullOrEmpty(generatedPdfPath))
                {
                    Assert.IsTrue(File.Exists(generatedPdfPath), $"PDFファイルが生成されていません: {generatedPdfPath}");
                    var fileInfo = new FileInfo(generatedPdfPath);
                    Assert.IsTrue(fileInfo.Length > 0, "PDFファイルが空です");
                    Console.WriteLine($"PDF生成成功: {generatedPdfPath} ({fileInfo.Length} bytes)");
                }
                else
                {
                    Console.WriteLine("警告: PDF生成がタイムアウトしました");
                }

                // 基本的な内容が含まれているかを確認
                Assert.IsTrue(receivedText.Contains("プリンター統合テスト") ||
                             receivedText.Contains("Hello World"),
                             "期待されるテキストが受信データに含まれていません");
            }
            catch (Exception ex)
            {
                Assert.Fail($"印刷処理中にエラーが発生しました: {ex.Message}");
            }
            finally
            {
                await _tcpServer.StopAsync();
            }
        }

        [TestMethod]
        [TestCategory("IntegrationTests")]
        public async Task PrintEscPosCommands_ReceivesCommandsCorrectly()
        {
            // Arrange
            if (!IsPrinterInstalled(PRINTER_NAME))
            {
                Assert.Inconclusive($"プリンター '{PRINTER_NAME}' がインストールされていません。");
                return;
            }

            PrintDataReceivedEventArgs receivedEventArgs = null;
            var eventReceived = new ManualResetEvent(false);

            _tcpServer.PrintDataReceived += (sender, e) =>
            {
                receivedEventArgs = e;
                eventReceived.Set();
            };

            await _tcpServer.StartAsync();

            // ESC/POS コマンドを含むテストデータ
            var escPosData = new byte[]
            {
                0x1B, 0x40, // ESC @ (初期化)
                0x1B, 0x45, 0x01, // ESC E 1 (強調ON)
                (byte)'E', (byte)'S', (byte)'C', (byte)'/', (byte)'P', (byte)'O', (byte)'S', (byte)' ',
                (byte)'T', (byte)'e', (byte)'s', (byte)'t',
                0x1B, 0x45, 0x00, // ESC E 0 (強調OFF)
                0x0A, // LF
                0x1B, 0x61, 0x01, // ESC a 1 (中央寄せ)
                (byte)'C', (byte)'e', (byte)'n', (byte)'t', (byte)'e', (byte)'r', (byte)' ',
                (byte)'A', (byte)'l', (byte)'i', (byte)'g', (byte)'n',
                0x0A, // LF
                0x1B, 0x61, 0x00, // ESC a 0 (左寄せ)
                0x1D, 0x56, 0x01, // GS V 1 (カット)
            };

            // Act
            try
            {
                await PrintRawDataToPrinter(PRINTER_NAME, escPosData);

                var eventTriggered = eventReceived.WaitOne(TimeSpan.FromSeconds(10));

                // Assert
                Assert.IsTrue(eventTriggered, "ESC/POSデータが受信されませんでした");
                Assert.IsNotNull(receivedEventArgs?.Job);
                Assert.IsTrue(receivedEventArgs.Job.TotalBytes > 0);

                // ESC/POSコマンドが含まれているかを確認
                var rawData = receivedEventArgs.Job.RawData;
                Assert.IsTrue(ContainsEscPosCommands(rawData), "ESC/POSコマンドが受信データに含まれていません");

                Console.WriteLine($"ESC/POS受信データサイズ: {receivedEventArgs.Job.TotalBytes} bytes");
                Console.WriteLine($"ESC/POS受信データ(hex): {BitConverter.ToString(rawData)}");
            }
            catch (Exception ex)
            {
                Assert.Fail($"ESC/POS印刷処理中にエラーが発生しました: {ex.Message}");
            }
            finally
            {
                await _tcpServer.StopAsync();
            }
        }

        [TestMethod]
        [TestCategory("IntegrationTests")]
        public async Task PrintLargeDocument_HandlesCorrectly()
        {
            // Arrange
            if (!IsPrinterInstalled(PRINTER_NAME))
            {
                Assert.Inconclusive($"プリンター '{PRINTER_NAME}' がインストールされていません。");
                return;
            }

            PrintDataReceivedEventArgs receivedEventArgs = null;
            var eventReceived = new ManualResetEvent(false);

            _tcpServer.PrintDataReceived += (sender, e) =>
            {
                receivedEventArgs = e;
                eventReceived.Set();
            };

            await _tcpServer.StartAsync();

            // 大きなレシートデータを作成
            var largeReceipt = CreateLargeReceiptData();

            // Act
            try
            {
                await PrintTextToPrinter(PRINTER_NAME, largeReceipt);

                var eventTriggered = eventReceived.WaitOne(TimeSpan.FromSeconds(15));

                // Assert
                Assert.IsTrue(eventTriggered, "大きなドキュメントの印刷データが受信されませんでした");
                Assert.IsNotNull(receivedEventArgs?.Job);
                Assert.IsTrue(receivedEventArgs.Job.TotalBytes > 1000, "受信データが期待されるサイズより小さいです");

                Console.WriteLine($"大きなドキュメント受信データサイズ: {receivedEventArgs.Job.TotalBytes} bytes");
            }
            catch (Exception ex)
            {
                Assert.Fail($"大きなドキュメントの印刷処理中にエラーが発生しました: {ex.Message}");
            }
            finally
            {
                await _tcpServer.StopAsync();
            }
        }

        private bool IsPrinterInstalled(string printerName)
        {
            try
            {
                foreach (string printer in PrinterSettings.InstalledPrinters)
                {
                    if (printer.Equals(printerName, StringComparison.OrdinalIgnoreCase))
                    {
                        return true;
                    }
                }
                return false;
            }
            catch
            {
                return false;
            }
        }

        private async Task PrintTextToPrinter(string printerName, string text)
        {
            await Task.Run(() =>
            {
                try
                {
                    // UTF-8エンコードされたバイトデータとして直接送信
                    byte[] utf8Bytes = System.Text.Encoding.UTF8.GetBytes(text);
                    PrintRawDataToPrinter(printerName, utf8Bytes).Wait();
                }
                catch (Exception ex)
                {
                    throw new InvalidOperationException($"印刷に失敗しました: {ex.Message}", ex);
                }
            });
        }

        private async Task PrintRawDataToPrinter(string printerName, byte[] data)
        {
            await Task.Run(() =>
            {
                IntPtr hPrinter = IntPtr.Zero;
                try
                {
                    // プリンターを開く
                    if (!OpenPrinter(printerName, out hPrinter, IntPtr.Zero))
                    {
                        throw new InvalidOperationException("プリンターを開けませんでした");
                    }

                    // 印刷ジョブを開始
                    var docInfo = new DOCINFOA
                    {
                        pDocName = "ESC/POS Test Job",
                        pOutputFile = null,
                        pDataType = "RAW"
                    };

                    int jobId = StartDocPrinter(hPrinter, 1, ref docInfo);
                    if (jobId == 0)
                    {
                        throw new InvalidOperationException("印刷ジョブを開始できませんでした");
                    }

                    try
                    {
                        // ページを開始
                        if (!StartPagePrinter(hPrinter))
                        {
                            throw new InvalidOperationException("ページを開始できませんでした");
                        }

                        try
                        {
                            // データを書き込み
                            IntPtr pData = Marshal.AllocHGlobal(data.Length);
                            try
                            {
                                Marshal.Copy(data, 0, pData, data.Length);

                                int bytesWritten;
                                if (!WritePrinter(hPrinter, pData, data.Length, out bytesWritten))
                                {
                                    throw new InvalidOperationException("データの書き込みに失敗しました");
                                }
                            }
                            finally
                            {
                                Marshal.FreeHGlobal(pData);
                            }
                        }
                        finally
                        {
                            EndPagePrinter(hPrinter);
                        }
                    }
                    finally
                    {
                        EndDocPrinter(hPrinter);
                    }
                }
                finally
                {
                    if (hPrinter != IntPtr.Zero)
                    {
                        ClosePrinter(hPrinter);
                    }
                }
            });
        }

        private bool ContainsEscPosCommands(byte[] data)
        {
            // ESC/POSコマンドの存在を確認（ESC 0x1B の存在をチェック）
            for (int i = 0; i < data.Length - 1; i++)
            {
                if (data[i] == 0x1B) // ESC character
                {
                    return true;
                }
            }
            return false;
        }

        private string CreateLargeReceiptData()
        {
            var sb = new StringBuilder();
            sb.AppendLine("================================");
            sb.AppendLine("       大容量レシートテスト      ");
            sb.AppendLine("================================");
            sb.AppendLine($"印刷時刻: {DateTime.Now}");
            sb.AppendLine("--------------------------------");

            // 100行のアイテムを追加
            for (int i = 1; i <= 100; i++)
            {
                sb.AppendLine($"商品{i:D3}: テストアイテム{i} ¥{i * 100:N0}");
            }

            sb.AppendLine("--------------------------------");
            sb.AppendLine("合計: ¥505,000");
            sb.AppendLine("================================");
            sb.AppendLine("ありがとうございました");
            sb.AppendLine("================================");

            return sb.ToString();
        }

        [TestCleanup]
        public void Cleanup()
        {
            if (_tcpServer?.IsRunning == true)
            {
                _tcpServer.StopAsync().Wait();
            }
            _tcpServer?.Dispose();
            _tcpServer = null;
            _connectionManager = null;
            _mockLogger = null;
        }

        #region Windows Print Spooler API

        [DllImport("winspool.drv", CharSet = CharSet.Ansi, SetLastError = true)]
        private static extern bool OpenPrinter(string pPrinterName, out IntPtr phPrinter, IntPtr pDefault);

        [DllImport("winspool.drv", SetLastError = true)]
        private static extern bool ClosePrinter(IntPtr hPrinter);

        [DllImport("winspool.drv", CharSet = CharSet.Ansi, SetLastError = true)]
        private static extern int StartDocPrinter(IntPtr hPrinter, int level, ref DOCINFOA pDocInfo);

        [DllImport("winspool.drv", SetLastError = true)]
        private static extern bool EndDocPrinter(IntPtr hPrinter);

        [DllImport("winspool.drv", SetLastError = true)]
        private static extern bool StartPagePrinter(IntPtr hPrinter);

        [DllImport("winspool.drv", SetLastError = true)]
        private static extern bool EndPagePrinter(IntPtr hPrinter);

        [DllImport("winspool.drv", SetLastError = true)]
        private static extern bool WritePrinter(IntPtr hPrinter, IntPtr pBuf, int cbBuf, out int pcWritten);

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
        private struct DOCINFOA
        {
            public string pDocName;
            public string pOutputFile;
            public string pDataType;
        }

        #endregion
    }
}