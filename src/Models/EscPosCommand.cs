using System;
using System.Collections.Generic;

namespace EscPosDummyPrinter.Models
{
    public enum CommandType
    {
        Text,           // 通常テキスト
        LineBreak,      // 改行
        PageBreak,      // ページ区切り
        FormatControl,  // 書式制御（無視）
        TabControl,     // タブ制御
        Unknown,        // 不明コマンド
        QrCode,         // QRコード（スキップ）
        Barcode,        // バーコード（スキップ）
        Image           // 画像（スキップ）
    }

    public class EscPosCommand
    {
        public CommandType Type { get; set; }
        public byte[] RawBytes { get; set; }
        public string TextContent { get; set; }
        public int LineBreakCount { get; set; }
        public string Description { get; set; }
        public bool IsProcessed { get; set; }

        public EscPosCommand()
        {
            LineBreakCount = 1;
        }

        public override string ToString()
        {
            return $"{Type}: {Description ?? TextContent}";
        }
    }

    public class ParseResult
    {
        public CommandType Type { get; set; }
        public string TextContent { get; set; }
        public int ConsumedBytes { get; set; }
        public EscPosCommand Command { get; set; }
        public int LineBreakCount { get; set; }

        public ParseResult()
        {
            LineBreakCount = 0;
        }
    }

    public class ProcessedText
    {
        public string Content { get; set; }
        public List<int> LineBreaks { get; set; }
        public List<int> PageBreaks { get; set; }
        public System.Text.Encoding DetectedEncoding { get; set; }
        public List<string> ProcessingLog { get; set; }
        public int TotalLines { get; set; }
        public int TotalPages { get; set; }

        public ProcessedText()
        {
            Content = string.Empty;
            LineBreaks = new List<int>();
            PageBreaks = new List<int>();
            ProcessingLog = new List<string>();
            TotalLines = 1;
            TotalPages = 1;
        }

        public void AddLog(string message)
        {
            ProcessingLog.Add($"{DateTime.UtcNow:HH:mm:ss.fff} {message}");
        }
    }
}