# {{ProjectName}} 設定リファレンス

**バージョン:** {{Version}}
**最終更新:** {{CurrentDateTime}}

このドキュメントでは、{{ProjectName}}の設定ファイル（`config.yml`）の全設定項目について詳しく説明します。

## 目次

1. [設定ファイル概要](#設定ファイル概要)
2. [network セクション](#network-セクション)
3. [output セクション](#output-セクション)
4. [logging セクション](#logging-セクション)
5. [performance セクション](#performance-セクション)
6. [security セクション](#security-セクション)
7. [environment セクション](#environment-セクション)
8. [設定例](#設定例)
9. [環境変数による上書き](#環境変数による上書き)
10. [設定の検証](#設定の検証)

## 設定ファイル概要

### ファイル場所
- **メイン設定**: `bin\config.yml`
- **バックアップ**: 設定変更前に自動的にバックアップが作成されます

### ファイル形式
- **形式**: YAML
- **エンコーディング**: UTF-8（BOMなし）
- **インデント**: スペース2文字

### 基本構造
```yaml
network:        # ネットワーク関連の設定
  # ...
output:         # 出力関連の設定
  # ...
logging:        # ログ関連の設定
  # ...
performance:    # パフォーマンス関連の設定
  # ...
security:       # セキュリティ関連の設定
  # ...
environment:    # 環境固有の設定
  # ...
```

## network セクション

ネットワーク通信に関する設定を行います。

### 基本設定

```yaml
network:
  bindAddress: "127.0.0.1"     # バインドするIPアドレス
  port: 9100                   # 待ち受けポート番号
  maxConnections: 10           # 最大同時接続数
  timeout: 30000              # タイムアウト（ミリ秒）
  enableKeepalive: true        # キープアライブの有効化
  keepaliveInterval: 5000      # キープアライブ間隔（ミリ秒）
```

#### bindAddress
- **型**: 文字列
- **デフォルト**: `"127.0.0.1"`
- **説明**: サーバーがバインドするIPアドレス
- **指定可能な値**:
  - `"127.0.0.1"`: ローカルホストのみ
  - `"0.0.0.0"`: 全てのネットワークインターフェース
  - 特定のIPアドレス: 指定したアドレスのみ

**使用例**:
```yaml
network:
  bindAddress: "0.0.0.0"  # 外部からのアクセスを許可
```

#### port
- **型**: 整数
- **デフォルト**: `9100`
- **範囲**: 1-65535
- **説明**: TCP待ち受けポート番号
- **注意**: 他のアプリケーションが使用していないポートを指定

**使用例**:
```yaml
network:
  port: 9200  # 標準のESC/POSポート（9100）と重複を避ける
```

#### maxConnections
- **型**: 整数
- **デフォルト**: `10`
- **範囲**: 1-1000
- **説明**: 同時に受け入れる最大接続数
- **推奨値**:
  - 小規模環境: 5-10
  - 中規模環境: 20-50
  - 大規模環境: 100以上

#### timeout
- **型**: 整数
- **デフォルト**: `30000`
- **単位**: ミリ秒
- **説明**: 接続タイムアウト時間
- **推奨値**: 10000-60000（10秒-1分）

### 高度な設定

```yaml
network:
  # 接続制御
  connectionQueue: 50          # 接続待機キューサイズ
  receiveBufferSize: 8192     # 受信バッファサイズ（バイト）
  sendBufferSize: 8192        # 送信バッファサイズ（バイト）

  # セキュリティ
  allowedHosts:               # 接続を許可するホスト（IPアドレス）
    - "127.0.0.1"
    - "192.168.1.0/24"

  # プロトコル設定
  enableNagle: false          # Nagleアルゴリズムの有効化
  enableLinger: true          # Lingerオプションの有効化
  lingerTime: 5               # Linger時間（秒）
```

## output セクション

印刷データの出力に関する設定を行います。

### 基本設定

```yaml
output:
  outputDirectory: "./output"   # 出力ディレクトリパス
  filenamePattern: "print-{timestamp}-{counter}.pdf"  # ファイル名パターン
  enableTimestamp: true        # タイムスタンプの付与
  enableCounter: true          # 連番の付与
  maxFiles: 1000              # 最大ファイル数
  autoCleanup: true           # 古いファイルの自動削除
  cleanupDays: 30             # ファイル保持期間（日）
```

#### outputDirectory
- **型**: 文字列
- **デフォルト**: `"./output"`
- **説明**: PDF等の出力ファイルを保存するディレクトリ
- **注意**:
  - 相対パスの場合は実行ファイルからの相対位置
  - ディレクトリが存在しない場合は自動作成
  - 書き込み権限が必要

**使用例**:
```yaml
output:
  outputDirectory: "C:\\PrintOutput"     # 絶対パス
  # または
  outputDirectory: "./output/receipts"   # 相対パス
```

#### filenamePattern
- **型**: 文字列
- **デフォルト**: `"print-{timestamp}-{counter}.pdf"`
- **説明**: 出力ファイル名のパターン
- **利用可能な変数**:
  - `{timestamp}`: タイムスタンプ（yyyyMMdd-HHmmss形式）
  - `{counter}`: 連番（001, 002, ...）
  - `{date}`: 日付（yyyyMMdd形式）
  - `{time}`: 時刻（HHmmss形式）
  - `{uuid}`: UUID

**使用例**:
```yaml
output:
  filenamePattern: "receipt-{date}-{counter}.pdf"
  # 結果: receipt-20240115-001.pdf
```

### PDF設定

```yaml
output:
  pdf:
    pageWidthMm: 80.0           # ページ幅（ミリメートル）
    pageHeightMm: 0             # ページ高さ（0=自動）
    fontFamily: "IPA Gothic"    # フォントファミリー
    fontSize: 9.0               # フォントサイズ（ポイント）
    lineHeight: 1.2             # 行間倍率
    quality: 95                 # PDF品質（1-100）
    compression: true           # 圧縮の有効化

    # マージン設定
    margins:
      top: 5.0                  # 上マージン（mm）
      bottom: 5.0               # 下マージン（mm）
      left: 5.0                 # 左マージン（mm）
      right: 5.0                # 右マージン（mm）

    # フォント設定
    fonts:
      primary: "IPA Gothic"     # メインフォント
      fallback:                 # フォールバック
        - "MS Gothic"
        - "Meiryo"
        - "Arial Unicode MS"

    # 色設定
    colors:
      text: "#000000"           # テキスト色
      background: "#FFFFFF"     # 背景色
      border: "#CCCCCC"         # 罫線色
```

#### pageWidthMm
- **型**: 浮動小数点数
- **デフォルト**: `80.0`
- **単位**: ミリメートル
- **説明**: PDFページの幅
- **一般的な値**:
  - レシートプリンター: 58mm, 80mm
  - A4用紙: 210mm
  - Letter用紙: 216mm

#### fontFamily
- **型**: 文字列
- **デフォルト**: `"IPA Gothic"`
- **説明**: 使用するフォントファミリー名
- **推奨フォント**:
  - 日本語: "IPA Gothic", "Noto Sans CJK", "MS Gothic"
  - 英語: "Arial", "Times New Roman", "Courier New"

**フォント確認方法**:
```powershell
# システムにインストールされているフォントを確認
Get-ChildItem "$env:SystemRoot\Fonts" | Where-Object { $_.Name -like "*gothic*" }
```

### 出力形式設定

```yaml
output:
  formats:
    pdf:
      enabled: true             # PDF出力の有効化
      template: "default"       # 使用するテンプレート

    text:
      enabled: false            # テキスト出力の有効化
      encoding: "UTF-8"         # 文字エンコーディング

    image:
      enabled: false            # 画像出力の有効化
      format: "PNG"             # 画像形式（PNG, JPEG, BMP）
      dpi: 300                  # 解像度（DPI）

    json:
      enabled: false            # JSON出力の有効化（デバッグ用）
      pretty: true              # 整形済み出力
```

## logging セクション

ログ出力に関する設定を行います。

### 基本設定

```yaml
logging:
  logLevel: "Info"              # ログレベル
  enableConsoleOutput: true     # コンソール出力
  logFile: "./logs/escpos.log"  # ログファイルパス
  enableFileOutput: true        # ファイル出力
  timestampFormat: "yyyy-MM-dd HH:mm:ss"  # タイムスタンプ形式
```

#### logLevel
- **型**: 文字列
- **デフォルト**: `"Info"`
- **指定可能な値**:
  - `"Debug"`: デバッグ情報を含む全てのログ
  - `"Info"`: 一般的な情報ログ
  - `"Warning"`: 警告レベル以上
  - `"Error"`: エラーレベルのみ
- **推奨設定**:
  - 開発時: `"Debug"`
  - 本番環境: `"Info"`または`"Warning"`

### ファイル出力設定

```yaml
logging:
  file:
    maxLogSizeMB: 10            # ログファイル最大サイズ（MB）
    maxLogFiles: 5              # 保持するログファイル数
    rotateOnStart: false        # 起動時のローテーション
    encoding: "UTF-8"           # ログファイルエンコーディング

    # ログローテーション設定
    rotation:
      enabled: true             # ローテーションの有効化
      interval: "daily"         # ローテーション間隔（hourly, daily, weekly）
      keepDays: 30             # ログ保持期間（日）
```

### 出力形式設定

```yaml
logging:
  format:
    template: "[{timestamp}] [{level}] {message}"  # ログ形式テンプレート
    includeThread: false        # スレッドIDの含有
    includeProcess: false       # プロセスIDの含有
    includeSource: false        # ソースファイル情報の含有

    # レベル別色設定（コンソール出力時）
    colors:
      Debug: "Gray"
      Info: "White"
      Warning: "Yellow"
      Error: "Red"
```

### フィルタリング設定

```yaml
logging:
  filters:
    # 特定のソースからのログを抑制
    suppress:
      - "System.Net.Sockets"
      - "Microsoft.Extensions"

    # 特定のメッセージパターンを抑制
    ignorePatterns:
      - "Connection closed by client"
      - "Keep-alive timeout"

    # ログレベルの上書き
    overrides:
      "EscPosDummyPrinter.Network": "Debug"
      "EscPosDummyPrinter.PDF": "Info"
```

## performance セクション

パフォーマンスに関する設定を行います。

```yaml
performance:
  # メモリ管理
  memory:
    maxMemoryMB: 512            # 最大メモリ使用量（MB）
    enableGC: true              # ガベージコレクションの強制実行
    gcInterval: 300000          # GC実行間隔（ミリ秒）

  # スレッド設定
  threading:
    workerThreads: 4            # ワーカースレッド数
    ioThreads: 4                # I/Oスレッド数
    enableThreadPool: true      # スレッドプールの使用

  # キャッシュ設定
  cache:
    enableFontCache: true       # フォントキャッシュ
    fontCacheSize: 100          # キャッシュサイズ
    enableImageCache: true      # 画像キャッシュ
    imageCacheSize: 50          # 画像キャッシュサイズ

  # 処理設定
  processing:
    enableParallel: true        # 並列処理
    maxParallelJobs: 2          # 最大並列ジョブ数
    queueSize: 100              # 処理キューサイズ
```

## security セクション

セキュリティに関する設定を行います。

```yaml
security:
  # アクセス制御
  access:
    enableWhitelist: false      # ホワイトリストの有効化
    allowedIPs:                 # 許可するIPアドレス
      - "127.0.0.1"
      - "192.168.1.0/24"

    enableBlacklist: false      # ブラックリストの有効化
    blockedIPs: []              # ブロックするIPアドレス

  # レート制限
  rateLimit:
    enabled: false              # レート制限の有効化
    requestsPerMinute: 60       # 分あたりの最大リクエスト数
    burstSize: 10               # バーストサイズ

  # 認証設定
  authentication:
    enabled: false              # 認証の有効化
    method: "none"              # 認証方式（none, basic, token）
    realm: "{{ProjectName}}"    # 認証レルム
```

## environment セクション

環境固有の設定を行います。

```yaml
environment:
  # 開発環境設定
  development:
    enableDebugMode: false      # デバッグモードの有効化
    enableHotReload: false      # ホットリロードの有効化
    showStackTrace: false       # スタックトレースの表示

  # 本番環境設定
  production:
    enableMetrics: true         # メトリクス収集
    enableHealthCheck: true     # ヘルスチェック
    enableProfiling: false      # プロファイリング

  # 地域設定
  locale:
    language: "ja-JP"           # 言語設定
    timezone: "Asia/Tokyo"      # タイムゾーン
    culture: "ja-JP"           # カルチャー設定
```

## 設定例

### 開発環境向け設定

```yaml
# 開発環境用設定例
network:
  bindAddress: "127.0.0.1"
  port: 9100
  maxConnections: 5

output:
  outputDirectory: "./output"
  pdf:
    pageWidthMm: 80.0
    fontFamily: "IPA Gothic"
    fontSize: 9.0

logging:
  logLevel: "Debug"
  enableConsoleOutput: true
  enableFileOutput: true

performance:
  memory:
    maxMemoryMB: 256
  threading:
    workerThreads: 2

environment:
  development:
    enableDebugMode: true
    showStackTrace: true
```

### 本番環境向け設定

```yaml
# 本番環境用設定例
network:
  bindAddress: "0.0.0.0"
  port: 9100
  maxConnections: 50
  timeout: 60000

output:
  outputDirectory: "C:\\ProductionOutput"
  maxFiles: 10000
  autoCleanup: true
  cleanupDays: 7
  pdf:
    pageWidthMm: 80.0
    fontFamily: "IPA Gothic"
    fontSize: 9.0
    quality: 90

logging:
  logLevel: "Info"
  enableConsoleOutput: false
  enableFileOutput: true
  file:
    maxLogSizeMB: 50
    maxLogFiles: 10

performance:
  memory:
    maxMemoryMB: 1024
  threading:
    workerThreads: 8
    ioThreads: 8
  processing:
    enableParallel: true
    maxParallelJobs: 4

environment:
  production:
    enableMetrics: true
    enableHealthCheck: true
```

### 高セキュリティ環境向け設定

```yaml
# セキュリティ強化設定例
network:
  bindAddress: "127.0.0.1"
  port: 9100
  maxConnections: 10

security:
  access:
    enableWhitelist: true
    allowedIPs:
      - "127.0.0.1"
      - "192.168.1.100"

  rateLimit:
    enabled: true
    requestsPerMinute: 30
    burstSize: 5

logging:
  logLevel: "Warning"
  filters:
    suppress:
      - "System.Net.Sockets"

output:
  outputDirectory: "C:\\SecureOutput"
  autoCleanup: true
  cleanupDays: 1
```

## 環境変数による上書き

設定ファイルの値は環境変数で上書きできます。

### 上書き規則

環境変数名は`ESCPOS_`プレフィックス + セクション名 + 設定名の形式です。

**例**:
```powershell
# ポート番号の上書き
$env:ESCPOS_NETWORK_PORT = "9200"

# 出力ディレクトリの上書き
$env:ESCPOS_OUTPUT_DIRECTORY = "D:\CustomOutput"

# ログレベルの上書き
$env:ESCPOS_LOGGING_LEVEL = "Debug"
```

### 利用可能な環境変数

```powershell
# ネットワーク設定
$env:ESCPOS_NETWORK_BINDADDRESS = "0.0.0.0"
$env:ESCPOS_NETWORK_PORT = "9100"
$env:ESCPOS_NETWORK_MAXCONNECTIONS = "20"
$env:ESCPOS_NETWORK_TIMEOUT = "60000"

# 出力設定
$env:ESCPOS_OUTPUT_DIRECTORY = "C:\Output"
$env:ESCPOS_OUTPUT_FILENAMEPATTERN = "print-{timestamp}.pdf"
$env:ESCPOS_OUTPUT_PDF_PAGEWIDTHMM = "80.0"
$env:ESCPOS_OUTPUT_PDF_FONTFAMILY = "MS Gothic"
$env:ESCPOS_OUTPUT_PDF_FONTSIZE = "10.0"

# ログ設定
$env:ESCPOS_LOGGING_LEVEL = "Info"
$env:ESCPOS_LOGGING_ENABLECONSOLEOUTPUT = "true"
$env:ESCPOS_LOGGING_LOGFILE = "C:\Logs\escpos.log"
$env:ESCPOS_LOGGING_FILE_MAXLOGSSIZEMB = "20"
$env:ESCPOS_LOGGING_FILE_MAXLOGFILES = "10"

# パフォーマンス設定
$env:ESCPOS_PERFORMANCE_MEMORY_MAXMEMORYMB = "512"
$env:ESCPOS_PERFORMANCE_THREADING_WORKERTHREADS = "4"
```

### バッチファイルでの設定例

```batch
@echo off
REM 環境変数設定
set ESCPOS_NETWORK_PORT=9200
set ESCPOS_OUTPUT_DIRECTORY=C:\PrintOutput
set ESCPOS_LOGGING_LEVEL=Debug

REM アプリケーション起動
.\bin\EscPosDummyPrinter.exe
```

## 設定の検証

### 設定管理スクリプトによる検証

```powershell
# 設定ファイルの構文検証
.\scripts\Manage-Configuration.ps1 -Action Validate

# 設定内容の表示
.\scripts\Manage-Configuration.ps1 -Action Get

# 特定の設定項目の確認
.\scripts\Manage-Configuration.ps1 -Action Get | Select-String "network"
```

### 手動検証

```powershell
# YAML構文の検証
try {
    $config = Get-Content .\bin\config.yml -Raw | ConvertFrom-Yaml
    Write-Host "✓ 設定ファイルの構文は正常です" -ForegroundColor Green
} catch {
    Write-Host "✗ 設定ファイルに構文エラーがあります: $_" -ForegroundColor Red
}

# 必須設定項目の確認
$requiredSettings = @(
    "network.port",
    "output.outputDirectory",
    "logging.logLevel"
)

foreach ($setting in $requiredSettings) {
    $sections = $setting -split '\.'
    $value = $config
    foreach ($section in $sections) {
        $value = $value.$section
    }

    if ($value) {
        Write-Host "✓ $setting = $value" -ForegroundColor Green
    } else {
        Write-Host "✗ $setting が設定されていません" -ForegroundColor Red
    }
}
```

### アプリケーション起動時の検証

```powershell
# 設定検証モードでアプリケーションを起動
.\bin\EscPosDummyPrinter.exe --validate-config --config .\bin\config.yml
```

---

**{{ProjectName}} Version {{Version}}**
**{{Author}}**
**最終更新: {{CurrentDateTime}}**

設定に関するご質問やサポートが必要な場合は、[トラブルシューティングガイド](TROUBLESHOOTING.md)を参照するか、公式サポートチャンネルまでお問い合わせください。