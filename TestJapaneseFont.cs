using System;
using System.IO;
using System.Text;
using System.Threading.Tasks;
using EscPosDummyPrinter.Data;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.CrossCutting;

class TestJapaneseFont
{
    static async Task Main(string[] args)
    {
        Console.WriteLine("日本語フォント文字化けテスト開始");

        // コンソールのエンコーディングをUTF-8に設定
        Console.OutputEncoding = Encoding.UTF8;

        try
        {
            // ログを初期化
            var logSettings = new LoggingSettings
            {
                LogDirectory = @"C:\temp\logs",
                LogLevel = "Debug",
                EnableConsoleOutput = true,
                MaxLogFileSizeMB = 10
            };
            var logger = new Logger(logSettings);

            // PDF生成器を初期化
            var pdfGenerator = new PdfGenerator(logger);

            // PDF設定
            var pdfSettings = new PdfSettings
            {
                PageWidthMm = 80.0f,
                MarginMm = 5.0f,
                FontFamily = "IPAexGothic",
                FontSize = 9.0f,
                ColumnsPerLine = 42
            };

            // 日本語テストテキスト
            var processedText = new ProcessedText
            {
                Content = "日本語テスト\nひらがな：あいうえお\nカタカナ：アイウエオ\n漢字：試験検証実行",
                TotalLines = 4,
                TotalPages = 1,
                DetectedEncoding = Encoding.UTF8
            };

            Console.WriteLine($"テスト文字列: {processedText.Content}");

            // フォントファイルディレクトリの確認
            var fontDir = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Fonts");
            Console.WriteLine($"フォントディレクトリ: {fontDir}");
            if (Directory.Exists(fontDir))
            {
                var fontFiles = Directory.GetFiles(fontDir, "*.ttf");
                Console.WriteLine($"利用可能フォントファイル数: {fontFiles.Length}");
                foreach (var fontFile in fontFiles)
                {
                    Console.WriteLine($"  - {Path.GetFileName(fontFile)}");
                }
            }
            else
            {
                Console.WriteLine("フォントディレクトリが存在しません");
            }

            // PDF生成実行
            Console.WriteLine("\nPDF生成開始...");
            var result = await pdfGenerator.GeneratePdfAsync(processedText, pdfSettings, "japanese-test");

            if (result.Success)
            {
                Console.WriteLine($"PDF生成成功: {result.OutputFilePath}");
                Console.WriteLine($"ファイルサイズ: {result.FileSizeBytes} bytes");
                Console.WriteLine($"ページ数: {result.PageCount}");

                if (File.Exists(result.OutputFilePath))
                {
                    Console.WriteLine("PDFファイルが存在することを確認");
                    var fileInfo = new FileInfo(result.OutputFilePath);
                    Console.WriteLine($"実際のファイルサイズ: {fileInfo.Length} bytes");
                    Console.WriteLine($"作成日時: {fileInfo.CreationTime}");
                }
                else
                {
                    Console.WriteLine("エラー: PDFファイルが見つかりません");
                }
            }
            else
            {
                Console.WriteLine($"PDF生成失敗: {result.Message}");
                if (result.Error != null)
                {
                    Console.WriteLine($"エラー詳細: {result.Error}");
                }
            }
        }
        catch (Exception ex)
        {
            Console.WriteLine($"例外が発生しました: {ex.Message}");
            Console.WriteLine($"スタックトレース: {ex.StackTrace}");
        }

        Console.WriteLine("\nテスト完了。Enterキーを押して終了...");
        Console.ReadLine();
    }
}