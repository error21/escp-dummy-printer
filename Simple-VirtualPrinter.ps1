# 簡単なESC/POS仮想プリンター作成スクリプト

param(
    [string]$PrinterName = "TM-m30",
    [string]$ServerIP = "127.0.0.1",
    [int]$ServerPort = 9100
)

Write-Host "=== ESC/POS仮想プリンター作成 ===" -ForegroundColor Green

# 管理者権限チェック
$currentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($currentUser)
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Error "管理者権限で実行してください"
    exit 1
}

Write-Host "プリンター名: $PrinterName" -ForegroundColor Cyan
Write-Host "接続先: ${ServerIP}:${ServerPort}" -ForegroundColor Cyan

# 既存プリンター削除
$existingPrinter = Get-Printer -Name $PrinterName -ErrorAction SilentlyContinue
if ($existingPrinter) {
    Write-Host "既存プリンターを削除中..." -ForegroundColor Yellow
    Remove-Printer -Name $PrinterName -Confirm:$false
}

# ポート名
$portName = "TCP_${ServerIP}_${ServerPort}"

# 既存ポート削除
$existingPort = Get-PrinterPort -Name $portName -ErrorAction SilentlyContinue
if ($existingPort) {
    Write-Host "既存ポートを削除中..." -ForegroundColor Yellow
    Remove-PrinterPort -Name $portName -Confirm:$false
}

# TCPポート作成
Write-Host "TCPポートを作成中..." -ForegroundColor Cyan
Add-PrinterPort -Name $portName -PrinterHostAddress $ServerIP -PortNumber $ServerPort

# ドライバー確認
$driver = Get-PrinterDriver | Where-Object { $_.Name -like "*Generic*Text*" } | Select-Object -First 1
if (-not $driver) {
    $driver = Get-PrinterDriver | Where-Object { $_.Name -like "*Text*" } | Select-Object -First 1
}

if (-not $driver) {
    Write-Host "Generic / Text Onlyドライバーを追加中..." -ForegroundColor Cyan
    Add-PrinterDriver -Name "Generic / Text Only"
    $driverName = "Generic / Text Only"
} else {
    $driverName = $driver.Name
}

# プリンター作成
Write-Host "プリンターを作成中..." -ForegroundColor Cyan
Add-Printer -Name $PrinterName -DriverName $driverName -PortName $portName

# 設定調整
Set-Printer -Name $PrinterName -Shared $false

Write-Host "プリンター '$PrinterName' が作成されました！" -ForegroundColor Green

# 結果表示
$printer = Get-Printer -Name $PrinterName
Write-Host "`n=== プリンター情報 ===" -ForegroundColor Green
Write-Host "名前: $($printer.Name)"
Write-Host "ドライバー: $($printer.DriverName)"
Write-Host "ポート: $($printer.PortName)"
Write-Host "状態: $($printer.PrinterStatus)"