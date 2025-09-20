using System;
using System.Collections.Generic;

namespace EscPosDummyPrinter.Models
{
    public enum PrintJobStatus
    {
        Receiving,
        Processing,
        Completed,
        Failed
    }

    public class PrintJob
    {
        public string JobId { get; set; }
        public DateTime ReceivedAt { get; set; }
        public DateTime? CompletedAt { get; set; }
        public PrintJobStatus Status { get; set; }
        public byte[] RawData { get; set; }
        public int TotalBytes { get; set; }
        public string ClientEndpoint { get; set; }
        public List<string> ProcessingLog { get; set; }
        public string OutputFilePath { get; set; }
        public Exception LastError { get; set; }

        public PrintJob()
        {
            JobId = Guid.NewGuid().ToString("N").Substring(0, 8);
            ReceivedAt = DateTime.UtcNow;
            Status = PrintJobStatus.Receiving;
            ProcessingLog = new List<string>();
        }

        public void AddLog(string message)
        {
            ProcessingLog.Add($"{DateTime.UtcNow:HH:mm:ss.fff} {message}");
        }

        public void MarkCompleted(string outputPath = null)
        {
            Status = PrintJobStatus.Completed;
            CompletedAt = DateTime.UtcNow;
            OutputFilePath = outputPath;
            AddLog("処理完了");
        }

        public void MarkFailed(Exception error)
        {
            Status = PrintJobStatus.Failed;
            CompletedAt = DateTime.UtcNow;
            LastError = error;
            AddLog($"処理失敗: {error.Message}");
        }
    }

    public class ConnectionContext
    {
        public string ConnectionId { get; set; }
        public DateTime ConnectedAt { get; set; }
        public string ClientEndpoint { get; set; }
        public PrintJob CurrentJob { get; set; }

        public ConnectionContext()
        {
            ConnectionId = Guid.NewGuid().ToString("N").Substring(0, 8);
            ConnectedAt = DateTime.UtcNow;
        }
    }

    public class ConnectionStats
    {
        public int ActiveConnections { get; set; }
        public int TotalConnections { get; set; }
        public int TotalJobsProcessed { get; set; }
        public int TotalJobsFailed { get; set; }
        public DateTime StartTime { get; set; }

        public TimeSpan Uptime => DateTime.UtcNow - StartTime;

        public double SuccessRate =>
            TotalJobsProcessed > 0 ?
            (double)(TotalJobsProcessed - TotalJobsFailed) / TotalJobsProcessed * 100 :
            0;
    }
}