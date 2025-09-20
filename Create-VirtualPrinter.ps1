# ESC/POS仮想プリンター作成スクリプト（修正版）
# このスクリプトはESC/POSダミープリンターサーバーに接続する仮想プリンターを作成します

param(
    [string]$PrinterName = "ESC_POS_Virtual_Printer",
    [string]$ServerIP = "127.0.0.1",
    [int]$ServerPort = 9100,
    [string]$DriverName = "Generic / Text Only",
    [switch]$RemoveExisting,
    [switch]$SetAsDefault
)

# 管理者権限チェック
function Test-Administrator {
    $currentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentUser)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# プリンター存在チェック
function Test-PrinterExists {
    param([string]$Name)
    try {
        $printer = Get-Printer -Name $Name -ErrorAction SilentlyContinue
        return $null -ne $printer
    } catch {
        return $false
    }
}

# プリンターポート存在チェック
function Test-PrinterPortExists {
    param([string]$Name)
    try {
        $port = Get-PrinterPort -Name $Name -ErrorAction SilentlyContinue
        return $null -ne $port
    } catch {
        return $false
    }
}

Write-Host "=== ESC/POS仮想プリンター作成スクリプト ===" -ForegroundColor Green
Write-Host "プリンター名: $PrinterName"
Write-Host "接続先: ${ServerIP}:${ServerPort}"
Write-Host "ドライバー: $DriverName"
Write-Host ""

# 管理者権限チェック
if (-not (Test-Administrator)) {
    Write-Error "このスクリプトは管理者権限で実行する必要があります。"
    Write-Host "PowerShellを「管理者として実行」で起動してください。" -ForegroundColor Yellow
    exit 1
}

try {
    # 既存プリンターの削除（オプション）
    if ($RemoveExisting -and (Test-PrinterExists -Name $PrinterName)) {
        Write-Host "既存のプリンター '$PrinterName' を削除しています..." -ForegroundColor Yellow
        Remove-Printer -Name $PrinterName -Confirm:$false
        Write-Host "既存プリンターを削除しました。" -ForegroundColor Green
    }

    # プリンターが既に存在する場合のチェック
    if (Test-PrinterExists -Name $PrinterName) {
        Write-Warning "プリンター '$PrinterName' は既に存在します。"
        Write-Host "既存のプリンターを削除するには -RemoveExisting パラメータを使用してください。"
        exit 0
    }

    # プリンタードライバーの確認
    Write-Host "プリンタードライバーを確認しています..." -ForegroundColor Cyan
    $availableDrivers = Get-PrinterDriver | Where-Object { $_.Name -like "*$DriverName*" }

    if ($availableDrivers.Count -eq 0) {
        Write-Host "指定されたドライバー '$DriverName' が見つかりません。" -ForegroundColor Yellow
        Write-Host "利用可能なドライバーを確認しています..."

        # 代替ドライバーを検索
        $textDrivers = Get-PrinterDriver | Where-Object {
            $_.Name -like "*Text*" -or
            $_.Name -like "*Generic*" -or
            $_.Name -like "*ESC*"
        }

        if ($textDrivers.Count -gt 0) {
            $DriverName = $textDrivers[0].Name
            Write-Host "代替ドライバーを使用します: $DriverName" -ForegroundColor Green
        } else {
            Write-Host "テキスト用ドライバーを追加しています..." -ForegroundColor Cyan
            Add-PrinterDriver -Name "Generic / Text Only"
            $DriverName = "Generic / Text Only"
        }
    } else {
        $DriverName = $availableDrivers[0].Name
        Write-Host "ドライバーが確認できました: $DriverName" -ForegroundColor Green
    }

    # TCPポートの作成
    $portName = "ESC_POS_TCP_${ServerIP}_${ServerPort}"
    Write-Host "TCPプリンターポートを作成しています: $portName" -ForegroundColor Cyan

    if (Test-PrinterPortExists -Name $portName) {
        Write-Host "ポート '$portName' は既に存在します。" -ForegroundColor Yellow
        Remove-PrinterPort -Name $portName -Confirm:$false
        Write-Host "既存ポートを削除しました。" -ForegroundColor Green
    }

    # Standard TCP/IP ポートの作成
    Add-PrinterPort -Name $portName -PrinterHostAddress $ServerIP -PortNumber $ServerPort -Protocol Raw
    Write-Host "TCPポートを作成しました。" -ForegroundColor Green

    # プリンターの追加
    Write-Host "プリンターを追加しています..." -ForegroundColor Cyan
    Add-Printer -Name $PrinterName -DriverName $DriverName -PortName $portName

    # プリンター設定の調整
    Write-Host "プリンター設定を調整しています..." -ForegroundColor Cyan

    # プリンター共有を無効化
    Set-Printer -Name $PrinterName -Shared $false

    # プリンターをオンライン状態に設定
    Set-Printer -Name $PrinterName -Published $false

    Write-Host "プリンター '$PrinterName' が正常に作成されました！" -ForegroundColor Green

    # デフォルトプリンターに設定（オプション）
    if ($SetAsDefault) {
        Write-Host "デフォルトプリンターに設定しています..." -ForegroundColor Cyan

        # WMI を使用してデフォルトプリンターを設定
        $printer = Get-WmiObject -Class Win32_Printer | Where-Object { $_.Name -eq $PrinterName }
        if ($printer) {
            $printer.SetDefaultPrinter() | Out-Null
            Write-Host "デフォルトプリンターに設定されました。" -ForegroundColor Green
        }
    }

    # 作成されたプリンターの情報表示
    Write-Host "`n=== 作成されたプリンター情報 ===" -ForegroundColor Green
    $createdPrinter = Get-Printer -Name $PrinterName
    Write-Host "名前: $($createdPrinter.Name)"
    Write-Host "ドライバー: $($createdPrinter.DriverName)"
    Write-Host "ポート: $($createdPrinter.PortName)"
    Write-Host "状態: $($createdPrinter.PrinterStatus)"
    Write-Host "共有: $($createdPrinter.Shared)"

    # テスト印刷の案内
    Write-Host "`n=== 使用方法 ===" -ForegroundColor Cyan
    Write-Host "1. ESC/POSダミープリンターサーバーを起動してください："
    Write-Host "   EscPosDummyPrinter.exe" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "2. テスト印刷を実行できます："
    Write-Host "   notepad.exe でテキストファイルを開き、このプリンターで印刷してください。" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "3. PowerShellからのテスト印刷："
    Write-Host "   Out-Printer -Name '$PrinterName' -InputObject 'テスト印刷データ'" -ForegroundColor Yellow

} catch {
    Write-Error "プリンター作成中にエラーが発生しました: $($_.Exception.Message)"
    Write-Host "詳細: $($_.Exception)" -ForegroundColor Red
    exit 1
}

Write-Host "`nプリンター作成が完了しました！" -ForegroundColor Green