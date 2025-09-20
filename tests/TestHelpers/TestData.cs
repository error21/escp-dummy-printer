using System;
using System.Collections.Generic;
using System.Text;

namespace EscPosDummyPrinter.Tests.TestHelpers
{
    public static class TestData
    {
        /// <summary>
        /// 基本的なESC/POSレシートデータ
        /// </summary>
        public static byte[] BasicReceiptData
        {
            get
            {
                var data = new List<byte>();

                // ESC @ - プリンタ初期化
                data.AddRange(new byte[] { 0x1B, 0x40 });

                // テキスト
                data.AddRange(Encoding.GetEncoding("shift_jis").GetBytes("*** 領収書 ***"));
                data.Add(0x0A); // LF
                data.Add(0x0A); // LF

                data.AddRange(Encoding.GetEncoding("shift_jis").GetBytes("商品名　　　　　　　　価格"));
                data.Add(0x0A); // LF
                data.AddRange(Encoding.GetEncoding("shift_jis").GetBytes("--------------------------------"));
                data.Add(0x0A); // LF

                data.AddRange(Encoding.GetEncoding("shift_jis").GetBytes("コーヒー　　　　　　　　300"));
                data.Add(0x0A); // LF
                data.AddRange(Encoding.GetEncoding("shift_jis").GetBytes("サンドイッチ　　　　　　500"));
                data.Add(0x0A); // LF
                data.Add(0x0A); // LF

                data.AddRange(Encoding.GetEncoding("shift_jis").GetBytes("合計　　　　　　　　　　800"));
                data.Add(0x0A); // LF
                data.Add(0x0A); // LF

                // ESC d 3 - 3行改行
                data.AddRange(new byte[] { 0x1B, 0x64, 0x03 });

                // GS V 0 - カット
                data.AddRange(new byte[] { 0x1D, 0x56, 0x00 });

                return data.ToArray();
            }
        }

        /// <summary>
        /// 制御コードを含むテストデータ
        /// </summary>
        public static byte[] ControlCodeData
        {
            get
            {
                var data = new List<byte>();

                // ESC @ - 初期化
                data.AddRange(new byte[] { 0x1B, 0x40 });

                // ESC ! 1 - 文字装飾
                data.AddRange(new byte[] { 0x1B, 0x21, 0x01 });

                data.AddRange(Encoding.UTF8.GetBytes("強調テキスト"));
                data.Add(0x0A); // LF

                // ESC ! 0 - 装飾解除
                data.AddRange(new byte[] { 0x1B, 0x21, 0x00 });

                data.AddRange(Encoding.UTF8.GetBytes("通常テキスト"));
                data.Add(0x0A); // LF

                // TAB
                data.Add(0x09);
                data.AddRange(Encoding.UTF8.GetBytes("タブ後テキスト"));
                data.Add(0x0A); // LF

                // FF - 改ページ
                data.Add(0x0C);

                return data.ToArray();
            }
        }

        /// <summary>
        /// UTF-8エンコーディングテストデータ
        /// </summary>
        public static byte[] Utf8Data
        {
            get
            {
                var text = "UTF-8テストデータ\n日本語文字列\n特殊文字: ©®™\n";
                return Encoding.UTF8.GetBytes(text);
            }
        }

        /// <summary>
        /// Shift_JISエンコーディングテストデータ
        /// </summary>
        public static byte[] ShiftJisData
        {
            get
            {
                var text = "Shift_JISテストデータ\nひらがな：あいうえお\nカタカナ：アイウエオ\n漢字：漢字表示\n";
                return Encoding.GetEncoding("shift_jis").GetBytes(text);
            }
        }

        /// <summary>
        /// 長いテキスト行のテストデータ
        /// </summary>
        public static byte[] LongLineData
        {
            get
            {
                var text = "これは非常に長いテキスト行で、80mm幅のレシート用紙の推奨42桁を超える長さのテキストです。このようなテキストは自動的に折り返されるべきです。";
                return Encoding.GetEncoding("shift_jis").GetBytes(text + "\n");
            }
        }

        /// <summary>
        /// 空データ
        /// </summary>
        public static byte[] EmptyData => new byte[0];

        /// <summary>
        /// 無効な制御コードを含むデータ
        /// </summary>
        public static byte[] InvalidControlCodeData
        {
            get
            {
                var data = new List<byte>();

                // 不明なESCコマンド
                data.AddRange(new byte[] { 0x1B, 0xFF });

                // 不明なGSコマンド
                data.AddRange(new byte[] { 0x1D, 0xFF });

                data.AddRange(Encoding.UTF8.GetBytes("テキスト"));

                // 不完全なコマンド（パラメータ不足）
                data.Add(0x1B); // ESC but no command

                return data.ToArray();
            }
        }

        /// <summary>
        /// バーコード/QRコードを含むデータ
        /// </summary>
        public static byte[] BarcodeData
        {
            get
            {
                var data = new List<byte>();

                data.AddRange(Encoding.UTF8.GetBytes("商品情報"));
                data.Add(0x0A);

                // ESC k - バーコード（簡易）
                data.AddRange(new byte[] { 0x1B, 0x6B, 0x01, 0x02, 0x03, 0x04 });

                data.Add(0x0A);
                data.AddRange(Encoding.UTF8.GetBytes("QRコード"));
                data.Add(0x0A);

                // GS k - バーコード
                data.AddRange(new byte[] { 0x1D, 0x6B, 0x02, 0x05, 0x01, 0x02, 0x03, 0x04, 0x05 });

                return data.ToArray();
            }
        }

        /// <summary>
        /// 最小限のテストデータ
        /// </summary>
        public static byte[] MinimalData
        {
            get
            {
                return Encoding.UTF8.GetBytes("テスト");
            }
        }

        /// <summary>
        /// 複数ページテストデータ
        /// </summary>
        public static byte[] MultiPageData
        {
            get
            {
                var data = new List<byte>();

                data.AddRange(Encoding.UTF8.GetBytes("ページ1"));
                data.Add(0x0A);

                // FF - 改ページ
                data.Add(0x0C);

                data.AddRange(Encoding.UTF8.GetBytes("ページ2"));
                data.Add(0x0A);

                // GS V 0 - カット（ページ区切り）
                data.AddRange(new byte[] { 0x1D, 0x56, 0x00 });

                data.AddRange(Encoding.UTF8.GetBytes("ページ3"));
                data.Add(0x0A);

                return data.ToArray();
            }
        }
    }
}