using System;
using System.Collections.Generic;
using EscPosDummyPrinter.CrossCutting;
using EscPosDummyPrinter.Models;

namespace EscPosDummyPrinter.Tests.TestHelpers
{
    public class MockLogger : ILogger
    {
        public List<LogEntry> LogEntries { get; } = new List<LogEntry>();

        public void LogDebug(string message, string jobId = null, string component = null, Dictionary<string, object> properties = null)
        {
            LogEntries.Add(CreateLogEntry(LogLevel.Debug, message, jobId, component, properties));
        }

        public void LogInfo(string message, string jobId = null, string component = null, Dictionary<string, object> properties = null)
        {
            LogEntries.Add(CreateLogEntry(LogLevel.Info, message, jobId, component, properties));
        }

        public void LogWarning(string message, Exception exception = null, string jobId = null, string component = null, Dictionary<string, object> properties = null)
        {
            LogEntries.Add(CreateLogEntry(LogLevel.Warning, message, jobId, component, properties, exception));
        }

        public void LogError(string message, Exception exception = null, string jobId = null, string component = null, Dictionary<string, object> properties = null)
        {
            LogEntries.Add(CreateLogEntry(LogLevel.Error, message, jobId, component, properties, exception));
        }

        public void Dispose()
        {
            // Mock implementation - no resources to dispose
        }

        private LogEntry CreateLogEntry(LogLevel level, string message, string jobId, string component, Dictionary<string, object> properties, Exception exception = null)
        {
            return new LogEntry
            {
                Level = level,
                Message = message,
                JobId = jobId,
                Component = component,
                Properties = properties ?? new Dictionary<string, object>(),
                Exception = exception
            };
        }

        public void Clear()
        {
            LogEntries.Clear();
        }

        public bool HasLogLevel(LogLevel level)
        {
            return LogEntries.Exists(entry => entry.Level == level);
        }

        public bool HasMessage(string message)
        {
            return LogEntries.Exists(entry => entry.Message.Contains(message));
        }

        public int GetLogCount(LogLevel level)
        {
            return LogEntries.FindAll(entry => entry.Level == level).Count;
        }
    }
}