# ESC/POS仮想プリンターテスト印刷スクリプト

param(
    [string]$PrinterName = "ESC_POS_Virtual_Printer",
    [string]$TestType = "basic"  # basic, japanese, receipt, escpos
)

# テストデータ定義
$TestData = @{
    basic = @"
=== 基本テスト印刷 ===
Test Print: $(Get-Date)
英数字: ABCDEFGHIJKLMNOPQRSTUVWXYZ
数字: 0123456789
記号: !"#$%&'()*+,-./:;<=>?@[\]^_``{|}~
"@

    japanese = @"
=== 日本語テスト印刷 ===
テスト印刷: $(Get-Date)
ひらがな: あいうえおかきくけこさしすせそたちつてと
カタカナ: アイウエオカキクケコサシスセソタチツテト
漢字: 試験検証実行処理結果確認
"@

    receipt = @"
================================
          レシート
================================
店舗名: サンプルストア
住所: 東京都千代田区1-1-1
TEL: 03-1234-5678

日時: $(Get-Date -Format 'yyyy年MM月dd日 HH:mm:ss')
レジ: No.001
--------------------------------
商品名                    金額
--------------------------------
りんご                    150円
バナナ                    200円
オレンジ                  300円
牛乳(1L)                  250円
パン                      180円
--------------------------------
小計                     1,080円
消費税(10%)                108円
--------------------------------
合計                     1,188円
お預かり                 2,000円
お釣り                     812円
================================
    ありがとうございました
================================
"@

    escpos = @"
$([char]27)@$([char]27)E$([char]1)ESC/POS Command Test$([char]27)E$([char]0)
$([char]27)a$([char]1)Center Alignment Test$([char]27)a$([char]0)
$([char]27)!$([char]16)Large Text Test$([char]27)!$([char]0)
$([char]27)4Underline Test$([char]27)5
Bold: $([char]27)E$([char]1)Bold Text$([char]27)E$([char]0)
Cut Command: $([char]29)V$([char]1)
"@
}

Write-Host "=== ESC/POS仮想プリンターテスト ===" -ForegroundColor Green
Write-Host "プリンター: $PrinterName"
Write-Host "テストタイプ: $TestType"
Write-Host ""

try {
    # プリンター存在確認
    $printer = Get-Printer -Name $PrinterName -ErrorAction SilentlyContinue
    if (-not $printer) {
        Write-Error "プリンター '$PrinterName' が見つかりません。"
        Write-Host "まず Create-VirtualPrinter.ps1 を実行してプリンターを作成してください。" -ForegroundColor Yellow
        exit 1
    }

    # プリンター状態確認
    Write-Host "プリンター状態: $($printer.PrinterStatus)" -ForegroundColor Cyan
    Write-Host "ポート: $($printer.PortName)" -ForegroundColor Cyan
    Write-Host ""

    # テストデータ取得
    if (-not $TestData.ContainsKey($TestType)) {
        Write-Error "無効なテストタイプ: $TestType"
        Write-Host "利用可能なテストタイプ: $($TestData.Keys -join ', ')" -ForegroundColor Yellow
        exit 1
    }

    $testContent = $TestData[$TestType]

    # 印刷実行
    Write-Host "テスト印刷を実行しています..." -ForegroundColor Yellow
    Write-Host "印刷内容プレビュー:" -ForegroundColor Cyan
    Write-Host $testContent -ForegroundColor Gray
    Write-Host ""

    # 一時ファイルに保存してから印刷
    $tempFile = [System.IO.Path]::GetTempFileName()
    $testContent | Out-File -FilePath $tempFile -Encoding UTF8

    # 印刷実行
    Start-Process -FilePath "notepad.exe" -ArgumentList "/p `"$tempFile`"" -WindowStyle Hidden

    # 代替方法: PowerShell直接印刷
    try {
        $testContent | Out-Printer -Name $PrinterName
        Write-Host "✅ 印刷コマンドを送信しました。" -ForegroundColor Green
    } catch {
        Write-Warning "Out-Printer での印刷に失敗しました: $($_.Exception.Message)"
        Write-Host "代替方法として、Notepadから印刷を試行しています..." -ForegroundColor Yellow
    }

    # 一時ファイル削除
    Start-Sleep -Seconds 2
    Remove-Item $tempFile -ErrorAction SilentlyContinue

    Write-Host ""
    Write-Host "=== 確認事項 ===" -ForegroundColor Cyan
    Write-Host "1. ESC/POSダミープリンターサーバーが起動していることを確認"
    Write-Host "2. サーバーのログで印刷データ受信を確認"
    Write-Host "3. 生成されたPDFファイルを確認 (C:\out\ ディレクトリ)"

} catch {
    Write-Error "テスト印刷中にエラーが発生しました: $($_.Exception.Message)"
    exit 1
}

Write-Host "`nテスト印刷が完了しました！" -ForegroundColor Green