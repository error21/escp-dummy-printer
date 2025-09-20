# Script Generator Module - Simplified Version
# Handles generation of end-user scripts for distribution packages

[CmdletBinding()]
param()

# Import common utilities
Import-Module "$PSScriptRoot\Common.psm1" -Force

#region Main Functions

function Invoke-ScriptGeneration {
    <#
    .SYNOPSIS
    Main entry point for script generation
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$Config
    )

    Write-BuildLog "Starting script generation for distribution package" -Level "Info"

    try {
        $scriptsPath = Join-Path $OutputPath "scripts"
        Test-DirectoryPath -Path $scriptsPath -CreateIfMissing -Description "Scripts directory"

        $result = @{
            ScriptsGenerated = 0
            GeneratedFiles = @()
            Errors = @()
        }

        # Generate core management scripts
        $result.GeneratedFiles += New-InstallationScript -OutputPath $scriptsPath -Config $Config
        $result.GeneratedFiles += New-RemovalScript -OutputPath $scriptsPath -Config $Config
        $result.GeneratedFiles += New-TestScript -OutputPath $scriptsPath -Config $Config
        $result.ScriptsGenerated += 3

        Write-BuildLog "Script generation completed successfully. Generated $($result.ScriptsGenerated) scripts" -Level "Success"
        return $result
    }
    catch {
        Write-BuildLog "Script generation failed: $_" -Level "Error"
        throw
    }
}

function New-InstallationScript {
    <#
    .SYNOPSIS
    Generates the installation script
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$Config
    )

    $packageName = $Config.package.name
    $scriptPath = Join-Path $OutputPath "Install-VirtualPrinter.ps1"

    $scriptContent = @"
# $packageName - Installation Script
# Generated automatically - do not edit manually

[CmdletBinding()]
param(
    [ValidateSet("Interactive", "Silent")]
    [string]`$Mode = "Interactive",
    [switch]`$Force
)

`$ErrorActionPreference = "Stop"

function Write-InstallLog {
    param([string]`$Message, [string]`$Level = "Info")
    `$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    `$logEntry = "[`$timestamp] [`$Level] `$Message"

    switch (`$Level) {
        "Error" { Write-Host `$logEntry -ForegroundColor Red }
        "Warning" { Write-Host `$logEntry -ForegroundColor Yellow }
        "Success" { Write-Host `$logEntry -ForegroundColor Green }
        default { Write-Host `$logEntry -ForegroundColor Cyan }
    }
}

function Test-Prerequisites {
    `$issues = @()

    # Check Windows version
    `$osVersion = [Environment]::OSVersion.Version
    if (`$osVersion.Major -lt 10 -and -not (`$osVersion.Major -eq 6 -and `$osVersion.Minor -ge 1)) {
        `$issues += "Windows 7 or later is required"
    }

    # Check PowerShell version
    if (`$PSVersionTable.PSVersion.Major -lt 5) {
        `$issues += "PowerShell 5.0 or later is required"
    }

    # Check administrative privileges
    `$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not `$currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        `$issues += "Administrative privileges are required"
    }

    return `$issues
}

function Install-VirtualPrinter {
    try {
        # Check prerequisites
        `$prerequisiteIssues = Test-Prerequisites
        if (`$prerequisiteIssues.Count -gt 0) {
            Write-InstallLog "Prerequisites not met:" -Level "Error"
            foreach (`$issue in `$prerequisiteIssues) {
                Write-InstallLog "  - `$issue" -Level "Error"
            }
            return `$false
        }

        # Install virtual printer
        `$printerName = "$packageName"
        `$driverName = "Generic / Text Only"
        `$portName = "FILE:"

        # Remove existing printer if it exists and Force is specified
        `$existingPrinter = Get-Printer -Name `$printerName -ErrorAction SilentlyContinue
        if (`$existingPrinter) {
            if (`$Force) {
                Write-InstallLog "Removing existing printer..." -Level "Info"
                Remove-Printer -Name `$printerName -Confirm:`$false
            } else {
                Write-InstallLog "Printer already exists. Use -Force to reinstall." -Level "Warning"
                return `$false
            }
        }

        # Add new printer
        Write-InstallLog "Installing virtual printer: `$printerName" -Level "Info"
        Add-Printer -Name `$printerName -DriverName `$driverName -PortName `$portName

        # Verify installation
        `$installedPrinter = Get-Printer -Name `$printerName -ErrorAction SilentlyContinue
        if (`$installedPrinter) {
            Write-InstallLog "Virtual printer installed successfully" -Level "Success"
            return `$true
        } else {
            Write-InstallLog "Failed to verify printer installation" -Level "Error"
            return `$false
        }
    }
    catch {
        Write-InstallLog "Installation failed: `$_" -Level "Error"
        return `$false
    }
}

# Main execution
Write-InstallLog "Starting $packageName installation (Mode: `$Mode)" -Level "Info"

`$success = Install-VirtualPrinter
if (`$success) {
    Write-InstallLog "Installation completed successfully!" -Level "Success"
    Write-Host "You can now use the virtual printer for ESC/POS development." -ForegroundColor Green
} else {
    Write-InstallLog "Installation failed. Please check the errors above." -Level "Error"
    exit 1
}
"@

    Set-Content -Path $scriptPath -Value $scriptContent -Encoding UTF8
    Write-BuildLog "Generated installation script: Install-VirtualPrinter.ps1" -Level "Success"

    return "scripts/Install-VirtualPrinter.ps1"
}

function New-RemovalScript {
    <#
    .SYNOPSIS
    Generates the removal script
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$Config
    )

    $packageName = $Config.package.name
    $scriptPath = Join-Path $OutputPath "Remove-VirtualPrinter.ps1"

    $scriptContent = @"
# $packageName - Removal Script
# Generated automatically - do not edit manually

[CmdletBinding()]
param(
    [ValidateSet("Interactive", "Silent")]
    [string]`$Mode = "Interactive"
)

`$ErrorActionPreference = "Stop"

function Write-RemovalLog {
    param([string]`$Message, [string]`$Level = "Info")
    `$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    `$logEntry = "[`$timestamp] [`$Level] `$Message"

    switch (`$Level) {
        "Error" { Write-Host `$logEntry -ForegroundColor Red }
        "Warning" { Write-Host `$logEntry -ForegroundColor Yellow }
        "Success" { Write-Host `$logEntry -ForegroundColor Green }
        default { Write-Host `$logEntry -ForegroundColor Cyan }
    }
}

function Remove-VirtualPrinter {
    try {
        `$printerName = "$packageName"

        # Check if printer exists
        `$printer = Get-Printer -Name `$printerName -ErrorAction SilentlyContinue
        if (-not `$printer) {
            Write-RemovalLog "Virtual printer not found. Nothing to remove." -Level "Info"
            return `$true
        }

        # Remove printer
        Write-RemovalLog "Removing virtual printer: `$printerName" -Level "Info"
        Remove-Printer -Name `$printerName -Confirm:`$false

        # Verify removal
        `$remainingPrinter = Get-Printer -Name `$printerName -ErrorAction SilentlyContinue
        if (-not `$remainingPrinter) {
            Write-RemovalLog "Virtual printer removed successfully" -Level "Success"
            return `$true
        } else {
            Write-RemovalLog "Failed to remove virtual printer" -Level "Error"
            return `$false
        }
    }
    catch {
        Write-RemovalLog "Removal failed: `$_" -Level "Error"
        return `$false
    }
}

# Main execution
Write-RemovalLog "Starting $packageName removal (Mode: `$Mode)" -Level "Info"

`$success = Remove-VirtualPrinter
if (`$success) {
    Write-RemovalLog "Removal completed successfully!" -Level "Success"
} else {
    Write-RemovalLog "Removal failed. Please check the errors above." -Level "Error"
    exit 1
}
"@

    Set-Content -Path $scriptPath -Value $scriptContent -Encoding UTF8
    Write-BuildLog "Generated removal script: Remove-VirtualPrinter.ps1" -Level "Success"

    return "scripts/Remove-VirtualPrinter.ps1"
}

function New-TestScript {
    <#
    .SYNOPSIS
    Generates the test script
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$Config
    )

    $packageName = $Config.package.name
    $scriptPath = Join-Path $OutputPath "Test-VirtualPrinter.ps1"

    $scriptContent = @"
# $packageName - Test Script
# Generated automatically - do not edit manually

[CmdletBinding()]
param(
    [ValidateSet("Simple", "Japanese", "Full")]
    [string]`$TestType = "Simple"
)

function Send-TestPrint {
    param([string]`$TestData, [string]`$Description)

    Write-Host "Sending test print: `$Description" -ForegroundColor Cyan

    try {
        `$tcpClient = New-Object System.Net.Sockets.TcpClient
        `$tcpClient.Connect("127.0.0.1", 9100)
        `$stream = `$tcpClient.GetStream()
        `$bytes = [System.Text.Encoding]::UTF8.GetBytes(`$TestData)
        `$stream.Write(`$bytes, 0, `$bytes.Length)
        `$stream.Close()
        `$tcpClient.Close()

        Write-Host "✓ Test print sent successfully" -ForegroundColor Green
    }
    catch {
        Write-Host "✗ Failed to send test print: `$_" -ForegroundColor Red
    }
}

switch (`$TestType) {
    "Simple" {
        `$testData = "Test Print - $packageName``n========================``n``nThis is a simple test print.``nTime: `$(Get-Date)``n``n"
        Send-TestPrint -TestData `$testData -Description "Simple text test"
    }

    "Japanese" {
        `$testData = "日本語テスト印刷 - $packageName``n================================``n``nこれは日本語フォントのテストです。``n時刻: `$(Get-Date)``n``nESC/POS仮想プリンターが正常に動作しています。``n``n"
        Send-TestPrint -TestData `$testData -Description "Japanese text test"
    }

    "Full" {
        Write-Host "Running full test suite..." -ForegroundColor Yellow

        # Simple test
        & `$MyInvocation.MyCommand.Path -TestType Simple
        Start-Sleep -Seconds 2

        # Japanese test
        & `$MyInvocation.MyCommand.Path -TestType Japanese

        Write-Host "Full test suite completed" -ForegroundColor Green
    }
}
"@

    Set-Content -Path $scriptPath -Value $scriptContent -Encoding UTF8
    Write-BuildLog "Generated test script: Test-VirtualPrinter.ps1" -Level "Success"

    return "scripts/Test-VirtualPrinter.ps1"
}

#endregion

# Export public functions
Export-ModuleMember -Function @(
    'Invoke-ScriptGeneration'
)