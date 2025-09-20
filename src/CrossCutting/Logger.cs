using System;
using System.Collections.Generic;
using System.IO;
using System.Threading;
using System.Threading.Tasks;
using EscPosDummyPrinter.Models;

namespace EscPosDummyPrinter.CrossCutting
{
    public interface ILogger
    {
        void LogDebug(string message, string jobId = null, string component = null, Dictionary<string, object> properties = null);
        void LogInfo(string message, string jobId = null, string component = null, Dictionary<string, object> properties = null);
        void LogWarning(string message, Exception exception = null, string jobId = null, string component = null, Dictionary<string, object> properties = null);
        void LogError(string message, Exception exception = null, string jobId = null, string component = null, Dictionary<string, object> properties = null);
        void Dispose();
    }

    public class Logger : ILogger, IDisposable
    {
        private readonly LoggingSettings _settings;
        private readonly string _logFilePath;
        private readonly object _lockObject = new object();
        private readonly Timer _rotationTimer;
        private bool _disposed = false;

        public Logger(LoggingSettings settings)
        {
            _settings = settings ?? throw new ArgumentNullException(nameof(settings));

            // ログディレクトリの作成
            if (!Directory.Exists(_settings.LogDirectory))
            {
                Directory.CreateDirectory(_settings.LogDirectory);
            }

            _logFilePath = Path.Combine(_settings.LogDirectory, "run.log");

            // 日次ローテーションタイマーの設定（毎日午前0時）
            var now = DateTime.Now;
            var nextMidnight = now.Date.AddDays(1);
            var timeUntilMidnight = nextMidnight - now;

            _rotationTimer = new Timer(RotateLogFile, null, timeUntilMidnight, TimeSpan.FromDays(1));
        }

        public void LogDebug(string message, string jobId = null, string component = null, Dictionary<string, object> properties = null)
        {
            Log(LogLevel.Debug, message, null, jobId, component, properties);
        }

        public void LogInfo(string message, string jobId = null, string component = null, Dictionary<string, object> properties = null)
        {
            Log(LogLevel.Info, message, null, jobId, component, properties);
        }

        public void LogWarning(string message, Exception exception = null, string jobId = null, string component = null, Dictionary<string, object> properties = null)
        {
            Log(LogLevel.Warning, message, exception, jobId, component, properties);
        }

        public void LogError(string message, Exception exception = null, string jobId = null, string component = null, Dictionary<string, object> properties = null)
        {
            Log(LogLevel.Error, message, exception, jobId, component, properties);
        }

        private void Log(LogLevel level, string message, Exception exception = null, string jobId = null, string component = null, Dictionary<string, object> properties = null)
        {
            if (_disposed) return;

            // ログレベルフィルタリング
            var configuredLevel = ParseLogLevel(_settings.LogLevel);
            if (level < configuredLevel) return;

            var entry = new LogEntry
            {
                Level = level,
                Message = message,
                JobId = jobId,
                Component = component,
                Exception = exception,
                Properties = properties ?? new Dictionary<string, object>()
            };

            // コンソール出力
            if (_settings.EnableConsoleOutput)
            {
                var color = GetConsoleColor(level);
                var originalColor = Console.ForegroundColor;
                try
                {
                    Console.ForegroundColor = color;
                    Console.WriteLine(entry.ToString());
                }
                finally
                {
                    Console.ForegroundColor = originalColor;
                }
            }

            // ファイル出力
            WriteToFile(entry);
        }

        private void WriteToFile(LogEntry entry)
        {
            try
            {
                lock (_lockObject)
                {
                    File.AppendAllText(_logFilePath, entry.ToString() + Environment.NewLine);

                    // ファイルサイズチェック
                    var fileInfo = new FileInfo(_logFilePath);
                    if (fileInfo.Length > _settings.MaxLogFileSizeMB * 1024 * 1024)
                    {
                        RotateLogFile(null);
                    }
                }
            }
            catch (Exception ex)
            {
                // ログ出力でエラーが発生した場合はコンソールに出力
                Console.WriteLine($"ログファイル書き込みエラー: {ex.Message}");
            }
        }

        private void RotateLogFile(object state)
        {
            try
            {
                lock (_lockObject)
                {
                    if (File.Exists(_logFilePath))
                    {
                        var timestamp = DateTime.Now.ToString("yyyyMMdd-HHmmss");
                        var rotatedPath = Path.Combine(_settings.LogDirectory, $"run.{timestamp}.log");
                        File.Move(_logFilePath, rotatedPath);
                    }

                    // 古いログファイルの削除
                    CleanupOldLogFiles();
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine($"ログローテーションエラー: {ex.Message}");
            }
        }

        private void CleanupOldLogFiles()
        {
            try
            {
                var cutoffDate = DateTime.Now.AddDays(-_settings.KeepLogDays);
                var logFiles = Directory.GetFiles(_settings.LogDirectory, "run.*.log");

                foreach (var file in logFiles)
                {
                    var fileInfo = new FileInfo(file);
                    if (fileInfo.CreationTime < cutoffDate)
                    {
                        File.Delete(file);
                    }
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine($"古いログファイル削除エラー: {ex.Message}");
            }
        }

        private LogLevel ParseLogLevel(string level)
        {
            if (Enum.TryParse<LogLevel>(level, true, out var result))
            {
                return result;
            }
            return LogLevel.Info;
        }

        private ConsoleColor GetConsoleColor(LogLevel level)
        {
            switch (level)
            {
                case LogLevel.Debug:
                    return ConsoleColor.Gray;
                case LogLevel.Info:
                    return ConsoleColor.White;
                case LogLevel.Warning:
                    return ConsoleColor.Yellow;
                case LogLevel.Error:
                    return ConsoleColor.Red;
                default:
                    return ConsoleColor.White;
            }
        }

        public void Dispose()
        {
            if (!_disposed)
            {
                _rotationTimer?.Dispose();
                _disposed = true;
            }
        }
    }
}