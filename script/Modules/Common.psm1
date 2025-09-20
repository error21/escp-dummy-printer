# Common Utilities Module
# Shared functions and utilities for distribution package generation

[CmdletBinding()]
param()

# Global error handling
$ErrorActionPreference = "Stop"

# Module variables
$script:LogPath = Join-Path $PSScriptRoot "..\build.log"
$script:LogLevel = "Info"

#region Logging Functions

function Write-BuildLog {
    <#
    .SYNOPSIS
    Writes a message to both console and log file

    .PARAMETER Message
    The message to log

    .PARAMETER Level
    Log level: Info, Warning, Error, Success

    .PARAMETER NoNewline
    Don't add newline to console output
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [ValidateSet("Info", "Warning", "Error", "Success", "Debug")]
        [string]$Level = "Info",

        [switch]$NoNewline
    )

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logEntry = "[$timestamp] [$Level] $Message"

    # Write to log file
    try {
        $logDir = Split-Path $script:LogPath -Parent
        if (-not (Test-Path $logDir)) {
            New-Item -Path $logDir -ItemType Directory -Force | Out-Null
        }
        Add-Content -Path $script:LogPath -Value $logEntry -Encoding UTF8
    }
    catch {
        # If logging fails, continue without crashing
        Write-Warning "Failed to write to log file: $_"
    }

    # Write to console with color
    $consoleParams = @{
        Object = $logEntry
    }

    if ($NoNewline) {
        $consoleParams.NoNewline = $true
    }

    switch ($Level) {
        "Error" {
            Write-Host @consoleParams -ForegroundColor Red
        }
        "Warning" {
            Write-Host @consoleParams -ForegroundColor Yellow
        }
        "Success" {
            Write-Host @consoleParams -ForegroundColor Green
        }
        "Debug" {
            if ($script:LogLevel -eq "Debug") {
                Write-Host @consoleParams -ForegroundColor Cyan
            }
        }
        default {
            Write-Host @consoleParams
        }
    }
}

function Set-LogLevel {
    <#
    .SYNOPSIS
    Sets the logging level
    #>
    [CmdletBinding()]
    param(
        [ValidateSet("Info", "Debug")]
        [string]$Level = "Info"
    )

    $script:LogLevel = $Level
    Write-BuildLog "Log level set to: $Level" -Level "Info"
}

#endregion

#region Validation Functions

function Test-RequiredModule {
    <#
    .SYNOPSIS
    Tests if a required PowerShell module is available
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$ModuleName,

        [string]$MinimumVersion
    )

    try {
        $module = Get-Module -Name $ModuleName -ListAvailable

        if (-not $module) {
            throw "Required module '$ModuleName' is not installed"
        }

        if ($MinimumVersion) {
            $availableVersion = [Version]($module | Sort-Object Version -Descending | Select-Object -First 1).Version
            $requiredVersion = [Version]$MinimumVersion

            if ($availableVersion -lt $requiredVersion) {
                throw "Module '$ModuleName' version $availableVersion is below required version $MinimumVersion"
            }
        }

        Write-BuildLog "Module '$ModuleName' is available" -Level "Success"
        return $true
    }
    catch {
        Write-BuildLog "Module validation failed: $_" -Level "Error"
        throw
    }
}

function Test-FilePath {
    <#
    .SYNOPSIS
    Tests if a file path exists and is accessible
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [string]$Description = "File"
    )

    if (-not (Test-Path $Path)) {
        throw "$Description not found at path: $Path"
    }

    try {
        # Test read access
        $null = Get-Item $Path -ErrorAction Stop
        Write-BuildLog "$Description found: $Path" -Level "Success"
        return $true
    }
    catch {
        throw "$Description exists but is not accessible: $Path - $_"
    }
}

function Test-DirectoryPath {
    <#
    .SYNOPSIS
    Tests if a directory path exists, creates it if it doesn't
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [string]$Description = "Directory",

        [switch]$CreateIfMissing
    )

    if (-not (Test-Path $Path)) {
        if ($CreateIfMissing) {
            try {
                New-Item -Path $Path -ItemType Directory -Force | Out-Null
                Write-BuildLog "$Description created: $Path" -Level "Success"
                return $true
            }
            catch {
                throw "Failed to create $Description at path: $Path - $_"
            }
        }
        else {
            throw "$Description not found at path: $Path"
        }
    }

    Write-BuildLog "$Description exists: $Path" -Level "Success"
    return $true
}

#endregion

#region Utility Functions

function Get-FileSize {
    <#
    .SYNOPSIS
    Gets file size in a human-readable format
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    if (-not (Test-Path $Path)) {
        return "0 bytes"
    }

    $size = (Get-ChildItem $Path -Recurse -File | Measure-Object -Property Length -Sum).Sum

    if ($size -eq 0) { return "0 bytes" }

    $units = @("bytes", "KB", "MB", "GB", "TB")
    $unitIndex = 0

    while ($size -ge 1024 -and $unitIndex -lt ($units.Length - 1)) {
        $size = $size / 1024
        $unitIndex++
    }

    return "{0:N2} {1}" -f $size, $units[$unitIndex]
}

function Get-RelativePath {
    <#
    .SYNOPSIS
    Gets relative path between two paths
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$From,

        [Parameter(Mandatory = $true)]
        [string]$To
    )

    $from = Resolve-Path $From
    $to = Resolve-Path $To

    return [System.IO.Path]::GetRelativePath($from, $to)
}

function Invoke-WithRetry {
    <#
    .SYNOPSIS
    Executes a script block with retry logic
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [scriptblock]$ScriptBlock,

        [int]$MaxRetries = 3,

        [int]$DelaySeconds = 1,

        [string]$Operation = "Operation"
    )

    $attempt = 1

    while ($attempt -le $MaxRetries) {
        try {
            Write-BuildLog "$Operation (attempt $attempt/$MaxRetries)" -Level "Debug"
            $result = & $ScriptBlock
            Write-BuildLog "$Operation succeeded on attempt $attempt" -Level "Success"
            return $result
        }
        catch {
            if ($attempt -eq $MaxRetries) {
                Write-BuildLog "$Operation failed after $MaxRetries attempts: $_" -Level "Error"
                throw
            }

            Write-BuildLog "$Operation failed on attempt $attempt, retrying in $DelaySeconds seconds: $_" -Level "Warning"
            Start-Sleep -Seconds $DelaySeconds
            $attempt++
        }
    }
}

function ConvertTo-HashtableFromYaml {
    <#
    .SYNOPSIS
    Converts YAML content to PowerShell hashtable
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$YamlContent
    )

    # Simple YAML parser for basic key-value structures
    # Note: This is a simplified implementation for configuration files
    $result = @{}
    $currentSection = $result
    $sectionStack = @()

    $lines = $YamlContent -split "`n" | ForEach-Object { $_.Trim() }

    foreach ($line in $lines) {
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith("#")) {
            continue
        }

        # Detect indentation level
        $originalLine = ($YamlContent -split "`n") | Where-Object { $_.Trim() -eq $line } | Select-Object -First 1
        $indent = ($originalLine -replace "^(\s*).*", '$1').Length

        # Handle section nesting
        if ($line.EndsWith(":")) {
            $sectionName = $line.TrimEnd(":")
            $newSection = @{}
            $currentSection[$sectionName] = $newSection

            # Update stack based on indentation
            while ($sectionStack.Count -gt 0 -and $sectionStack[-1].Indent -ge $indent) {
                $sectionStack = $sectionStack[0..($sectionStack.Count - 2)]
            }

            $sectionStack += @{ Section = $newSection; Indent = $indent }
            $currentSection = $newSection
        }
        elseif ($line.Contains(":")) {
            $parts = $line -split ":", 2
            $key = $parts[0].Trim()
            $value = $parts[1].Trim()

            # Handle quoted values
            if ($value.StartsWith('"') -and $value.EndsWith('"')) {
                $value = $value.Substring(1, $value.Length - 2)
            }

            # Try to convert to appropriate type
            if ($value -match "^\d+$") {
                $value = [int]$value
            }
            elseif ($value -match "^\d+\.\d+$") {
                $value = [double]$value
            }
            elseif ($value -eq "true") {
                $value = $true
            }
            elseif ($value -eq "false") {
                $value = $false
            }

            $currentSection[$key] = $value
        }
    }

    return $result
}

#endregion

#region Error Handling

function Set-GlobalErrorHandler {
    <#
    .SYNOPSIS
    Sets up global error handling for the build process
    #>
    [CmdletBinding()]
    param()

    $global:ErrorActionPreference = "Stop"

    # Set up trap for unhandled errors
    trap {
        Write-BuildLog "Unhandled error occurred: $_" -Level "Error"
        Write-BuildLog "Stack trace: $($_.ScriptStackTrace)" -Level "Error"

        # Cleanup on error
        if (Test-Path "./dist") {
            try {
                Remove-Item "./dist" -Recurse -Force -ErrorAction SilentlyContinue
                Write-BuildLog "Cleaned up incomplete distribution directory" -Level "Warning"
            }
            catch {
                Write-BuildLog "Failed to cleanup distribution directory: $_" -Level "Warning"
            }
        }

        Write-BuildLog "Build process terminated due to error" -Level "Error"
        exit 1
    }
}

#endregion

# Export public functions
Export-ModuleMember -Function @(
    'Write-BuildLog',
    'Set-LogLevel',
    'Test-RequiredModule',
    'Test-FilePath',
    'Test-DirectoryPath',
    'Get-FileSize',
    'Get-RelativePath',
    'Invoke-WithRetry',
    'ConvertTo-HashtableFromYaml',
    'Set-GlobalErrorHandler'
)