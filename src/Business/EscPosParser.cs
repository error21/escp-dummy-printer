using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.CrossCutting;

namespace EscPosDummyPrinter.Business
{
    public interface IEscPosParser
    {
        ParseResult ParseCommand(byte[] data, int offset);
        System.Text.Encoding DetectEncoding(byte[] data);
        List<ParseResult> ParseAllCommands(byte[] data);
    }

    public class EscPosParser : IEscPosParser
    {
        private readonly ILogger _logger;
        private readonly EncodingSettings _encodingSettings;

        // ESC/POS制御コード定義
        private const byte ESC = 0x1B;  // ESCape
        private const byte GS = 0x1D;   // Group Separator
        private const byte LF = 0x0A;   // Line Feed
        private const byte CR = 0x0D;   // Carriage Return
        private const byte FF = 0x0C;   // Form Feed
        private const byte TAB = 0x09;  // Tab
        private const byte HT = 0x09;   // Horizontal Tab

        public EscPosParser(ILogger logger, EncodingSettings encodingSettings)
        {
            _logger = logger ?? throw new ArgumentNullException(nameof(logger));
            _encodingSettings = encodingSettings ?? throw new ArgumentNullException(nameof(encodingSettings));
        }

        public ParseResult ParseCommand(byte[] data, int offset)
        {
            if (data == null || offset >= data.Length)
                return null;

            var currentByte = data[offset];

            // ESCコマンド処理
            if (currentByte == ESC && offset + 1 < data.Length)
            {
                return ParseEscCommand(data, offset);
            }

            // GSコマンド処理
            if (currentByte == GS && offset + 1 < data.Length)
            {
                return ParseGsCommand(data, offset);
            }

            // 制御文字処理
            if (currentByte < 0x20)
            {
                return ParseControlCharacter(data, offset);
            }

            // 通常テキスト処理
            return ParseTextData(data, offset);
        }

        public List<ParseResult> ParseAllCommands(byte[] data)
        {
            var results = new List<ParseResult>();
            int offset = 0;

            _logger.LogDebug($"ESC/POS解析開始: {data.Length} bytes", component: "EscPosParser");

            while (offset < data.Length)
            {
                var result = ParseCommand(data, offset);
                if (result == null || result.ConsumedBytes <= 0)
                {
                    // 解析できない場合は1バイト進める
                    offset++;
                    continue;
                }

                results.Add(result);
                offset += result.ConsumedBytes;
            }

            _logger.LogDebug($"ESC/POS解析完了: {results.Count} コマンド", component: "EscPosParser");
            return results;
        }

        private ParseResult ParseEscCommand(byte[] data, int offset)
        {
            if (offset + 1 >= data.Length)
                return null;

            var command = data[offset + 1];

            switch (command)
            {
                case 0x40: // ESC @ - 初期化
                    return CreateResult(CommandType.FormatControl, 2, "プリンタ初期化");

                case 0x21: // ESC ! n - 文字装飾
                    return ParseParameterCommand(data, offset, 3, CommandType.FormatControl, "文字装飾設定");

                case 0x45: // ESC E n - 強調
                    return ParseParameterCommand(data, offset, 3, CommandType.FormatControl, "強調設定");

                case 0x61: // ESC a n - 位置揃え
                    return ParseParameterCommand(data, offset, 3, CommandType.FormatControl, "位置揃え設定");

                case 0x64: // ESC d n - n行改行
                    if (offset + 2 < data.Length)
                    {
                        var lines = data[offset + 2];
                        return CreateResult(CommandType.LineBreak, 3, $"{lines}行改行", lines);
                    }
                    break;

                case 0x4A: // ESC J n - n/180インチ改行
                    return ParseParameterCommand(data, offset, 3, CommandType.LineBreak, "改行");

                case 0x6B: // ESC k - バーコード
                    return ParseBarcodeCommand(data, offset);

                default:
                    _logger.LogWarning($"不明なESCコマンド: 0x{command:X2}", component: "EscPosParser");
                    return CreateResult(CommandType.Unknown, 2, $"不明ESCコマンド: 0x{command:X2}");
            }

            return CreateResult(CommandType.Unknown, 2, $"不明ESCコマンド: 0x{command:X2}");
        }

        private ParseResult ParseGsCommand(byte[] data, int offset)
        {
            if (offset + 1 >= data.Length)
                return null;

            var command = data[offset + 1];

            switch (command)
            {
                case 0x21: // GS ! n - 文字サイズ
                    return ParseParameterCommand(data, offset, 3, CommandType.FormatControl, "文字サイズ設定");

                case 0x68: // GS h n - バーコード高さ
                    return ParseParameterCommand(data, offset, 3, CommandType.FormatControl, "バーコード高さ設定");

                case 0x56: // GS V m - カット
                    if (offset + 2 < data.Length)
                    {
                        var mode = data[offset + 2];
                        return CreateResult(CommandType.PageBreak, 3, $"用紙カット (mode: {mode})");
                    }
                    break;

                case 0x6B: // GS k - バーコード印刷
                    return ParseBarcodeCommand(data, offset);

                case 0x28: // GS ( - 機能設定
                    return ParseGsExtendedCommand(data, offset);

                default:
                    _logger.LogWarning($"不明なGSコマンド: 0x{command:X2}", component: "EscPosParser");
                    return CreateResult(CommandType.Unknown, 2, $"不明GSコマンド: 0x{command:X2}");
            }

            return CreateResult(CommandType.Unknown, 2, $"不明GSコマンド: 0x{command:X2}");
        }

        private ParseResult ParseControlCharacter(byte[] data, int offset)
        {
            var controlChar = data[offset];

            switch (controlChar)
            {
                case LF: // Line Feed
                    return CreateResult(CommandType.LineBreak, 1, "改行 (LF)");

                case CR: // Carriage Return
                    // CRLFの場合はLFで処理するため、CRは無視
                    if (offset + 1 < data.Length && data[offset + 1] == LF)
                    {
                        return CreateResult(CommandType.LineBreak, 2, "改行 (CRLF)");
                    }
                    return CreateResult(CommandType.FormatControl, 1, "キャリッジリターン");

                case FF: // Form Feed
                    return CreateResult(CommandType.PageBreak, 1, "改ページ (FF)");

                case TAB: // Tab
                    return CreateResult(CommandType.TabControl, 1, "タブ", content: "    ");

                default:
                    // その他の制御文字は無視
                    return CreateResult(CommandType.FormatControl, 1, $"制御文字: 0x{controlChar:X2}");
            }
        }

        private ParseResult ParseTextData(byte[] data, int offset)
        {
            var textBytes = new List<byte>();
            int currentOffset = offset;

            // 制御文字またはESC/GSが出現するまでテキストを読み取り
            while (currentOffset < data.Length)
            {
                var b = data[currentOffset];
                if (b < 0x20 || b == ESC || b == GS)
                {
                    break;
                }
                textBytes.Add(b);
                currentOffset++;
            }

            if (textBytes.Count == 0)
                return null;

            // エンコーディング検出とテキスト変換
            var encoding = DetectEncoding(textBytes.ToArray());
            var text = encoding.GetString(textBytes.ToArray());

            return new ParseResult
            {
                Type = CommandType.Text,
                TextContent = text,
                ConsumedBytes = textBytes.Count,
                Command = new EscPosCommand
                {
                    Type = CommandType.Text,
                    TextContent = text,
                    RawBytes = textBytes.ToArray(),
                    Description = $"テキスト: {text.Substring(0, Math.Min(text.Length, 20))}"
                }
            };
        }

        private ParseResult ParseParameterCommand(byte[] data, int offset, int length, CommandType type, string description)
        {
            if (offset + length > data.Length)
                return CreateResult(type, 2, description); // パラメータ不足でも基本部分は処理

            return CreateResult(type, length, description);
        }

        private ParseResult ParseBarcodeCommand(byte[] data, int offset)
        {
            // バーコード/QRコードは複雑なため、簡易的にスキップ
            int consumedBytes = 2; // 最小のESC/GS + コマンド

            // データ長を推定してスキップ
            if (offset + 2 < data.Length)
            {
                // 可変長データの場合、適切にスキップする必要があるが、
                // ここでは簡易実装として固定長でスキップ
                consumedBytes = Math.Min(10, data.Length - offset);
            }

            return CreateResult(CommandType.Barcode, consumedBytes, "バーコード/QRコード（スキップ）");
        }

        private ParseResult ParseGsExtendedCommand(byte[] data, int offset)
        {
            // GS ( コマンドは拡張機能のため、簡易的にスキップ
            int consumedBytes = Math.Min(5, data.Length - offset);
            return CreateResult(CommandType.FormatControl, consumedBytes, "GS拡張コマンド");
        }

        private ParseResult CreateResult(CommandType type, int consumedBytes, string description, int lineBreaks = 0, string content = null)
        {
            return new ParseResult
            {
                Type = type,
                ConsumedBytes = consumedBytes,
                TextContent = content,
                LineBreakCount = lineBreaks,
                Command = new EscPosCommand
                {
                    Type = type,
                    Description = description,
                    LineBreakCount = lineBreaks,
                    TextContent = content
                }
            };
        }

        public System.Text.Encoding DetectEncoding(byte[] data)
        {
            try
            {
                // 設定に基づくエンコーディング検出
                if (_encodingSettings.DefaultEncoding != "auto")
                {
                    return GetEncodingByName(_encodingSettings.DefaultEncoding);
                }

                // 自動検出ロジック
                foreach (var encodingName in _encodingSettings.DetectionOrder)
                {
                    if (encodingName == "auto") continue;

                    try
                    {
                        var encoding = GetEncodingByName(encodingName);
                        var decoded = encoding.GetString(data);

                        // 日本語文字が含まれている場合の判定
                        if (encodingName == "cp932" && ContainsJapanese(decoded))
                        {
                            return encoding;
                        }

                        // 有効なUTF-8かチェック
                        if (encodingName == "utf-8" && IsValidUtf8(data))
                        {
                            return encoding;
                        }
                    }
                    catch
                    {
                        continue;
                    }
                }

                // デフォルトはCP932
                return Encoding.GetEncoding("shift_jis");
            }
            catch
            {
                return Encoding.UTF8;
            }
        }

        private System.Text.Encoding GetEncodingByName(string name)
        {
            switch (name.ToLower())
            {
                case "cp932":
                case "shift_jis":
                    return Encoding.GetEncoding("shift_jis");
                case "utf-8":
                    return Encoding.UTF8;
                case "cp437":
                    return Encoding.GetEncoding(437);
                default:
                    return Encoding.UTF8;
            }
        }

        private bool ContainsJapanese(string text)
        {
            return text.Any(c =>
                (c >= 0x3040 && c <= 0x309F) || // ひらがな
                (c >= 0x30A0 && c <= 0x30FF) || // カタカナ
                (c >= 0x4E00 && c <= 0x9FAF));  // 漢字
        }

        private bool IsValidUtf8(byte[] data)
        {
            try
            {
                var text = Encoding.UTF8.GetString(data);
                var reencoded = Encoding.UTF8.GetBytes(text);
                return data.SequenceEqual(reencoded);
            }
            catch
            {
                return false;
            }
        }
    }
}