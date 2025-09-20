# Package Validator Module
# Handles validation, testing, and quality assurance of distribution packages

[CmdletBinding()]
param()

# Import common utilities
Import-Module "$PSScriptRoot\Common.psm1" -Force

#region Package Validation Functions

function Invoke-PackageValidation {
    <#
    .SYNOPSIS
    Performs comprehensive validation of the distribution package

    .PARAMETER PackagePath
    Path to the distribution package directory

    .PARAMETER Config
    Configuration hashtable containing validation rules

    .PARAMETER GenerateReport
    Whether to generate a validation report
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath,

        [hashtable]$Config = @{},

        [switch]$GenerateReport
    )

    Write-BuildLog "Starting package validation" -Level "Info"

    $validationResults = @()

    try {
        # Required files validation
        $validationResults += Test-RequiredFiles -PackagePath $PackagePath -Config $Config

        # Package size validation
        $validationResults += Test-PackageSize -PackagePath $PackagePath -Config $Config

        # PowerShell scripts validation
        $validationResults += Test-PowerShellScripts -PackagePath $PackagePath

        # Documentation quality validation
        $validationResults += Test-DocumentationQuality -PackagePath $PackagePath

        # File permissions validation
        $validationResults += Test-FilePermissions -PackagePath $PackagePath

        # Configuration files validation
        $validationResults += Test-ConfigurationFiles -PackagePath $PackagePath

        # Generate validation report
        if ($GenerateReport) {
            New-ValidationReport -Results $validationResults -OutputPath $PackagePath
        }

        # Check for failures
        $failedTests = $validationResults | Where-Object { -not $_.Passed }
        $totalTests = $validationResults.Count
        $passedTests = $totalTests - $failedTests.Count

        Write-BuildLog "Validation completed: $passedTests/$totalTests tests passed" -Level "Info"

        if ($failedTests.Count -gt 0) {
            Write-BuildLog "Validation failed: $($failedTests.Count) tests failed" -Level "Error"
            foreach ($failure in $failedTests) {
                Write-BuildLog "  FAIL: $($failure.Name) - $($failure.Message)" -Level "Error"
            }
            throw "Package validation failed: $($failedTests.Count) tests failed"
        }

        Write-BuildLog "Package validation completed successfully" -Level "Success"
        return @{
            TestsRun = $totalTests
            TestsPassed = $passedTests
            TestsFailed = $failedTests.Count
            Results = $validationResults
        }
    }
    catch {
        Write-BuildLog "Package validation error: $_" -Level "Error"
        throw
    }
}

#endregion

#region Individual Validation Tests

function Test-RequiredFiles {
    <#
    .SYNOPSIS
    Tests that all required files are present in the package
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath,

        [hashtable]$Config = @{}
    )

    $testResults = @()

    # Default required files
    $defaultRequiredFiles = @(
        "bin/EscPosDummyPrinter.exe",
        "bin/config.yml",
        "scripts/Create-VirtualPrinter.ps1",
        "scripts/Remove-VirtualPrinter.ps1",
        "scripts/Test-VirtualPrinter.ps1",
        "docs/README.md",
        "fonts/FONT-INFO.md"
    )

    # Get required files from config or use defaults
    $requiredFiles = if ($Config.validation -and $Config.validation.required_files) {
        $Config.validation.required_files
    } else {
        $defaultRequiredFiles
    }

    foreach ($file in $requiredFiles) {
        $filePath = Join-Path $PackagePath $file
        $exists = Test-Path $filePath

        $testResults += @{
            Name = "Required File: $file"
            Passed = $exists
            Message = if ($exists) { "File exists" } else { "File missing: $file" }
            Category = "RequiredFiles"
        }
    }

    return $testResults
}

function Test-PackageSize {
    <#
    .SYNOPSIS
    Tests that the package size is within acceptable limits
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath,

        [hashtable]$Config = @{}
    )

    $testResults = @()

    # Get size limit from config or use default (20MB)
    $maxSizeMB = if ($Config.validation -and $Config.validation.max_size_mb) {
        $Config.validation.max_size_mb
    } else {
        20
    }

    try {
        $size = Get-ChildItem $PackagePath -Recurse -File | Measure-Object -Property Length -Sum
        $sizeMB = [math]::Round($size.Sum / 1MB, 2)

        $passed = $sizeMB -le $maxSizeMB

        $testResults += @{
            Name = "Package Size"
            Passed = $passed
            Message = if ($passed) {
                "Package size OK: ${sizeMB}MB (limit: ${maxSizeMB}MB)"
            } else {
                "Package size exceeds limit: ${sizeMB}MB > ${maxSizeMB}MB"
            }
            Category = "PackageSize"
            Details = @{
                SizeMB = $sizeMB
                LimitMB = $maxSizeMB
            }
        }
    }
    catch {
        $testResults += @{
            Name = "Package Size"
            Passed = $false
            Message = "Failed to calculate package size: $_"
            Category = "PackageSize"
        }
    }

    return $testResults
}

function Test-PowerShellScripts {
    <#
    .SYNOPSIS
    Tests PowerShell scripts for syntax and basic quality
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $testResults = @()
    $scriptsPath = Join-Path $PackagePath "scripts"

    if (Test-Path $scriptsPath) {
        $scriptFiles = Get-ChildItem "$scriptsPath/*.ps1" -File

        foreach ($script in $scriptFiles) {
            # Syntax validation
            try {
                $content = Get-Content $script.FullName -Raw
                $null = [System.Management.Automation.PSParser]::Tokenize($content, [ref]$null)

                $testResults += @{
                    Name = "PowerShell Syntax: $($script.Name)"
                    Passed = $true
                    Message = "Valid PowerShell syntax"
                    Category = "PowerShellSyntax"
                }

                # Check for distribution header
                $hasHeader = $content.Contains("Distribution Version")
                $testResults += @{
                    Name = "Distribution Header: $($script.Name)"
                    Passed = $hasHeader
                    Message = if ($hasHeader) { "Distribution header present" } else { "Distribution header missing" }
                    Category = "PowerShellQuality"
                }

                # Check for proper path usage
                $hasAbsolutePaths = $content -match '[A-Z]:\\|C:'
                $testResults += @{
                    Name = "Path Usage: $($script.Name)"
                    Passed = -not $hasAbsolutePaths
                    Message = if (-not $hasAbsolutePaths) { "Uses relative paths" } else { "Contains absolute paths" }
                    Category = "PowerShellQuality"
                }
            }
            catch {
                $testResults += @{
                    Name = "PowerShell Syntax: $($script.Name)"
                    Passed = $false
                    Message = "Invalid PowerShell syntax: $_"
                    Category = "PowerShellSyntax"
                }
            }
        }
    } else {
        $testResults += @{
            Name = "PowerShell Scripts"
            Passed = $false
            Message = "Scripts directory not found"
            Category = "PowerShellSyntax"
        }
    }

    return $testResults
}

function Test-DocumentationQuality {
    <#
    .SYNOPSIS
    Tests documentation files for quality and completeness
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $testResults = @()
    $docsPath = Join-Path $PackagePath "docs"

    if (Test-Path $docsPath) {
        $docFiles = Get-ChildItem "$docsPath/*.md" -File

        foreach ($doc in $docFiles) {
            $content = Get-Content $doc.FullName -Raw

            # Check for minimum content length
            $hasMinimumContent = $content.Length -gt 100
            $testResults += @{
                Name = "Content Length: $($doc.Name)"
                Passed = $hasMinimumContent
                Message = if ($hasMinimumContent) { "Adequate content length" } else { "Content too short" }
                Category = "DocumentationQuality"
            }

            # Check for proper markdown headers
            $hasHeaders = $content -match '^#+ '
            $testResults += @{
                Name = "Markdown Headers: $($doc.Name)"
                Passed = $hasHeaders
                Message = if ($hasHeaders) { "Contains markdown headers" } else { "Missing markdown headers" }
                Category = "DocumentationQuality"
            }

            # Check for code blocks (if applicable)
            if ($doc.Name -like "*MANUAL*" -or $doc.Name -like "*README*") {
                $hasCodeBlocks = $content -match '```'
                $testResults += @{
                    Name = "Code Examples: $($doc.Name)"
                    Passed = $hasCodeBlocks
                    Message = if ($hasCodeBlocks) { "Contains code examples" } else { "Missing code examples" }
                    Category = "DocumentationQuality"
                }
            }
        }
    } else {
        $testResults += @{
            Name = "Documentation"
            Passed = $false
            Message = "Documentation directory not found"
            Category = "DocumentationQuality"
        }
    }

    return $testResults
}

function Test-FilePermissions {
    <#
    .SYNOPSIS
    Tests that files have appropriate permissions
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $testResults = @()

    try {
        # Test executable files
        $exeFiles = Get-ChildItem "$PackagePath/bin/*.exe" -File -ErrorAction SilentlyContinue

        foreach ($exe in $exeFiles) {
            $canRead = try { [System.IO.File]::Exists($exe.FullName) } catch { $false }

            $testResults += @{
                Name = "File Access: $($exe.Name)"
                Passed = $canRead
                Message = if ($canRead) { "File accessible" } else { "File not accessible" }
                Category = "FilePermissions"
            }
        }

        # Test script files
        $scriptFiles = Get-ChildItem "$PackagePath/scripts/*.ps1" -File -ErrorAction SilentlyContinue

        foreach ($script in $scriptFiles) {
            $canRead = try { (Get-Content $script.FullName -TotalCount 1) -ne $null } catch { $false }

            $testResults += @{
                Name = "Script Access: $($script.Name)"
                Passed = $canRead
                Message = if ($canRead) { "Script readable" } else { "Script not readable" }
                Category = "FilePermissions"
            }
        }
    }
    catch {
        $testResults += @{
            Name = "File Permissions"
            Passed = $false
            Message = "Error testing file permissions: $_"
            Category = "FilePermissions"
        }
    }

    return $testResults
}

function Test-ConfigurationFiles {
    <#
    .SYNOPSIS
    Tests configuration files for validity
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $testResults = @()

    # Test config.yml
    $configPath = Join-Path $PackagePath "bin/config.yml"
    if (Test-Path $configPath) {
        try {
            $configContent = Get-Content $configPath -Raw
            $config = ConvertTo-HashtableFromYaml -YamlContent $configContent

            $testResults += @{
                Name = "Config File Syntax: config.yml"
                Passed = $true
                Message = "Valid YAML syntax"
                Category = "Configuration"
            }

            # Check for required configuration sections
            $requiredSections = @("network", "output", "logging")
            foreach ($section in $requiredSections) {
                $hasSection = $config.ContainsKey($section)
                $testResults += @{
                    Name = "Config Section: $section"
                    Passed = $hasSection
                    Message = if ($hasSection) { "Section present" } else { "Section missing" }
                    Category = "Configuration"
                }
            }
        }
        catch {
            $testResults += @{
                Name = "Config File Syntax: config.yml"
                Passed = $false
                Message = "Invalid YAML syntax: $_"
                Category = "Configuration"
            }
        }
    } else {
        $testResults += @{
            Name = "Config File: config.yml"
            Passed = $false
            Message = "Config file not found"
            Category = "Configuration"
        }
    }

    return $testResults
}

#endregion

#region Reporting Functions

function New-ValidationReport {
    <#
    .SYNOPSIS
    Generates a validation report
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [array]$Results,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath
    )

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $totalTests = $Results.Count
    $passedTests = ($Results | Where-Object { $_.Passed }).Count
    $failedTests = $totalTests - $passedTests

    # Generate HTML report
    $htmlReport = @"
<!DOCTYPE html>
<html>
<head>
    <title>Package Validation Report</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        .header { background-color: #f0f0f0; padding: 10px; border-radius: 5px; }
        .summary { margin: 20px 0; }
        .passed { color: green; }
        .failed { color: red; }
        table { border-collapse: collapse; width: 100%; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        th { background-color: #f2f2f2; }
        .category { font-weight: bold; background-color: #f9f9f9; }
    </style>
</head>
<body>
    <div class="header">
        <h1>Package Validation Report</h1>
        <p>Generated: $timestamp</p>
    </div>

    <div class="summary">
        <h2>Summary</h2>
        <p>Total Tests: $totalTests</p>
        <p class="passed">Passed: $passedTests</p>
        <p class="failed">Failed: $failedTests</p>
        <p>Success Rate: $([math]::Round(($passedTests / $totalTests) * 100, 1))%</p>
    </div>

    <h2>Test Results</h2>
    <table>
        <tr>
            <th>Test Name</th>
            <th>Category</th>
            <th>Result</th>
            <th>Message</th>
        </tr>
"@

    # Group results by category
    $groupedResults = $Results | Group-Object Category

    foreach ($group in $groupedResults) {
        $htmlReport += "<tr class='category'><td colspan='4'>$($group.Name)</td></tr>"

        foreach ($result in $group.Group) {
            $status = if ($result.Passed) { "✓ PASS" } else { "✗ FAIL" }
            $statusClass = if ($result.Passed) { "passed" } else { "failed" }

            $htmlReport += @"
        <tr>
            <td>$($result.Name)</td>
            <td>$($result.Category)</td>
            <td class="$statusClass">$status</td>
            <td>$($result.Message)</td>
        </tr>
"@
        }
    }

    $htmlReport += @"
    </table>
</body>
</html>
"@

    # Save HTML report
    $reportPath = Join-Path $OutputPath "validation-report.html"
    Set-Content -Path $reportPath -Value $htmlReport -Encoding UTF8

    # Generate JSON report for machine consumption
    $jsonReport = @{
        Timestamp = $timestamp
        Summary = @{
            TotalTests = $totalTests
            PassedTests = $passedTests
            FailedTests = $failedTests
            SuccessRate = [math]::Round(($passedTests / $totalTests) * 100, 1)
        }
        Results = $Results
    } | ConvertTo-Json -Depth 10

    $jsonReportPath = Join-Path $OutputPath "validation-report.json"
    Set-Content -Path $jsonReportPath -Value $jsonReport -Encoding UTF8

    Write-BuildLog "Validation report generated: $reportPath" -Level "Success"
    Write-BuildLog "JSON report generated: $jsonReportPath" -Level "Success"
}

#endregion

# Export public functions
Export-ModuleMember -Function @(
    'Invoke-PackageValidation',
    'Test-RequiredFiles',
    'Test-PackageSize',
    'Test-PowerShellScripts',
    'Test-DocumentationQuality',
    'Test-FilePermissions',
    'Test-ConfigurationFiles',
    'New-ValidationReport'
)