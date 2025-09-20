# ESC/POS仮想プリンター セットアップ・使用ガイド

このディレクトリには、ESC/POSダミープリンターシステムと連携する仮想プリンターを作成・管理するためのPowerShellスクリプトが含まれています。

## 📁 ファイル構成

- `Create-VirtualPrinter.ps1` - 仮想プリンター作成スクリプト
- `Remove-VirtualPrinter.ps1` - 仮想プリンター削除スクリプト
- `Test-VirtualPrinter.ps1` - テスト印刷スクリプト
- `VirtualPrinter-README.md` - このファイル

## 🚀 セットアップ手順

### 1. ESC/POSダミープリンターサーバーの起動

```powershell
# サーバーを起動
.\EscPosDummyPrinter.exe
```

デフォルトで `127.0.0.1:9100` でTCPサーバーが起動します。

### 2. 仮想プリンターの作成

**管理者権限**でPowerShellを起動し、以下を実行：

```powershell
# 基本的な作成
.\Create-VirtualPrinter.ps1

# カスタム設定での作成
.\Create-VirtualPrinter.ps1 -PrinterName "MyESCPrinter" -ServerIP "192.168.1.100" -ServerPort 9100 -SetAsDefault

# 既存プリンターがある場合は削除してから作成
.\Create-VirtualPrinter.ps1 -RemoveExisting
```

#### パラメータ

| パラメータ | デフォルト値 | 説明 |
|-----------|-------------|------|
| `-PrinterName` | "ESC_POS_Virtual_Printer" | 作成するプリンター名 |
| `-ServerIP` | "127.0.0.1" | ESC/POSサーバーのIPアドレス |
| `-ServerPort` | 9100 | ESC/POSサーバーのポート番号 |
| `-DriverName` | "Generic / Text Only" | 使用するプリンタードライバー |
| `-RemoveExisting` | なし | 既存の同名プリンターを削除 |
| `-SetAsDefault` | なし | デフォルトプリンターに設定 |

## 🔧 使用方法

### テスト印刷の実行

```powershell
# 基本テスト
.\Test-VirtualPrinter.ps1

# 日本語テスト
.\Test-VirtualPrinter.ps1 -TestType japanese

# レシート形式テスト
.\Test-VirtualPrinter.ps1 -TestType receipt

# ESC/POSコマンドテスト
.\Test-VirtualPrinter.ps1 -TestType escpos
```

### アプリケーションからの印刷

1. **メモ帳から印刷**
   ```
   メモ帳でテキストファイルを開く
   → ファイル → 印刷
   → "ESC_POS_Virtual_Printer" を選択
   → 印刷
   ```

2. **PowerShellから直接印刷**
   ```powershell
   "テスト印刷データ" | Out-Printer -Name "ESC_POS_Virtual_Printer"
   ```

3. **その他のアプリケーション**
   - Word, Excel, 各種POSアプリケーションなど
   - 印刷ダイアログで "ESC_POS_Virtual_Printer" を選択

## 📊 結果の確認

### 1. サーバーログの確認
ESC/POSダミープリンターのコンソール出力で印刷データの受信を確認

### 2. 生成されたPDFファイル
- 保存場所: `C:\out\`
- ファイル名形式: `receipt-YYYYMMDD-HHMMSS-jobid.pdf`

### 3. ログファイル
- 保存場所: `C:\logs\`
- 詳細な処理ログが記録されます

## 🗑️ プリンターの削除

```powershell
# 対話的削除
.\Remove-VirtualPrinter.ps1

# 強制削除
.\Remove-VirtualPrinter.ps1 -Force

# 指定プリンター削除
.\Remove-VirtualPrinter.ps1 -PrinterName "MyESCPrinter" -Force
```

## 🔍 トラブルシューティング

### よくある問題

1. **"管理者権限が必要"エラー**
   - PowerShellを「管理者として実行」で起動してください

2. **プリンタードライバーが見つからない**
   - Windows Updateでプリンタードライバーを更新
   - "Generic / Text Only" ドライバーが自動で追加されます

3. **印刷データがサーバーに届かない**
   - ESC/POSダミープリンターサーバーが起動していることを確認
   - ファイアウォール設定を確認
   - IPアドレス・ポート番号の設定を確認

4. **プリンター状態が "オフライン"**
   - サーバーが起動していることを確認
   - ネットワーク接続を確認

### ログ確認

```powershell
# プリンター一覧表示
Get-Printer | Where-Object { $_.Name -like "*ESC*" }

# プリンタージョブ確認
Get-PrintJob -PrinterName "ESC_POS_Virtual_Printer"

# プリンターポート確認
Get-PrinterPort | Where-Object { $_.Name -like "*ESC*" }
```

## 📝 カスタマイズ

### 異なるESC/POSサーバーに接続

```powershell
# 別のサーバーに接続する仮想プリンター作成
.\Create-VirtualPrinter.ps1 -PrinterName "Remote_ESC_Printer" -ServerIP "192.168.1.50" -ServerPort 9100
```

### 複数の仮想プリンター作成

```powershell
# レシート用
.\Create-VirtualPrinter.ps1 -PrinterName "Receipt_Printer" -ServerPort 9100

# ラベル用
.\Create-VirtualPrinter.ps1 -PrinterName "Label_Printer" -ServerPort 9101
```

## 🎯 活用例

1. **POSアプリケーション開発**
   - 実機を使わずにレシート印刷のテスト
   - 印刷データの解析・デバッグ

2. **レガシーシステムの移行**
   - 既存のプリンター出力をPDFで保存
   - データ形式の確認・変換

3. **自動テスト**
   - CI/CDパイプラインでの印刷テスト
   - 回帰テストの自動化

---

💡 **ヒント**: 初回セットアップ時は、まずテスト印刷を実行して正常に動作することを確認してから、実際のアプリケーションで使用することをお勧めします。