using System;
using System.IO;
using System.Linq;
using PdfSharp.Fonts;

namespace EscPosDummyPrinter.CrossCutting
{
    /// <summary>
    /// 日本語フォント対応のためのカスタムフォントリゾルバー
    /// </summary>
    public class JapaneseFontResolver : IFontResolver
    {
        private readonly string _fontsDirectory;
        private readonly ILogger _logger;

        public JapaneseFontResolver(ILogger logger)
        {
            _logger = logger;
            _fontsDirectory = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Fonts");

            // フォントディレクトリが存在しない場合は作成
            if (!Directory.Exists(_fontsDirectory))
            {
                Directory.CreateDirectory(_fontsDirectory);
                _logger.LogInfo($"フォントディレクトリを作成しました: {_fontsDirectory}", component: "JapaneseFontResolver");
            }
            else
            {
                var fontFiles = Directory.GetFiles(_fontsDirectory, "*.ttf").Concat(Directory.GetFiles(_fontsDirectory, "*.ttc")).ToArray();
                _logger.LogInfo($"フォントディレクトリ確認: {_fontsDirectory} ({fontFiles.Length}個のフォントファイル)",
                    component: "JapaneseFontResolver",
                    properties: new System.Collections.Generic.Dictionary<string, object>
                    {
                        { "FontFiles", string.Join(", ", fontFiles.Select(Path.GetFileName)) }
                    });
            }
        }

        public byte[] GetFont(string faceName)
        {
            try
            {
                _logger.LogInfo($"フォント要求: {faceName}", component: "JapaneseFontResolver");
                string fontPath = GetFontPath(faceName);
                _logger.LogInfo($"フォントパス解決: {faceName} -> {fontPath}", component: "JapaneseFontResolver");

                // 指定されたフォントファイルを試行
                if (!string.IsNullOrEmpty(fontPath) && File.Exists(fontPath))
                {
                    var fontData = File.ReadAllBytes(fontPath);
                    _logger.LogInfo($"フォントファイルを読み込みました: {faceName} ({fontData.Length} bytes)", component: "JapaneseFontResolver");
                    return fontData;
                }

                _logger.LogWarning($"指定フォントが見つかりません: {fontPath}", component: "JapaneseFontResolver");

                // 確実にフォントを返すため、利用可能なフォントを順番に試行
                var fallbackFonts = new[]
                {
                    "ipaexg.ttf",    // IPAexゴシック
                    "ipag.ttf",      // IPAゴシック
                    "ipaexm.ttf",    // IPAex明朝
                    "ipam.ttf",      // IPA明朝
                    "NotoSansCJK.ttc" // Noto Sans CJK
                };

                foreach (var fallbackFont in fallbackFonts)
                {
                    var fallbackPath = Path.Combine(_fontsDirectory, fallbackFont);
                    if (File.Exists(fallbackPath))
                    {
                        try
                        {
                            var fontData = File.ReadAllBytes(fallbackPath);
                            _logger.LogInfo($"フォールバック成功: {faceName} -> {fallbackFont} ({fontData.Length} bytes)", component: "JapaneseFontResolver");
                            return fontData;
                        }
                        catch (Exception)
                        {
                            _logger.LogWarning($"フォールバックファイル読み込みエラー: {fallbackFont}", component: "JapaneseFontResolver");
                            continue;
                        }
                    }
                }

                _logger.LogError($"すべてのフォールバックが失敗しました。フォントディレクトリ: {_fontsDirectory}", component: "JapaneseFontResolver");

                // 絶対にnullを返さない（PDFSharpクラッシュ防止）
                // 空のフォントデータではなく、適切なエラーハンドリング
                throw new FileNotFoundException($"日本語フォントファイルが見つかりません: {_fontsDirectory}");
            }
            catch (Exception ex)
            {
                _logger.LogError($"フォント読み込みエラー: {faceName}", ex, component: "JapaneseFontResolver");

                // 最後の手段：強制的にデフォルトフォントを探す
                var emergencyPath = Path.Combine(_fontsDirectory, "ipaexg.ttf");
                if (File.Exists(emergencyPath))
                {
                    try
                    {
                        var fontData = File.ReadAllBytes(emergencyPath);
                        _logger.LogInfo($"緊急フォールバック成功: ipaexg.ttf ({fontData.Length} bytes)", component: "JapaneseFontResolver");
                        return fontData;
                    }
                    catch
                    {
                        // 何もしない
                    }
                }

                // 本当に最後の手段
                _logger.LogError($"フォント読み込み完全失敗: {faceName}", component: "JapaneseFontResolver");
                throw new InvalidOperationException($"フォントリゾルバーが機能しません: {faceName}");
            }
        }

        public FontResolverInfo ResolveTypeface(string familyName, bool isBold, bool isItalic)
        {
            try
            {
                _logger.LogInfo($"フォント解決要求: {familyName} (Bold: {isBold}, Italic: {isItalic})", component: "JapaneseFontResolver");

                // 利用可能な日本語フォントを優先順位で試行
                var fontPriorities = new[]
                {
                    ("IPAexGothic", "ipaexg.ttf"),
                    ("IPAGothic", "ipag.ttf"),
                    ("IPAexMincho", "ipaexm.ttf"),
                    ("IPAMincho", "ipam.ttf"),
                    ("NotoSansCJK", "NotoSansCJK.ttc")
                };

                foreach (var (fontFamily, fileName) in fontPriorities)
                {
                    var fontPath = Path.Combine(_fontsDirectory, fileName);
                    if (File.Exists(fontPath))
                    {
                        string faceName = GetFaceName(fontFamily, isBold, isItalic);
                        _logger.LogInfo($"利用可能フォント発見: {familyName} -> {faceName} ({fontPath})", component: "JapaneseFontResolver");
                        return new FontResolverInfo(faceName);
                    }
                }

                // フォントが見つからない場合の処理
                _logger.LogError($"利用可能な日本語フォントが見つかりません。フォントディレクトリ: {_fontsDirectory}", component: "JapaneseFontResolver");

                // デフォルトフォントを強制返却（null を返すとクラッシュの可能性）
                string defaultFaceName = GetFaceName("IPAexGothic", false, false);
                _logger.LogWarning($"デフォルトフォント強制使用: {defaultFaceName}", component: "JapaneseFontResolver");
                return new FontResolverInfo(defaultFaceName);
            }
            catch (Exception ex)
            {
                _logger.LogError($"フォント解決エラー: {familyName}", ex, component: "JapaneseFontResolver");

                // 例外時も確実にフォント情報を返す
                string fallbackFaceName = GetFaceName("IPAexGothic", false, false);
                _logger.LogInfo($"例外時フォールバック: {fallbackFaceName}", component: "JapaneseFontResolver");
                return new FontResolverInfo(fallbackFaceName);
            }
        }

        private bool IsJapaneseFont(string familyName)
        {
            return familyName != null && (
                familyName.Equals("IPAexMincho", StringComparison.OrdinalIgnoreCase) ||
                familyName.Equals("IPAexGothic", StringComparison.OrdinalIgnoreCase) ||
                familyName.Equals("NotoSansCJK", StringComparison.OrdinalIgnoreCase) ||
                familyName.Equals("MSGothic", StringComparison.OrdinalIgnoreCase)
            );
        }

        private string GetFaceName(string familyName, bool isBold, bool isItalic)
        {
            string baseName = familyName.ToLowerInvariant();
            string style = "Regular";

            if (isBold && isItalic)
                style = "BoldItalic";
            else if (isBold)
                style = "Bold";
            else if (isItalic)
                style = "Italic";

            return $"{baseName}#{style}";
        }

        private string GetFontPath(string faceName)
        {
            try
            {
                _logger.LogInfo($"フォントパス解決開始: {faceName}", component: "JapaneseFontResolver");

                // faceName から実際のフォントファイルパスを決定
                var parts = faceName.Split('#');
                if (parts.Length != 2)
                {
                    _logger.LogWarning($"無効なfaceName形式: {faceName} (期待形式: family#style)", component: "JapaneseFontResolver");
                    return GetDefaultFontPath();
                }

                string familyName = parts[0].ToLowerInvariant();
                string style = parts[1].ToLowerInvariant();

                // 拡張されたフォントファイルマッピング
                var fontFileMap = new System.Collections.Generic.Dictionary<string, string>
                {
                    // IPAexフォント
                    ["ipaexmincho#regular"] = "ipaexm.ttf",
                    ["ipaexmincho#bold"] = "ipaexm.ttf",
                    ["ipaexmincho#italic"] = "ipaexm.ttf",
                    ["ipaexmincho#bolditalic"] = "ipaexm.ttf",

                    ["ipaexgothic#regular"] = "ipaexg.ttf",
                    ["ipaexgothic#bold"] = "ipaexg.ttf",
                    ["ipaexgothic#italic"] = "ipaexg.ttf",
                    ["ipaexgothic#bolditalic"] = "ipaexg.ttf",

                    // IPAフォント
                    ["ipamincho#regular"] = "ipam.ttf",
                    ["ipamincho#bold"] = "ipam.ttf",
                    ["ipamincho#italic"] = "ipam.ttf",
                    ["ipamincho#bolditalic"] = "ipam.ttf",

                    ["ipagothic#regular"] = "ipag.ttf",
                    ["ipagothic#bold"] = "ipag.ttf",
                    ["ipagothic#italic"] = "ipag.ttf",
                    ["ipagothic#bolditalic"] = "ipag.ttf",

                    // Noto Sans CJK
                    ["notosanscjk#regular"] = "NotoSansCJK.ttc",
                    ["notosanscjk#bold"] = "NotoSansCJK.ttc",
                    ["notosanscjk#italic"] = "NotoSansCJK.ttc",
                    ["notosanscjk#bolditalic"] = "NotoSansCJK.ttc",

                    // よく使われるフォント名の別名
                    ["msgothic#regular"] = "ipag.ttf",
                    ["msgothic#bold"] = "ipag.ttf",
                    ["msmincho#regular"] = "ipam.ttf",
                    ["msmincho#bold"] = "ipam.ttf",

                    // PDFSharpが要求する可能性のある一般的な名前
                    ["arial#regular"] = "ipaexg.ttf",
                    ["arial#bold"] = "ipaexg.ttf",
                    ["times#regular"] = "ipaexm.ttf",
                    ["times#bold"] = "ipaexm.ttf",
                    ["helvetica#regular"] = "ipaexg.ttf",
                    ["helvetica#bold"] = "ipaexg.ttf"
                };

                string key = $"{familyName}#{style}";
                _logger.LogInfo($"フォントマッピング検索: {key}", component: "JapaneseFontResolver");

                if (fontFileMap.TryGetValue(key, out string fileName))
                {
                    var fullPath = Path.Combine(_fontsDirectory, fileName);
                    if (File.Exists(fullPath))
                    {
                        _logger.LogInfo($"フォントマッピング成功: {key} -> {fileName} -> {fullPath}", component: "JapaneseFontResolver");
                        return fullPath;
                    }
                    else
                    {
                        _logger.LogWarning($"マッピングされたファイルが存在しません: {fullPath}", component: "JapaneseFontResolver");
                    }
                }

                _logger.LogWarning($"フォントマッピングが見つかりません: {key}", component: "JapaneseFontResolver");
                return GetDefaultFontPath();
            }
            catch (Exception ex)
            {
                _logger.LogError($"フォントパス解決エラー: {faceName}", ex, component: "JapaneseFontResolver");
                return GetDefaultFontPath();
            }
        }

        private string GetDefaultFontPath()
        {
            // デフォルトフォントの優先順位
            var defaultFonts = new[] { "ipaexg.ttf", "ipag.ttf", "ipaexm.ttf", "ipam.ttf", "NotoSansCJK.ttc" };

            foreach (var fontFile in defaultFonts)
            {
                var path = Path.Combine(_fontsDirectory, fontFile);
                if (File.Exists(path))
                {
                    _logger.LogInfo($"デフォルトフォント使用: {fontFile}", component: "JapaneseFontResolver");
                    return path;
                }
            }

            _logger.LogError($"デフォルトフォントが見つかりません: {_fontsDirectory}", component: "JapaneseFontResolver");
            return null;
        }
    }
}