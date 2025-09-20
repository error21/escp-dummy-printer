using System;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Threading;
using System.Threading.Tasks;
using EscPosDummyPrinter.CrossCutting;
using EscPosDummyPrinter.Models;

namespace EscPosDummyPrinter.Network
{
    public interface ITcpServer
    {
        Task StartAsync(CancellationToken cancellationToken = default);
        Task StopAsync();
        event EventHandler<PrintDataReceivedEventArgs> PrintDataReceived;
        bool IsRunning { get; }
    }

    public class PrintDataReceivedEventArgs : EventArgs
    {
        public PrintJob Job { get; }

        public PrintDataReceivedEventArgs(PrintJob job)
        {
            Job = job;
        }
    }

    public class TcpServer : ITcpServer, IDisposable
    {
        private readonly NetworkSettings _settings;
        private readonly IConnectionManager _connectionManager;
        private readonly ILogger _logger;
        private TcpListener _listener;
        private CancellationTokenSource _cancellationTokenSource;
        private bool _disposed = false;

        public event EventHandler<PrintDataReceivedEventArgs> PrintDataReceived;
        public bool IsRunning { get; private set; }

        public TcpServer(NetworkSettings settings, IConnectionManager connectionManager, ILogger logger)
        {
            _settings = settings ?? throw new ArgumentNullException(nameof(settings));
            _connectionManager = connectionManager ?? throw new ArgumentNullException(nameof(connectionManager));
            _logger = logger ?? throw new ArgumentNullException(nameof(logger));
        }

        public async Task StartAsync(CancellationToken cancellationToken = default)
        {
            if (IsRunning)
                throw new InvalidOperationException("サーバーは既に起動しています");

            try
            {
                var bindAddress = IPAddress.Parse(_settings.BindAddress);
                _listener = new TcpListener(bindAddress, _settings.Port);
                _listener.Start();

                _cancellationTokenSource = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
                IsRunning = true;

                _logger.LogInfo($"TCPサーバーを開始しました",
                    component: "TcpServer",
                    properties: new System.Collections.Generic.Dictionary<string, object>
                    {
                        { "BindAddress", _settings.BindAddress },
                        { "Port", _settings.Port },
                        { "MaxConnections", _settings.MaxConnections }
                    });

                // 接続受け入れループを開始
                _ = Task.Run(async () => await AcceptConnectionsAsync(_cancellationTokenSource.Token), _cancellationTokenSource.Token);
            }
            catch (Exception ex)
            {
                IsRunning = false;
                _logger.LogError("TCPサーバー開始エラー", ex, component: "TcpServer");
                throw;
            }
        }

        public async Task StopAsync()
        {
            if (!IsRunning)
                return;

            try
            {
                _logger.LogInfo("TCPサーバーを停止中...", component: "TcpServer");

                _cancellationTokenSource?.Cancel();
                _listener?.Stop();
                IsRunning = false;

                _logger.LogInfo("TCPサーバーを停止しました", component: "TcpServer");
            }
            catch (Exception ex)
            {
                _logger.LogError("TCPサーバー停止エラー", ex, component: "TcpServer");
            }
        }

        private async Task AcceptConnectionsAsync(CancellationToken cancellationToken)
        {
            while (!cancellationToken.IsCancellationRequested && IsRunning)
            {
                try
                {
                    var tcpClient = await _listener.AcceptTcpClientAsync();
                    _ = Task.Run(async () => await HandleClientAsync(tcpClient, cancellationToken), cancellationToken);
                }
                catch (ObjectDisposedException)
                {
                    // サーバー停止時は正常
                    break;
                }
                catch (Exception ex)
                {
                    if (!cancellationToken.IsCancellationRequested)
                    {
                        _logger.LogError("クライアント接続受け入れエラー", ex, component: "TcpServer");
                        await Task.Delay(1000, cancellationToken); // エラー時は1秒待機
                    }
                }
            }
        }

        private async Task HandleClientAsync(TcpClient client, CancellationToken cancellationToken)
        {
            ConnectionContext context = null;

            try
            {
                // 接続タイムアウトの設定
                client.ReceiveTimeout = _settings.ConnectionTimeoutMs;
                client.SendTimeout = _settings.ConnectionTimeoutMs;

                context = await _connectionManager.AcceptConnectionAsync(client);
                if (context == null)
                {
                    return; // 接続制限等で拒否された
                }

                using (client)
                using (var stream = client.GetStream())
                {
                    var job = new PrintJob
                    {
                        ClientEndpoint = context.ClientEndpoint
                    };
                    context.CurrentJob = job;
                    job.AddLog("印刷ジョブ受信開始");

                    var buffer = new byte[4096];
                    var receivedData = new MemoryStream();

                    while (!cancellationToken.IsCancellationRequested && client.Connected)
                    {
                        try
                        {
                            var bytesRead = await stream.ReadAsync(buffer, 0, buffer.Length, cancellationToken);
                            if (bytesRead == 0)
                            {
                                // クライアントが接続を閉じた
                                break;
                            }

                            receivedData.Write(buffer, 0, bytesRead);
                            job.TotalBytes += bytesRead;

                            _logger.LogDebug($"データ受信: {bytesRead} bytes",
                                jobId: job.JobId,
                                component: "TcpServer");
                        }
                        catch (IOException)
                        {
                            // 接続切断は正常な終了
                            break;
                        }
                    }

                    // 受信完了
                    job.RawData = receivedData.ToArray();
                    job.Status = PrintJobStatus.Processing;
                    job.AddLog($"データ受信完了: {job.TotalBytes} bytes");

                    _logger.LogInfo($"印刷ジョブデータ受信完了",
                        jobId: job.JobId,
                        component: "TcpServer",
                        properties: new System.Collections.Generic.Dictionary<string, object>
                        {
                            { "TotalBytes", job.TotalBytes },
                            { "ClientEndpoint", context.ClientEndpoint }
                        });

                    // 印刷データ処理のイベントを発火
                    PrintDataReceived?.Invoke(this, new PrintDataReceivedEventArgs(job));
                }
            }
            catch (Exception ex)
            {
                _logger.LogError("クライアント処理エラー", ex,
                    jobId: context?.CurrentJob?.JobId,
                    component: "TcpServer");

                context?.CurrentJob?.MarkFailed(ex);
            }
            finally
            {
                if (context != null)
                {
                    _connectionManager.ReleaseConnection(context.ConnectionId);
                }
            }
        }

        public void Dispose()
        {
            if (!_disposed)
            {
                StopAsync().Wait(5000);
                _cancellationTokenSource?.Dispose();
                _listener = null;
                _disposed = true;
            }
        }
    }
}