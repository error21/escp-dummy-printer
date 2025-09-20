using System;
using System.Threading;
using System.Threading.Tasks;
using EscPosDummyPrinter.CrossCutting;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.Network;

namespace EscPosDummyPrinter
{
    class Program
    {
        static async Task Main(string[] args)
        {
            ILogger logger = null;
            ITcpServer tcpServer = null;

            try
            {
                Console.WriteLine("ESC/POS Dummy Printer v1.0");
                Console.WriteLine("Starting virtual printer service...");

                // 設定管理の初期化
                var configManager = new ConfigurationManager();
                var settings = configManager.LoadConfiguration();

                // ログシステムの初期化
                logger = new Logger(settings.Logging);
                logger.LogInfo("ESC/POS Dummy Printer v1.0 起動開始", component: "Main");

                logger.LogInfo($"設定読み込み完了", component: "Config", properties: new System.Collections.Generic.Dictionary<string, object>
                {
                    { "Port", settings.Network.Port },
                    { "OutputDirectory", settings.Output.OutputDirectory },
                    { "LogDirectory", settings.Logging.LogDirectory }
                });

                // TCP通信コンポーネントの初期化
                var connectionManager = new ConnectionManager(settings.Network, logger);
                tcpServer = new TcpServer(settings.Network, connectionManager, logger);

                // 印刷ジョブ処理コンポーネントの初期化
                var escPosParser = new EscPosDummyPrinter.Business.EscPosParser(logger, settings.Encoding);
                var textProcessor = new EscPosDummyPrinter.Business.TextProcessor(logger);
                var pdfGenerator = new EscPosDummyPrinter.Data.PdfGenerator(logger);
                var fileManager = new EscPosDummyPrinter.Data.FileManager(logger);
                var jobProcessor = new EscPosDummyPrinter.Business.JobProcessor(
                    escPosParser, textProcessor, pdfGenerator, fileManager, logger);

                // 出力ディレクトリの確認
                fileManager.EnsureDirectoriesExist(settings.Output);

                // 印刷データ受信イベントの処理
                tcpServer.PrintDataReceived += async (sender, e) =>
                {
                    var job = e.Job;
                    logger.LogInfo($"印刷ジョブを受信しました",
                        jobId: job.JobId,
                        component: "Main",
                        properties: new System.Collections.Generic.Dictionary<string, object>
                        {
                            { "DataSize", job.TotalBytes },
                            { "ClientEndpoint", job.ClientEndpoint }
                        });

                    // ESC/POS解析とPDF生成の実行
                    var success = await jobProcessor.ProcessPrintJobAsync(job, settings);

                    // 統計情報の更新
                    connectionManager.UpdateJobStats(job);

                    if (success)
                    {
                        logger.LogInfo($"印刷ジョブ処理完了",
                            jobId: job.JobId,
                            component: "Main",
                            properties: new System.Collections.Generic.Dictionary<string, object>
                            {
                                { "OutputFile", job.OutputFilePath },
                                { "Status", job.Status.ToString() }
                            });
                    }
                    else
                    {
                        logger.LogError($"印刷ジョブ処理失敗",
                            job.LastError,
                            jobId: job.JobId,
                            component: "Main");
                    }
                };

                // TCPサーバーの開始
                await tcpServer.StartAsync();

                logger.LogInfo("サービス開始完了", component: "Main");
                Console.WriteLine("ESC/POS Dummy Printer サービスが開始されました");
                Console.WriteLine($"ポート {settings.Network.Port} で待機中...");
                Console.WriteLine("Ctrl+C または任意のキーでサービスを停止します");

                // 終了待機
                var cancellationTokenSource = new CancellationTokenSource();
                Console.CancelKeyPress += (sender, e) =>
                {
                    e.Cancel = true;
                    cancellationTokenSource.Cancel();
                };

                try
                {
                    await WaitForExitAsync(cancellationTokenSource.Token);
                }
                catch (OperationCanceledException)
                {
                    // Ctrl+C による正常終了
                }
            }
            catch (Exception ex)
            {
                logger?.LogError("初期化エラー", ex, component: "Main");
                Console.WriteLine($"初期化エラー: {ex.Message}");
            }
            finally
            {
                // クリーンアップ
                if (tcpServer != null)
                {
                    await tcpServer.StopAsync();
                }

                logger?.LogInfo("ESC/POS Dummy Printer 終了", component: "Main");
                logger?.Dispose();

                Console.WriteLine("サービスを停止しました");
            }
        }

        private static async Task WaitForExitAsync(CancellationToken cancellationToken)
        {
            var keyTask = Task.Run(() =>
            {
                Console.ReadKey();
            }, cancellationToken);

            await Task.WhenAny(keyTask, Task.Delay(Timeout.Infinite, cancellationToken));
        }
    }
}