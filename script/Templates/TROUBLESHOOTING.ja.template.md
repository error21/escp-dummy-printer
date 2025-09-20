# {{ProjectName}} トラブルシューティングガイド

**バージョン:** {{Version}}
**最終更新:** {{CurrentDateTime}}

このガイドでは、{{ProjectName}}の使用中に発生する可能性のある問題と解決方法について説明します。

## 目次

1. [一般的な問題](#一般的な問題)
2. [インストール関連の問題](#インストール関連の問題)
3. [プリンター関連の問題](#プリンター関連の問題)
4. [印刷関連の問題](#印刷関連の問題)
5. [フォント・文字化け関連の問題](#フォント文字化け関連の問題)
6. [ネットワーク関連の問題](#ネットワーク関連の問題)
7. [パフォーマンス関連の問題](#パフォーマンス関連の問題)
8. [ログの確認方法](#ログの確認方法)
9. [診断ツール](#診断ツール)
10. [サポートへの問い合わせ](#サポートへの問い合わせ)

## 一般的な問題

### Q1: アプリケーションが起動しない

**症状**: `EscPosDummyPrinter.exe`をダブルクリックしても何も起こらない

**原因と解決方法**:

1. **.NET Framework不足**
   ```powershell
   # .NET Framework 4.8がインストールされているか確認
   Get-ItemProperty "HKLM:SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full\" -Name Release
   ```
   - 値が528040以上であることを確認
   - 不足している場合は[Microsoftサイト](https://dotnet.microsoft.com/download/dotnet-framework/net48)からダウンロード

2. **必要なファイルの不足**
   ```powershell
   # 必要なファイルが存在するか確認
   .\scripts\Get-VirtualPrinterStatus.ps1 -Detailed
   ```

3. **アクセス権限の問題**
   ```powershell
   # 管理者権限でPowerShellを起動してから実行
   Start-Process PowerShell -Verb RunAs
   ```

4. **ウイルス対策ソフトウェアの干渉**
   - ウイルス対策ソフトの例外設定に追加
   - 一時的にリアルタイム保護を無効にしてテスト

**解決確認**:
```powershell
# バージョン情報が表示されれば正常
.\bin\EscPosDummyPrinter.exe --version
```

### Q2: 設定ファイルが読み込まれない

**症状**: 設定を変更してもアプリケーションの動作が変わらない

**原因と解決方法**:

1. **設定ファイルの構文エラー**
   ```powershell
   # 設定ファイルの構文を検証
   .\scripts\Manage-Configuration.ps1 -Action Validate
   ```

2. **設定ファイルのパス問題**
   ```powershell
   # 設定ファイルの場所を確認
   Get-ChildItem .\bin\*.yml
   ```

3. **エンコーディングの問題**
   - 設定ファイルをUTF-8で保存し直す
   - BOM付きUTF-8は避ける

**解決確認**:
```powershell
# 現在の設定を表示
.\scripts\Manage-Configuration.ps1 -Action Get
```

## インストール関連の問題

### Q3: 仮想プリンターのインストールに失敗する

**症状**: `Install-VirtualPrinter.ps1`を実行してもプリンターが作成されない

**原因と解決方法**:

1. **管理者権限不足**
   ```powershell
   # 現在の権限を確認
   $currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
   $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
   ```
   - Falseの場合は管理者権限でPowerShellを起動

2. **Print Spoolerサービスの問題**
   ```powershell
   # Print Spoolerサービスの状態を確認
   Get-Service -Name "Spooler"

   # 停止している場合は開始
   Start-Service -Name "Spooler"
   ```

3. **既存プリンターとの競合**
   ```powershell
   # 同名のプリンターが既に存在するか確認
   Get-Printer -Name "{{ProjectName}}" -ErrorAction SilentlyContinue

   # 存在する場合は削除してから再インストール
   .\scripts\Uninstall-VirtualPrinter.ps1
   .\scripts\Install-VirtualPrinter.ps1
   ```

**解決確認**:
```powershell
# プリンターリストに表示されることを確認
Get-Printer | Where-Object { $_.Name -like "*{{ProjectName}}*" }
```

### Q4: アンインストールできない

**症状**: `Uninstall-VirtualPrinter.ps1`を実行してもプリンターが削除されない

**原因と解決方法**:

1. **印刷ジョブが残っている**
   ```powershell
   # 印刷キューを確認
   Get-PrintJob -PrinterName "{{ProjectName}}"

   # 印刷ジョブをクリア
   Get-PrintJob -PrinterName "{{ProjectName}}" | Remove-PrintJob
   ```

2. **手動削除**
   ```powershell
   # 強制削除
   Remove-Printer -Name "{{ProjectName}}" -Confirm:$false -ErrorAction SilentlyContinue
   ```

3. **Windowsの設定から削除**
   - [設定] → [デバイス] → [プリンターとスキャナー]
   - {{ProjectName}}を選択して削除

## プリンター関連の問題

### Q5: プリンターリストに表示されない

**症状**: アプリケーションのプリンター選択画面に{{ProjectName}}が表示されない

**原因と解決方法**:

1. **プリンタードライバーの問題**
   ```powershell
   # プリンタードライバーを確認
   Get-PrinterDriver | Where-Object { $_.Name -like "*Generic*" }

   # Generic/Text Onlyドライバーがない場合は追加
   Add-PrinterDriver -Name "Generic / Text Only"
   ```

2. **プリンターの状態確認**
   ```powershell
   # プリンターの詳細状態を確認
   Get-Printer -Name "{{ProjectName}}" | Format-List *
   ```

3. **プリンターのリセット**
   ```powershell
   # プリンターを一旦削除して再作成
   .\scripts\Uninstall-VirtualPrinter.ps1
   .\scripts\Install-VirtualPrinter.ps1
   ```

## 印刷関連の問題

### Q6: 印刷してもPDFファイルが生成されない

**症状**: アプリケーションから印刷してもoutputフォルダにファイルが作成されない

**原因と解決方法**:

1. **{{ProjectName}}アプリケーションが起動していない**
   ```powershell
   # プロセスを確認
   Get-Process -Name "EscPosDummyPrinter" -ErrorAction SilentlyContinue

   # 起動していない場合は起動
   .\bin\EscPosDummyPrinter.exe
   ```

2. **出力ディレクトリの権限問題**
   ```powershell
   # 出力ディレクトリの権限を確認
   Get-Acl .\output

   # ディレクトリが存在しない場合は作成
   if (-not (Test-Path .\output)) { New-Item -Path .\output -ItemType Directory }
   ```

3. **ポート設定の不一致**
   ```powershell
   # 設定ファイルのポート番号を確認
   .\scripts\Manage-Configuration.ps1 -Action Get | Select-String "port"

   # ネットワーク接続を確認
   netstat -an | findstr ":9100"
   ```

**解決確認**:
```powershell
# テスト印刷を実行
.\examples\Test-PrintExample.ps1 -TestType Simple

# 出力ファイルが生成されたか確認
Get-ChildItem .\output -Name "*.pdf" | Sort-Object LastWriteTime -Descending | Select-Object -First 5
```

### Q7: 印刷データが文字化けする

詳細は[フォント・文字化け関連の問題](#フォント文字化け関連の問題)を参照してください。

## フォント・文字化け関連の問題

### Q8: 日本語文字が正しく表示されない

**症状**: PDFに出力された日本語文字が文字化けしている

**原因と解決方法**:

1. **適切なフォントがインストールされていない**
   ```powershell
   # システムにインストールされているフォントを確認
   Get-ChildItem -Path "$env:SystemRoot\Fonts" | Where-Object { $_.Name -like "*gothic*" -or $_.Name -like "*ipa*" }
   ```

   **推奨フォント**:
   - IPA Gothic (`ipaexg.ttf`)
   - Noto Sans CJK

   **インストール方法**:
   1. [IPA フォントサイト](https://moji.or.jp/ipafont/)からダウンロード
   2. フォントファイルを右クリック → "インストール"

2. **設定ファイルのフォント指定が間違っている**
   ```powershell
   # 現在のフォント設定を確認
   .\scripts\Manage-Configuration.ps1 -Action Get | Select-String "fontFamily"

   # 正しいフォント名に変更
   .\scripts\Manage-Configuration.ps1 -Action Set -Key "output.pdf.fontFamily" -Value "IPA Gothic"
   ```

3. **フォント名の大文字・小文字の問題**
   ```yaml
   # 正しい例
   output:
     pdf:
       fontFamily: "IPA Gothic"  # 正確なフォント名を使用
   ```

**解決確認**:
```powershell
# 日本語フォントのテスト印刷
.\examples\Test-PrintExample.ps1 -TestType Japanese
```

### Q9: フォントサイズが正しくない

**症状**: 印刷されたテキストが大きすぎる・小さすぎる

**解決方法**:
```powershell
# フォントサイズを調整
.\scripts\Manage-Configuration.ps1 -Action Set -Key "output.pdf.fontSize" -Value "9.0"

# 用紙幅も調整が必要な場合
.\scripts\Manage-Configuration.ps1 -Action Set -Key "output.pdf.pageWidthMm" -Value "80.0"
```

## ネットワーク関連の問題

### Q10: ポートが使用中エラー

**症状**: "ポート9100は既に使用されています"のエラーが発生

**原因と解決方法**:

1. **他のアプリケーションがポートを使用している**
   ```powershell
   # ポートを使用しているプロセスを確認
   netstat -ano | findstr ":9100"

   # プロセスIDから実行ファイル名を確認
   Get-Process -Id <PID>
   ```

2. **ポート番号を変更**
   ```powershell
   # 別のポート番号に変更
   .\scripts\Manage-Configuration.ps1 -Action Set -Key "network.port" -Value "9101"
   ```

3. **ファイアウォールの設定**
   ```powershell
   # Windows Defenderファイアウォールの受信規則を追加
   New-NetFirewallRule -DisplayName "{{ProjectName}}" -Direction Inbound -Protocol TCP -LocalPort 9100 -Action Allow
   ```

### Q11: 外部からアクセスできない

**症状**: 同一ネットワーク内の他のPCから印刷できない

**解決方法**:

1. **バインドアドレスの変更**
   ```powershell
   # 全てのネットワークインターフェースでリッスン
   .\scripts\Manage-Configuration.ps1 -Action Set -Key "network.bindAddress" -Value "0.0.0.0"
   ```

2. **ファイアウォール設定**
   ```powershell
   # プライベートネットワークでのアクセスを許可
   New-NetFirewallRule -DisplayName "{{ProjectName}} External" -Direction Inbound -Protocol TCP -LocalPort 9100 -Action Allow -Profile Private
   ```

## パフォーマンス関連の問題

### Q12: 印刷処理が遅い

**症状**: 印刷データの処理に時間がかかりすぎる

**解決方法**:

1. **ログレベルの調整**
   ```powershell
   # ログレベルをInfoまたはWarningに設定
   .\scripts\Manage-Configuration.ps1 -Action Set -Key "logging.logLevel" -Value "Info"
   ```

2. **同時接続数の調整**
   ```powershell
   # 最大接続数を増加
   .\scripts\Manage-Configuration.ps1 -Action Set -Key "network.maxConnections" -Value "20"
   ```

3. **出力ディレクトリの場所**
   ```powershell
   # SSD上のディレクトリに変更
   .\scripts\Manage-Configuration.ps1 -Action Set -Key "output.outputDirectory" -Value "C:\FastDrive\PrintOutput"
   ```

### Q13: メモリ使用量が多い

**症状**: アプリケーションのメモリ使用量が増加し続ける

**解決方法**:

1. **定期的な再起動**
   ```powershell
   # タスクスケジューラーで定期再起動を設定
   # または、アプリケーションを定期的に再起動
   ```

2. **古いファイルの削除**
   ```powershell
   # 古い出力ファイルを削除（30日以上前）
   Get-ChildItem .\output -File | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-30) } | Remove-Item

   # 古いログファイルを削除
   Get-ChildItem .\logs -File | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } | Remove-Item
   ```

## ログの確認方法

### 基本的なログ確認

```powershell
# 最新のログエントリを表示
Get-Content .\logs\escpos.log -Tail 20

# エラーログのみを表示
Get-Content .\logs\escpos.log | Where-Object { $_ -like "*ERROR*" }

# 特定の日付のログを表示
Get-Content .\logs\escpos.log | Where-Object { $_ -like "*2024-01-15*" }

# リアルタイムでログを監視
Get-Content .\logs\escpos.log -Wait
```

### ログレベルの調整

```powershell
# デバッグレベルに変更（詳細なログが出力される）
.\scripts\Manage-Configuration.ps1 -Action Set -Key "logging.logLevel" -Value "Debug"

# 通常レベルに戻す
.\scripts\Manage-Configuration.ps1 -Action Set -Key "logging.logLevel" -Value "Info"
```

### ログの分析

```powershell
# 印刷データ受信ログを確認
Get-Content .\logs\escpos.log | Where-Object { $_ -like "*Received*" }

# PDF生成ログを確認
Get-Content .\logs\escpos.log | Where-Object { $_ -like "*PDF*" }

# エラー統計
Get-Content .\logs\escpos.log | Where-Object { $_ -like "*ERROR*" } | Group-Object { ($_ -split " ")[3] }
```

## 診断ツール

### 統合診断

```powershell
# 包括的なシステム診断
.\scripts\Get-VirtualPrinterStatus.ps1 -Detailed -HealthCheck

# JSON形式で結果をエクスポート
.\scripts\Get-VirtualPrinterStatus.ps1 -OutputFormat JSON -ExportPath "diagnostic-report.json"
```

### ネットワーク診断

```powershell
# ポート接続テスト
Test-NetConnection -ComputerName "localhost" -Port 9100

# {{ProjectName}}プロセスの確認
Get-Process -Name "*EscPos*" | Format-Table Name, Id, CPU, WorkingSet
```

### ファイルシステム診断

```powershell
# 必要なファイルの存在確認
$requiredFiles = @(
    ".\bin\EscPosDummyPrinter.exe",
    ".\bin\config.yml",
    ".\scripts\Install-VirtualPrinter.ps1"
)

foreach ($file in $requiredFiles) {
    if (Test-Path $file) {
        Write-Host "✓ $file" -ForegroundColor Green
    } else {
        Write-Host "✗ $file" -ForegroundColor Red
    }
}
```

### プリンター診断

```powershell
# プリンター状態の詳細確認
Get-Printer -Name "{{ProjectName}}" | Format-List *

# プリンタードライバー確認
Get-PrinterDriver | Where-Object { $_.Name -like "*Generic*" }

# 印刷キューの確認
Get-PrintJob -PrinterName "{{ProjectName}}"
```

## サポートへの問い合わせ

問題が解決しない場合は、以下の情報を収集してサポートにお問い合わせください：

### 基本情報の収集

```powershell
# システム情報の収集
$systemInfo = @{
    OS = Get-WmiObject -Class Win32_OperatingSystem | Select-Object Caption, Version, Architecture
    DotNet = Get-ItemProperty "HKLM:SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full\" -Name Release
    PowerShell = $PSVersionTable.PSVersion
    AppVersion = "{{Version}}"
}

$systemInfo | ConvertTo-Json
```

### ログ情報の収集

```powershell
# 過去24時間のエラーログを収集
$yesterday = (Get-Date).AddDays(-1)
Get-Content .\logs\escpos.log | Where-Object {
    $line = $_
    try {
        $timestamp = [DateTime]::ParseExact(($line -split " ")[0..1] -join " ", "yyyy-MM-dd HH:mm:ss", $null)
        $timestamp -gt $yesterday
    } catch { $false }
} | Where-Object { $_ -like "*ERROR*" -or $_ -like "*WARN*" }
```

### 診断レポートの生成

```powershell
# 診断レポートをファイルに出力
$reportPath = "diagnostic-report-$(Get-Date -Format 'yyyyMMdd-HHmmss').txt"

@"
{{ProjectName}} 診断レポート
生成日時: $(Get-Date)
バージョン: {{Version}}

=== システム情報 ===
$($systemInfo | ConvertTo-Json)

=== プリンター状態 ===
$(Get-Printer -Name "{{ProjectName}}" -ErrorAction SilentlyContinue | Format-List * | Out-String)

=== 最新のエラーログ ===
$(Get-Content .\logs\escpos.log -Tail 50 | Where-Object { $_ -like "*ERROR*" -or $_ -like "*WARN*" })

=== 設定情報 ===
$(Get-Content .\bin\config.yml)
"@ | Out-File -FilePath $reportPath -Encoding UTF8

Write-Host "診断レポートを生成しました: $reportPath" -ForegroundColor Green
```

### 問い合わせテンプレート

```
件名: {{ProjectName}} v{{Version}} - [問題の概要]

【環境情報】
- OS: Windows [バージョン]
- .NET Framework: [バージョン]
- {{ProjectName}}: {{Version}}

【問題の詳細】
- 発生した問題:
- 再現手順:
- エラーメッセージ:

【試した解決方法】
- [試行した内容]

【添付ファイル】
- 診断レポート: diagnostic-report-[日時].txt
- スクリーンショット: [問題を示す画像]
```

---

**{{ProjectName}} Version {{Version}}**
**{{Author}}**
**最終更新: {{CurrentDateTime}}**

このガイドで解決しない問題については、[GitHub Issues](https://github.com/{{Author}}/{{ProjectName}}/issues)または公式サポートチャンネルまでお問い合わせください。