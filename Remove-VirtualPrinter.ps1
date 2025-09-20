# ESC/POS仮想プリンター削除スクリプト

param(
    [string]$PrinterName = "ESC_POS_Virtual_Printer",
    [switch]$Force
)

# 管理者権限チェック
function Test-Administrator {
    $currentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentUser)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

Write-Host "=== ESC/POS仮想プリンター削除スクリプト ===" -ForegroundColor Red
Write-Host "削除対象: $PrinterName"

# 管理者権限チェック
if (-not (Test-Administrator)) {
    Write-Error "このスクリプトは管理者権限で実行する必要があります。"
    exit 1
}

try {
    # プリンター存在確認
    $printer = Get-Printer -Name $PrinterName -ErrorAction SilentlyContinue
    if (-not $printer) {
        Write-Warning "プリンター '$PrinterName' が見つかりません。"
        exit 0
    }

    # 確認プロンプト
    if (-not $Force) {
        $confirmation = Read-Host "プリンター '$PrinterName' を削除しますか? (y/N)"
        if ($confirmation -ne 'y' -and $confirmation -ne 'Y') {
            Write-Host "削除をキャンセルしました。"
            exit 0
        }
    }

    # プリンターポート名を取得
    $portName = $printer.PortName

    # プリンター削除
    Write-Host "プリンターを削除しています..." -ForegroundColor Yellow
    Remove-Printer -Name $PrinterName -Confirm:$false

    # ポート削除
    if ($portName -and $portName.StartsWith("ESC_POS_TCP_")) {
        Write-Host "関連ポートを削除しています: $portName" -ForegroundColor Yellow
        Remove-PrinterPort -Name $portName -Confirm:$false
    }

    Write-Host "プリンター '$PrinterName' が正常に削除されました。" -ForegroundColor Green

} catch {
    Write-Error "プリンター削除中にエラーが発生しました: $($_.Exception.Message)"
    exit 1
}