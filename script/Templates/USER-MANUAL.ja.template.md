# {{ProjectName}} ユーザーマニュアル

**バージョン:** {{Version}}
**最終更新:** {{CurrentDateTime}}

## 目次

1. [インストール](#インストール)
2. [基本的な使用方法](#基本的な使用方法)
3. [設定](#設定)
4. [印刷テスト](#印刷テスト)
5. [日本語フォント設定](#日本語フォント設定)
6. [高度な使用方法](#高度な使用方法)
7. [トラブルシューティング](#トラブルシューティング)

## インストール

### 前提条件

{{SystemRequirements}}

### ステップバイステップ手順

#### 1. パッケージの解凍
1. ダウンロードしたZIPファイルを任意のフォルダに解凍
2. 解凍先のパスに日本語文字が含まれていないことを確認

#### 2. 初回セットアップ
管理者権限でPowerShellを起動し、以下を実行：

```powershell
# 配布パッケージディレクトリに移動
cd "解凍したフォルダのパス"

# セットアップウィザードを実行
.\scripts\Setup-FirstTime.ps1
```

#### 3. 仮想プリンターのインストール
```powershell
# インストールスクリプトを実行
.\scripts\Install-VirtualPrinter.ps1
```

または、便利なバッチファイルを使用：
```cmd
# ダブルクリックして実行
.\scripts\install.bat
```

#### 4. インストール確認
```powershell
# ステータス確認
.\scripts\Get-VirtualPrinterStatus.ps1 -HealthCheck
```

## 基本的な使用方法

### アプリケーションの起動

#### 方法1: PowerShellから起動
```powershell
cd bin
.\EscPosDummyPrinter.exe
```

#### 方法2: 設定ファイル指定での起動
```powershell
.\EscPosDummyPrinter.exe --config "カスタム設定.yml"
```

#### 方法3: バックグラウンド起動
```powershell
Start-Process -FilePath ".\EscPosDummyPrinter.exe" -WindowStyle Hidden
```

### 基本的な印刷フロー

1. **{{ProjectName}}を起動**
   - アプリケーションが指定されたポート（デフォルト: 9100）で待機開始

2. **アプリケーションから印刷**
   - 使用するアプリケーションで「{{ProjectName}}」プリンターを選択
   - 通常通り印刷を実行

3. **出力確認**
   - `output`フォルダにPDFファイルが生成される
   - PDFを開いて印刷結果を確認

### 印刷データの流れ

```
[アプリケーション] → [Windowsプリンタースプーラー] → [{{ProjectName}}] → [PDFファイル]
                                                     ↓
                                              [リアルタイム監視画面]
```

## 設定

### 設定ファイルの場所

メイン設定ファイル: `bin\config.yml`

### 基本設定項目

{{ConfigurationExamples}}

### 設定の変更方法

#### 方法1: 設定管理スクリプトを使用
```powershell
# 現在の設定を表示
.\scripts\Manage-Configuration.ps1 -Action Get

# 設定値を変更
.\scripts\Manage-Configuration.ps1 -Action Set -Key "network.port" -Value "9200"

# 設定を検証
.\scripts\Manage-Configuration.ps1 -Action Validate
```

#### 方法2: 直接編集
1. `bin\config.yml`をテキストエディタで開く
2. 必要な設定を変更
3. ファイルを保存
4. アプリケーションを再起動

### 重要な設定項目

#### ネットワーク設定
```yaml
network:
  bindAddress: 127.0.0.1    # バインドアドレス（通常は変更不要）
  port: 9100               # 待ち受けポート
  maxConnections: 10       # 最大同時接続数
  timeout: 30000          # タイムアウト（ミリ秒）
```

#### 出力設定
```yaml
output:
  outputDirectory: "./output"  # PDF出力先ディレクトリ
  pdf:
    pageWidthMm: 80.0         # PDFページ幅（mm）
    fontFamily: "IPA Gothic"  # 使用フォント
    fontSize: 9.0            # フォントサイズ
    margins:
      top: 5.0               # 上マージン（mm）
      bottom: 5.0            # 下マージン（mm）
      left: 5.0              # 左マージン（mm）
      right: 5.0             # 右マージン（mm）
```

#### ログ設定
```yaml
logging:
  logLevel: Info               # ログレベル（Debug, Info, Warning, Error）
  enableConsoleOutput: true    # コンソール出力の有効/無効
  logFile: "./logs/escpos.log" # ログファイルのパス
  maxLogSizeMB: 10            # ログファイル最大サイズ（MB）
  maxLogFiles: 5              # ログファイル保持数
```

## 印刷テスト

### テストスクリプトを使用したテスト

```powershell
# サンプル印刷テストを実行
.\examples\Test-PrintExample.ps1 -TestType Simple

# レシート形式のテスト
.\examples\Test-PrintExample.ps1 -TestType Receipt

# 日本語フォントテスト
.\examples\Test-PrintExample.ps1 -TestType Japanese

# バーコードテスト
.\examples\Test-PrintExample.ps1 -TestType Barcode
```

### 手動テスト

1. **メモ帳から印刷**
   - メモ帳でテキストファイルを開く
   - [ファイル] → [印刷]を選択
   - プリンター名で「{{ProjectName}}」を選択
   - [印刷]をクリック

2. **結果確認**
   - `output`フォルダに新しいPDFファイルが作成されることを確認
   - PDFを開いて内容が正しく表示されることを確認

### 印刷時の注意点

- **フォント**: 日本語文字を正しく表示するには適切なフォントの設定が必要
- **用紙サイズ**: レシートプリンター向けの場合、用紙幅の設定を適切に行う
- **エンコーディング**: 文字化けが発生する場合は、アプリケーションの文字エンコーディング設定を確認

## 日本語フォント設定

詳細は[フォント設定ガイド](../fonts/FONT-INFO.md)を参照してください。

### 推奨フォント

1. **IPA Gothic** (推奨)
   - 無料で利用可能
   - 日本語表示に最適化

2. **Noto Sans CJK**
   - Google製フォント
   - 多言語対応

### 設定手順

1. フォントをダウンロード・インストール
2. `config.yml`でフォント名を指定
3. テスト印刷で動作確認

```yaml
output:
  pdf:
    fontFamily: "IPA Gothic"  # インストールしたフォント名
```

## 高度な使用方法

### コマンドライン引数

```powershell
# ヘルプ表示
.\EscPosDummyPrinter.exe --help

# 設定ファイル指定
.\EscPosDummyPrinter.exe --config "custom.yml"

# ログレベル指定
.\EscPosDummyPrinter.exe --log-level Debug

# バックグラウンド実行
.\EscPosDummyPrinter.exe --no-console

# バージョン情報表示
.\EscPosDummyPrinter.exe --version
```

### 環境変数による設定上書き

```powershell
# 環境変数を設定
$env:ESCPOS_PORT = "9200"
$env:ESCPOS_OUTPUT_DIR = "D:\PrintOutput"
$env:ESCPOS_LOG_LEVEL = "Debug"

# アプリケーション起動
.\EscPosDummyPrinter.exe
```

### 複数インスタンスの実行

```powershell
# ポート9100で起動
.\EscPosDummyPrinter.exe --port 9100 --output-dir "output1"

# 別のPowerShellウィンドウでポート9101で起動
.\EscPosDummyPrinter.exe --port 9101 --output-dir "output2"
```

### 自動起動の設定

#### Windows サービスとして登録
```powershell
# サービス登録（管理者権限が必要）
sc create "{{ProjectName}}" binPath= "フルパス\EscPosDummyPrinter.exe --service"
sc config "{{ProjectName}}" start= auto

# サービス開始
sc start "{{ProjectName}}"
```

#### タスクスケジューラーを使用
1. タスクスケジューラーを開く
2. 基本タスクの作成を選択
3. トリガーを「コンピューターの起動時」に設定
4. 操作で`EscPosDummyPrinter.exe`を指定

## トラブルシューティング

一般的な問題については[トラブルシューティングガイド](TROUBLESHOOTING.md)を参照してください。

### よくある問題

#### プリンターが見つからない
**症状**: アプリケーションで「{{ProjectName}}」プリンターが見つからない

**解決方法**:
1. プリンターが正しくインストールされているか確認
2. Windowsのプリンター設定で「{{ProjectName}}」が表示されているか確認
3. 管理者権限でインストールスクリプトを再実行

#### 印刷データがサーバーに届かない
**症状**: 印刷しても出力フォルダにファイルが生成されない

**解決方法**:
1. {{ProjectName}}アプリケーションが起動しているか確認
2. ファイアウォール設定を確認
3. ポート番号の設定を確認

#### 文字化けが発生する
**症状**: 日本語文字が正しく表示されない

**解決方法**:
1. 適切な日本語フォントがインストールされているか確認
2. `config.yml`のフォント設定を確認
3. アプリケーションの文字エンコーディング設定を確認

#### アプリケーションが起動しない
**症状**: EscPosDummyPrinter.exeが起動しない

**解決方法**:
1. .NET Framework 4.8がインストールされているか確認
2. 必要なDLLファイルが存在するか確認
3. ログファイルでエラー内容を確認

### ログファイルの確認

```powershell
# 最新のログを表示
Get-Content .\logs\escpos.log -Tail 50

# エラーログのみを表示
Get-Content .\logs\escpos.log | Where-Object { $_ -like "*ERROR*" }

# リアルタイムでログを監視
Get-Content .\logs\escpos.log -Wait
```

### サポートへの問い合わせ

問題が解決しない場合は、以下の情報とともにサポートにお問い合わせください：

1. **環境情報**
   - Windowsのバージョン
   - .NET Frameworkのバージョン
   - {{ProjectName}}のバージョン（{{Version}}）

2. **問題の詳細**
   - 発生した問題の詳細な説明
   - 再現手順
   - エラーメッセージ

3. **ログ情報**
   - ログファイル（`logs\escpos.log`）の関連部分
   - イベントビューアーのエラーログ（もしあれば）

---

**{{ProjectName}} Version {{Version}}**
**{{Author}}**
**ドキュメント生成日時: {{CurrentDateTime}}**