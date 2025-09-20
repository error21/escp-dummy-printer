using System;

namespace EscPosDummyPrinter.Models
{
    public class AppSettings
    {
        public NetworkSettings Network { get; set; } = new NetworkSettings();
        public OutputSettings Output { get; set; } = new OutputSettings();
        public LoggingSettings Logging { get; set; } = new LoggingSettings();
        public EncodingSettings Encoding { get; set; } = new EncodingSettings();
    }

    public class NetworkSettings
    {
        public string BindAddress { get; set; } = "127.0.0.1";
        public int Port { get; set; } = 9100;
        public int MaxConnections { get; set; } = 10;
        public int ConnectionTimeoutMs { get; set; } = 30000;
    }

    public class OutputSettings
    {
        public string OutputDirectory { get; set; } = @"C:\out";
        public PdfSettings Pdf { get; set; } = new PdfSettings();
        public bool SaveRawData { get; set; } = false;
    }

    public class PdfSettings
    {
        public float PageWidthMm { get; set; } = 80.0f;
        public float MarginMm { get; set; } = 5.0f;
        public string FontFamily { get; set; } = "IPAexGothic";
        public float FontSize { get; set; } = 9.0f;
        public int ColumnsPerLine { get; set; } = 42;
    }

    public class LoggingSettings
    {
        public string LogDirectory { get; set; } = @"C:\logs\escpos2pdf";
        public string LogLevel { get; set; } = "Info";
        public bool EnableConsoleOutput { get; set; } = true;
        public int MaxLogFileSizeMB { get; set; } = 10;
        public int KeepLogDays { get; set; } = 30;
    }

    public class EncodingSettings
    {
        public string DefaultEncoding { get; set; } = "cp932";
        public string[] DetectionOrder { get; set; } = { "cp932", "auto", "utf-8", "cp437" };
    }
}