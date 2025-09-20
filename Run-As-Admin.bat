@echo off
echo ESC/POS仮想プリンター作成スクリプトを管理者権限で実行します...
echo.

:: 管理者権限で PowerShell Core を起動
powershell -Command "Start-Process pwsh -ArgumentList '-ExecutionPolicy Bypass -File ""Simple-VirtualPrinter.ps1"" -PrinterName ""TM-m30""' -Verb RunAs"

pause