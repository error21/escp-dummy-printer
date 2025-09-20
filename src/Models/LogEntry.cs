using System;
using System.Collections.Generic;

namespace EscPosDummyPrinter.Models
{
    public enum LogLevel
    {
        Debug = 0,
        Info = 1,
        Warning = 2,
        Error = 3
    }

    public class LogEntry
    {
        public DateTime Timestamp { get; set; }
        public LogLevel Level { get; set; }
        public string Message { get; set; }
        public string JobId { get; set; }
        public string Component { get; set; }
        public Exception Exception { get; set; }
        public Dictionary<string, object> Properties { get; set; }

        public LogEntry()
        {
            Timestamp = DateTime.UtcNow;
            Properties = new Dictionary<string, object>();
        }

        public override string ToString()
        {
            var timestamp = Timestamp.ToString("yyyy-MM-ddTHH:mm:ss.fffZ");
            var level = Level.ToString().ToUpper();
            var jobPart = !string.IsNullOrEmpty(JobId) ? $" [{JobId}]" : "";
            var componentPart = !string.IsNullOrEmpty(Component) ? $" {Component}:" : "";

            var message = $"{timestamp} {level}{jobPart}{componentPart} {Message}";

            if (Exception != null)
            {
                message += $" Exception: {Exception.Message}";
            }

            return message;
        }
    }
}