using System;
using System.Collections.Generic;
using System.Net.Sockets;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using EscPosDummyPrinter.Network;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.Tests.TestHelpers;

namespace EscPosDummyPrinter.Tests.IntegrationTests
{
    [TestClass]
    public class TcpServerTests
    {
        private MockLogger _mockLogger;
        private NetworkSettings _networkSettings;
        private ConnectionManager _connectionManager;
        private TcpServer _tcpServer;
        private int _testPort;

        [TestInitialize]
        public void Setup()
        {
            _mockLogger = new MockLogger();
            _testPort = GetAvailablePort();

            _networkSettings = new NetworkSettings
            {
                BindAddress = "127.0.0.1",
                Port = _testPort,
                MaxConnections = 5,
                ConnectionTimeoutMs = 5000
            };

            _connectionManager = new ConnectionManager(_networkSettings, _mockLogger);
            _tcpServer = new TcpServer(_networkSettings, _connectionManager, _mockLogger);
        }

        [TestMethod]
        public async Task StartAsync_BindsToCorrectPort()
        {
            // Act
            await _tcpServer.StartAsync();

            // Assert
            Assert.IsTrue(_tcpServer.IsRunning);
            Assert.IsTrue(_mockLogger.HasMessage("TCPサーバーを開始しました"));

            // クリーンアップ
            await _tcpServer.StopAsync();
        }

        [TestMethod]
        public async Task StartAsync_WhenAlreadyRunning_ThrowsException()
        {
            // Arrange
            await _tcpServer.StartAsync();

            // Act & Assert
            try
            {
                await Assert.ThrowsExceptionAsync<InvalidOperationException>(
                    () => _tcpServer.StartAsync());
            }
            finally
            {
                await _tcpServer.StopAsync();
            }
        }

        [TestMethod]
        public async Task AcceptConnection_ReceivesDataCorrectly()
        {
            // Arrange
            PrintDataReceivedEventArgs receivedEventArgs = null;
            var eventReceived = new ManualResetEvent(false);

            _tcpServer.PrintDataReceived += (sender, e) =>
            {
                receivedEventArgs = e;
                eventReceived.Set();
            };

            await _tcpServer.StartAsync();

            var testData = Encoding.UTF8.GetBytes("Test ESC/POS data");

            // Act
            using (var client = new TcpClient())
            {
                await client.ConnectAsync("127.0.0.1", _testPort);
                var stream = client.GetStream();
                await stream.WriteAsync(testData, 0, testData.Length);
                stream.Close();
            }

            // Wait for event
            var eventTriggered = eventReceived.WaitOne(TimeSpan.FromSeconds(5));

            // Assert
            Assert.IsTrue(eventTriggered, "PrintDataReceived event was not triggered");
            Assert.IsNotNull(receivedEventArgs);
            Assert.IsNotNull(receivedEventArgs.Job);
            Assert.AreEqual(testData.Length, receivedEventArgs.Job.TotalBytes);
            CollectionAssert.AreEqual(testData, receivedEventArgs.Job.RawData);

            // クリーンアップ
            await _tcpServer.StopAsync();
        }

        [TestMethod]
        public async Task MultipleConnections_HandleConcurrently()
        {
            // Arrange
            var receivedJobs = new System.Collections.Concurrent.ConcurrentBag<PrintJob>();
            var eventCount = 0;
            var expectedConnections = 3;
            var allEventsReceived = new ManualResetEvent(false);

            _tcpServer.PrintDataReceived += (sender, e) =>
            {
                receivedJobs.Add(e.Job);
                if (Interlocked.Increment(ref eventCount) == expectedConnections)
                {
                    allEventsReceived.Set();
                }
            };

            await _tcpServer.StartAsync();

            // Act
            var tasks = new Task[expectedConnections];
            for (int i = 0; i < expectedConnections; i++)
            {
                var clientId = i;
                tasks[i] = Task.Run(async () =>
                {
                    var testData = Encoding.UTF8.GetBytes($"Test data from client {clientId}");
                    using (var client = new TcpClient())
                    {
                        await client.ConnectAsync("127.0.0.1", _testPort);
                        var stream = client.GetStream();
                        await stream.WriteAsync(testData, 0, testData.Length);
                        stream.Close();
                    }
                });
            }

            await Task.WhenAll(tasks);
            var allReceived = allEventsReceived.WaitOne(TimeSpan.FromSeconds(10));

            // Assert
            Assert.IsTrue(allReceived, "Not all connections were handled");
            Assert.AreEqual(expectedConnections, receivedJobs.Count);

            // 各ジョブが異なるデータを持っていることを確認
            var jobDataSet = new HashSet<string>();
            foreach (var job in receivedJobs)
            {
                var dataStr = Encoding.UTF8.GetString(job.RawData);
                jobDataSet.Add(dataStr);
            }
            Assert.AreEqual(expectedConnections, jobDataSet.Count);

            // クリーンアップ
            await _tcpServer.StopAsync();
        }

        [TestMethod]
        public async Task StopAsync_StopsServerGracefully()
        {
            // Arrange
            await _tcpServer.StartAsync();
            Assert.IsTrue(_tcpServer.IsRunning);

            // Act
            await _tcpServer.StopAsync();

            // Assert
            Assert.IsFalse(_tcpServer.IsRunning);
            Assert.IsTrue(_mockLogger.HasMessage("TCPサーバーを停止しました"));
        }

        [TestMethod]
        public async Task ConnectionTimeout_HandlesGracefully()
        {
            // Arrange
            _networkSettings.ConnectionTimeoutMs = 1000; // 短いタイムアウト
            var shortTimeoutServer = new TcpServer(_networkSettings, _connectionManager, _mockLogger);

            await shortTimeoutServer.StartAsync();

            // Act
            using (var client = new TcpClient())
            {
                await client.ConnectAsync("127.0.0.1", _testPort);
                // データを送信せずに接続したまま待機
                await Task.Delay(2000); // タイムアウトより長く待機
            }

            // Assert
            // タイムアウトが適切に処理されることを確認
            // 具体的な動作は実装に依存するが、例外が発生しないことを確認
            Assert.IsTrue(shortTimeoutServer.IsRunning);

            // クリーンアップ
            await shortTimeoutServer.StopAsync();
        }

        [TestMethod]
        public async Task LargeDataTransfer_HandlesCorrectly()
        {
            // Arrange
            PrintDataReceivedEventArgs receivedEventArgs = null;
            var eventReceived = new ManualResetEvent(false);

            _tcpServer.PrintDataReceived += (sender, e) =>
            {
                receivedEventArgs = e;
                eventReceived.Set();
            };

            await _tcpServer.StartAsync();

            // 大きなテストデータを作成（10KB）
            var largeData = new byte[10240];
            for (int i = 0; i < largeData.Length; i++)
            {
                largeData[i] = (byte)(i % 256);
            }

            // Act
            using (var client = new TcpClient())
            {
                await client.ConnectAsync("127.0.0.1", _testPort);
                var stream = client.GetStream();
                await stream.WriteAsync(largeData, 0, largeData.Length);
                stream.Close();
            }

            var eventTriggered = eventReceived.WaitOne(TimeSpan.FromSeconds(10));

            // Assert
            Assert.IsTrue(eventTriggered);
            Assert.IsNotNull(receivedEventArgs);
            Assert.AreEqual(largeData.Length, receivedEventArgs.Job.TotalBytes);
            CollectionAssert.AreEqual(largeData, receivedEventArgs.Job.RawData);

            // クリーンアップ
            await _tcpServer.StopAsync();
        }

        [TestMethod]
        public async Task ConnectionManager_TracksConnectionsCorrectly()
        {
            // Arrange
            await _tcpServer.StartAsync();

            var initialStats = _connectionManager.GetConnectionStats();
            var initialTotalConnections = initialStats.TotalConnections;
            var initialActiveConnections = initialStats.ActiveConnections;

            Console.WriteLine($"テスト開始時 - Total: {initialTotalConnections}, Active: {initialActiveConnections}");

            // Act
            using (var client = new TcpClient())
            {
                await client.ConnectAsync("127.0.0.1", _testPort);

                // 接続中の統計を確認
                await Task.Delay(200); // 接続処理完了を待機
                var connectedStats = _connectionManager.GetConnectionStats();
                Console.WriteLine($"接続後 - Total: {connectedStats.TotalConnections}, Active: {connectedStats.ActiveConnections}");

                // 少しデータを送信
                var stream = client.GetStream();
                var data = Encoding.UTF8.GetBytes("test data for connection tracking");
                await stream.WriteAsync(data, 0, data.Length);
                await stream.FlushAsync();
                
                // データ送信後の統計確認
                await Task.Delay(100);
                var afterSendStats = _connectionManager.GetConnectionStats();
                Console.WriteLine($"送信後 - Total: {afterSendStats.TotalConnections}, Active: {afterSendStats.ActiveConnections}");
                
                stream.Close();
            }

            // 接続終了後の統計を確認
            await Task.Delay(1000); // 切断処理完了を待機
            var disconnectedStats = _connectionManager.GetConnectionStats();

            // Assert (詳細なデバッグ情報付き)
            Console.WriteLine($"テスト終了時 - Total: {disconnectedStats.TotalConnections}, Active: {disconnectedStats.ActiveConnections}");

            // 接続が実際に処理されたことを確認（TotalConnectionsが増加）
            Assert.IsTrue(disconnectedStats.TotalConnections > initialTotalConnections,
                $"接続統計が正しく更新されていません。初期: {initialTotalConnections}, 現在: {disconnectedStats.TotalConnections}");

            // アクティブ接続が正しく0に戻ったことを確認
            Assert.AreEqual(initialActiveConnections, disconnectedStats.ActiveConnections,
                $"アクティブ接続数が正しく更新されていません。期待: {initialActiveConnections}, 実際: {disconnectedStats.ActiveConnections}");

            // クリーンアップ
            await _tcpServer.StopAsync();
        }

        [TestMethod]
        public async Task ConnectionManager_TracksMultipleConnectionsCorrectly()
        {
            // Arrange
            await _tcpServer.StartAsync();

            var initialStats = _connectionManager.GetConnectionStats();
            var expectedTotalConnections = initialStats.TotalConnections + 3;

            Console.WriteLine($"多重接続テスト開始 - 初期Total: {initialStats.TotalConnections}, 初期Active: {initialStats.ActiveConnections}");

            // Act - 3つの接続を順次作成
            for (int i = 1; i <= 3; i++)
            {
                using (var client = new TcpClient())
                {
                    await client.ConnectAsync("127.0.0.1", _testPort);
                    await Task.Delay(100); // 接続処理を確実に待つ

                    var stats = _connectionManager.GetConnectionStats();
                    Console.WriteLine($"接続{i}後 - Total: {stats.TotalConnections}, Active: {stats.ActiveConnections}");

                    // 各接続でデータ送信
                    var stream = client.GetStream();
                    var data = Encoding.UTF8.GetBytes($"test data {i}");
                    await stream.WriteAsync(data, 0, data.Length);
                    await stream.FlushAsync();
                    await Task.Delay(50);
                    
                    stream.Close();
                }
                await Task.Delay(200); // 各接続の切断処理を待つ
            }

            // 全接続終了後の統計確認
            await Task.Delay(500);
            var finalStats = _connectionManager.GetConnectionStats();

            // Assert
            Console.WriteLine($"多重接続テスト終了 - Final Total: {finalStats.TotalConnections}, Final Active: {finalStats.ActiveConnections}");

            Assert.AreEqual(expectedTotalConnections, finalStats.TotalConnections,
                $"期待される総接続数と異なります。期待: {expectedTotalConnections}, 実際: {finalStats.TotalConnections}");

            Assert.AreEqual(0, finalStats.ActiveConnections,
                $"アクティブ接続が0になっていません。実際: {finalStats.ActiveConnections}");

            await _tcpServer.StopAsync();
        }

        private int GetAvailablePort()
        {
            var listener = new TcpListener(System.Net.IPAddress.Loopback, 0);
            try
            {
                listener.Start();
                var port = ((System.Net.IPEndPoint)listener.LocalEndpoint).Port;
                return port;
            }
            finally
            {
                listener.Stop();
            }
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
    }
}