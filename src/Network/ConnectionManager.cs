using System;
using System.Collections.Concurrent;
using System.Linq;
using System.Net.Sockets;
using System.Threading.Tasks;
using EscPosDummyPrinter.CrossCutting;
using EscPosDummyPrinter.Models;

namespace EscPosDummyPrinter.Network
{
    public interface IConnectionManager
    {
        Task<ConnectionContext> AcceptConnectionAsync(TcpClient client);
        void ReleaseConnection(string connectionId);
        ConnectionStats GetConnectionStats();
        bool CanAcceptConnection();
    }

    public class ConnectionManager : IConnectionManager
    {
        private readonly ConcurrentDictionary<string, ConnectionContext> _activeConnections;
        private readonly NetworkSettings _settings;
        private readonly ILogger _logger;
        private readonly ConnectionStats _stats;

        public ConnectionManager(NetworkSettings settings, ILogger logger)
        {
            _settings = settings ?? throw new ArgumentNullException(nameof(settings));
            _logger = logger ?? throw new ArgumentNullException(nameof(logger));
            _activeConnections = new ConcurrentDictionary<string, ConnectionContext>();
            _stats = new ConnectionStats
            {
                StartTime = DateTime.UtcNow
            };
        }

        public Task<ConnectionContext> AcceptConnectionAsync(TcpClient client)
        {
            return Task.Run(() =>
            {
                try
                {
                    if (!CanAcceptConnection())
                    {
                        _logger.LogWarning($"接続制限に達しているため接続を拒否: {client.Client.RemoteEndPoint}", component: "ConnectionManager");
                        client.Close();
                        return null;
                    }

                    var context = new ConnectionContext
                    {
                        ClientEndpoint = client.Client.RemoteEndPoint?.ToString()
                    };

                    _activeConnections.TryAdd(context.ConnectionId, context);
                    _stats.TotalConnections++;
                    _stats.ActiveConnections = _activeConnections.Count;

                    _logger.LogInfo($"新しい接続を受け入れました",
                        component: "ConnectionManager",
                        properties: new System.Collections.Generic.Dictionary<string, object>
                        {
                            { "ConnectionId", context.ConnectionId },
                            { "ClientEndpoint", context.ClientEndpoint },
                            { "ActiveConnections", _stats.ActiveConnections }
                        });

                    return context;
                }
                catch (Exception ex)
                {
                    _logger.LogError("接続受け入れエラー", ex, component: "ConnectionManager");
                    client?.Close();
                    return null;
                }
            });
        }

        public void ReleaseConnection(string connectionId)
        {
            try
            {
                if (_activeConnections.TryRemove(connectionId, out var context))
                {
                    _stats.ActiveConnections = _activeConnections.Count;

                    _logger.LogInfo($"接続を解放しました",
                        component: "ConnectionManager",
                        properties: new System.Collections.Generic.Dictionary<string, object>
                        {
                            { "ConnectionId", connectionId },
                            { "ClientEndpoint", context.ClientEndpoint },
                            { "ActiveConnections", _stats.ActiveConnections },
                            { "ConnectionDuration", DateTime.UtcNow - context.ConnectedAt }
                        });

                    // 処理中のジョブがある場合の後処理
                    if (context.CurrentJob != null && context.CurrentJob.Status == PrintJobStatus.Receiving)
                    {
                        context.CurrentJob.MarkFailed(new Exception("接続が予期せず切断されました"));
                        _stats.TotalJobsFailed++;
                    }
                }
            }
            catch (Exception ex)
            {
                _logger.LogError("接続解放エラー", ex, component: "ConnectionManager");
            }
        }

        public ConnectionStats GetConnectionStats()
        {
            _stats.ActiveConnections = _activeConnections.Count;
            return _stats;
        }

        public bool CanAcceptConnection()
        {
            return _activeConnections.Count < _settings.MaxConnections;
        }

        public void UpdateJobStats(PrintJob job)
        {
            _stats.TotalJobsProcessed++;
            if (job.Status == PrintJobStatus.Failed)
            {
                _stats.TotalJobsFailed++;
            }
        }
    }
}