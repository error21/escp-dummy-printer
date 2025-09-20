# Quality Assurance Framework Module
# Comprehensive quality testing and validation for distribution packages

[CmdletBinding()]
param()

# Import common utilities
Import-Module "$PSScriptRoot\Common.psm1" -Force

#region Core Quality Assurance Functions

function Invoke-QualityAssurance {
    <#
    .SYNOPSIS
    Orchestrates comprehensive quality assurance testing for distribution packages

    .PARAMETER PackagePath
    Path to the distribution package directory

    .PARAMETER Config
    Configuration hashtable containing QA rules and settings

    .PARAMETER TestSuites
    Array of test suites to execute (Static, Dynamic, Integration, Performance)

    .PARAMETER GenerateReport
    Whether to generate detailed QA reports

    .PARAMETER FailOnWarnings
    Whether to fail the QA process on warnings (not just errors)

    .PARAMETER ExportResults
    Path to export detailed QA results
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath,

        [hashtable]$Config = @{},

        [ValidateSet("Static", "Dynamic", "Integration", "Performance", "Security", "Documentation")]
        [string[]]$TestSuites = @("Static", "Dynamic", "Integration"),

        [switch]$GenerateReport,

        [switch]$FailOnWarnings,

        [string]$ExportResults
    )

    Write-BuildLog "Starting comprehensive quality assurance testing" -Level "Info"
    Write-BuildLog "Test suites: $($TestSuites -join ', ')" -Level "Info"

    $qaResults = @{
        StartTime = Get-Date
        EndTime = $null
        TestSuites = @{}
        OverallResult = "Unknown"
        TotalTests = 0
        PassedTests = 0
        FailedTests = 0
        WarningTests = 0
        SkippedTests = 0
        Errors = @()
        Warnings = @()
        Summary = @{}
        Recommendations = @()
    }

    try {
        # Execute each test suite
        foreach ($suite in $TestSuites) {
            Write-BuildLog "Executing $suite test suite" -Level "Info"

            $suiteResult = switch ($suite) {
                "Static" { Invoke-StaticAnalysis -PackagePath $PackagePath -Config $Config }
                "Dynamic" { Invoke-DynamicTesting -PackagePath $PackagePath -Config $Config }
                "Integration" { Invoke-IntegrationTesting -PackagePath $PackagePath -Config $Config }
                "Performance" { Invoke-PerformanceTesting -PackagePath $PackagePath -Config $Config }
                "Security" { Invoke-SecurityTesting -PackagePath $PackagePath -Config $Config }
                "Documentation" { Invoke-DocumentationTesting -PackagePath $PackagePath -Config $Config }
                default {
                    Write-BuildLog "Unknown test suite: $suite" -Level "Warning"
                    @{ TestsRun = 0; TestsPassed = 0; TestsFailed = 0; TestsWarning = 0; TestsSkipped = 0; Results = @() }
                }
            }

            $qaResults.TestSuites[$suite] = $suiteResult
            $qaResults.TotalTests += $suiteResult.TestsRun
            $qaResults.PassedTests += $suiteResult.TestsPassed
            $qaResults.FailedTests += $suiteResult.TestsFailed
            $qaResults.WarningTests += $suiteResult.TestsWarning
            $qaResults.SkippedTests += $suiteResult.TestsSkipped

            if ($suiteResult.Errors) { $qaResults.Errors += $suiteResult.Errors }
            if ($suiteResult.Warnings) { $qaResults.Warnings += $suiteResult.Warnings }

            Write-BuildLog "$suite test suite completed: $($suiteResult.TestsPassed)/$($suiteResult.TestsRun) passed" -Level "Info"
        }

        # Determine overall result
        $qaResults.OverallResult = if ($qaResults.FailedTests -gt 0) {
            "Failed"
        } elseif ($qaResults.WarningTests -gt 0 -and $FailOnWarnings) {
            "Failed"
        } elseif ($qaResults.WarningTests -gt 0) {
            "Warning"
        } else {
            "Passed"
        }

        # Generate summary and recommendations
        $qaResults.Summary = New-QASummary -Results $qaResults
        $qaResults.Recommendations = New-QARecommendations -Results $qaResults

        $qaResults.EndTime = Get-Date

        # Generate reports if requested
        if ($GenerateReport) {
            $reportResult = New-QualityAssuranceReport -Results $qaResults -OutputPath $PackagePath
            Write-BuildLog "QA report generated: $($reportResult.ReportPath)" -Level "Success"
        }

        # Export results if requested
        if ($ExportResults) {
            Export-QAResults -Results $qaResults -ExportPath $ExportResults
            Write-BuildLog "QA results exported: $ExportResults" -Level "Success"
        }

        Write-BuildLog "Quality assurance testing completed: $($qaResults.OverallResult)" -Level $(if ($qaResults.OverallResult -eq "Passed") { "Success" } else { "Warning" })
        Write-BuildLog "Tests: $($qaResults.PassedTests) passed, $($qaResults.FailedTests) failed, $($qaResults.WarningTests) warnings" -Level "Info"

        return $qaResults
    }
    catch {
        $qaResults.Errors += "QA execution failed: $_"
        $qaResults.OverallResult = "Error"
        $qaResults.EndTime = Get-Date
        Write-BuildLog "Quality assurance testing error: $_" -Level "Error"
        throw
    }
}

#endregion

#region Static Analysis

function Invoke-StaticAnalysis {
    <#
    .SYNOPSIS
    Performs static analysis of package components
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath,

        [hashtable]$Config
    )

    Write-BuildLog "Starting static analysis" -Level "Debug"

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
        Errors = @()
        Warnings = @()
    }

    try {
        # File structure validation
        $structureResult = Test-PackageStructure -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $structureResult

        # PowerShell script analysis
        $scriptResult = Test-PowerShellScriptQuality -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $scriptResult

        # Configuration file validation
        $configResult = Test-ConfigurationQuality -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $configResult

        # Binary file validation
        $binaryResult = Test-BinaryQuality -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $binaryResult

        # Documentation validation
        $docResult = Test-DocumentationCompleteness -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $docResult

        Write-BuildLog "Static analysis completed: $($result.TestsPassed)/$($result.TestsRun) tests passed" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Static analysis failed: $_"
        Write-BuildLog "Static analysis error: $_" -Level "Error"
        throw
    }
}

function Test-PackageStructure {
    <#
    .SYNOPSIS
    Validates the package directory structure
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    # Required directories
    $requiredDirs = @("bin", "scripts", "docs", "fonts")
    foreach ($dir in $requiredDirs) {
        $result.TestsRun++
        $dirPath = Join-Path $PackagePath $dir

        if (Test-Path $dirPath -PathType Container) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Directory Structure: $dir"
                Result = "Pass"
                Message = "Directory exists"
                Details = $dirPath
            }
        } else {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Directory Structure: $dir"
                Result = "Fail"
                Message = "Required directory missing"
                Details = $dirPath
            }
        }
    }

    # Required files
    $requiredFiles = @(
        "bin/EscPosDummyPrinter.exe",
        "bin/config.yml",
        "scripts/Install-VirtualPrinter.ps1",
        "scripts/Uninstall-VirtualPrinter.ps1"
    )

    foreach ($file in $requiredFiles) {
        $result.TestsRun++
        $filePath = Join-Path $PackagePath $file

        if (Test-Path $filePath -PathType Leaf) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Required File: $file"
                Result = "Pass"
                Message = "File exists"
                Details = $filePath
            }
        } else {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Required File: $file"
                Result = "Fail"
                Message = "Required file missing"
                Details = $filePath
            }
        }
    }

    return $result
}

function Test-PowerShellScriptQuality {
    <#
    .SYNOPSIS
    Analyzes PowerShell scripts for quality and best practices
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $scriptsPath = Join-Path $PackagePath "scripts"
    if (-not (Test-Path $scriptsPath)) {
        return $result
    }

    $scriptFiles = Get-ChildItem $scriptsPath -Filter "*.ps1" -File

    foreach ($script in $scriptFiles) {
        # Syntax validation
        $result.TestsRun++
        try {
            $content = Get-Content $script.FullName -Raw
            $null = [System.Management.Automation.PSParser]::Tokenize($content, [ref]$null)
            $result.TestsPassed++
            $result.Results += @{
                Test = "PowerShell Syntax: $($script.Name)"
                Result = "Pass"
                Message = "Valid PowerShell syntax"
                Details = $script.FullName
            }
        }
        catch {
            $result.TestsFailed++
            $result.Results += @{
                Test = "PowerShell Syntax: $($script.Name)"
                Result = "Fail"
                Message = "Invalid PowerShell syntax: $_"
                Details = $script.FullName
            }
        }

        # Check for distribution header
        $result.TestsRun++
        if ($content -match "Distribution Version|Generated on:") {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Distribution Header: $($script.Name)"
                Result = "Pass"
                Message = "Distribution header present"
                Details = $script.FullName
            }
        } else {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Distribution Header: $($script.Name)"
                Result = "Warning"
                Message = "Distribution header missing or incomplete"
                Details = $script.FullName
            }
        }

        # Check for proper error handling
        $result.TestsRun++
        if ($content -match '\$ErrorActionPreference|try\s*\{|catch\s*\{') {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Error Handling: $($script.Name)"
                Result = "Pass"
                Message = "Error handling implemented"
                Details = $script.FullName
            }
        } else {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Error Handling: $($script.Name)"
                Result = "Warning"
                Message = "Limited error handling detected"
                Details = $script.FullName
            }
        }

        # Check for help documentation
        $result.TestsRun++
        if ($content -match '<#[\s\S]*\.SYNOPSIS[\s\S]*#>') {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Help Documentation: $($script.Name)"
                Result = "Pass"
                Message = "Help documentation present"
                Details = $script.FullName
            }
        } else {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Help Documentation: $($script.Name)"
                Result = "Warning"
                Message = "Help documentation missing"
                Details = $script.FullName
            }
        }
    }

    return $result
}

function Test-ConfigurationQuality {
    <#
    .SYNOPSIS
    Validates configuration files for correctness and completeness
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $configPath = Join-Path $PackagePath "bin\config.yml"

    if (-not (Test-Path $configPath)) {
        $result.TestsRun++
        $result.TestsFailed++
        $result.Results += @{
            Test = "Configuration File Existence"
            Result = "Fail"
            Message = "Configuration file not found"
            Details = $configPath
        }
        return $result
    }

    # YAML syntax validation
    $result.TestsRun++
    try {
        $configContent = Get-Content $configPath -Raw
        $config = ConvertTo-HashtableFromYaml -YamlContent $configContent
        $result.TestsPassed++
        $result.Results += @{
            Test = "YAML Syntax Validation"
            Result = "Pass"
            Message = "Valid YAML syntax"
            Details = $configPath
        }
    }
    catch {
        $result.TestsFailed++
        $result.Results += @{
            Test = "YAML Syntax Validation"
            Result = "Fail"
            Message = "Invalid YAML syntax: $_"
            Details = $configPath
        }
        return $result
    }

    # Required sections validation
    $requiredSections = @("network", "output", "logging")
    foreach ($section in $requiredSections) {
        $result.TestsRun++
        if ($config.ContainsKey($section)) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Required Section: $section"
                Result = "Pass"
                Message = "Section present"
                Details = $configPath
            }
        } else {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Required Section: $section"
                Result = "Fail"
                Message = "Required section missing"
                Details = $configPath
            }
        }
    }

    # Network configuration validation
    if ($config.ContainsKey("network")) {
        $networkConfig = $config["network"]

        # Port validation
        $result.TestsRun++
        if ($networkConfig.ContainsKey("port")) {
            $port = $networkConfig["port"]
            if ($port -is [int] -and $port -gt 0 -and $port -le 65535) {
                $result.TestsPassed++
                $result.Results += @{
                    Test = "Network Port Validation"
                    Result = "Pass"
                    Message = "Valid port number: $port"
                    Details = $configPath
                }
            } else {
                $result.TestsFailed++
                $result.Results += @{
                    Test = "Network Port Validation"
                    Result = "Fail"
                    Message = "Invalid port number: $port"
                    Details = $configPath
                }
            }
        } else {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Network Port Validation"
                Result = "Warning"
                Message = "Port not specified (will use default)"
                Details = $configPath
            }
        }
    }

    return $result
}

function Test-BinaryQuality {
    <#
    .SYNOPSIS
    Validates binary files for integrity and dependencies
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $binPath = Join-Path $PackagePath "bin"
    if (-not (Test-Path $binPath)) {
        return $result
    }

    # Main executable validation
    $mainExe = Join-Path $binPath "EscPosDummyPrinter.exe"
    $result.TestsRun++

    if (Test-Path $mainExe) {
        try {
            $fileInfo = Get-Item $mainExe
            if ($fileInfo.Length -gt 0) {
                $result.TestsPassed++
                $result.Results += @{
                    Test = "Main Executable Integrity"
                    Result = "Pass"
                    Message = "Executable exists and has valid size: $($fileInfo.Length) bytes"
                    Details = $mainExe
                }

                # Try to get version information
                $result.TestsRun++
                try {
                    $versionInfo = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($mainExe)
                    if ($versionInfo.FileVersion) {
                        $result.TestsPassed++
                        $result.Results += @{
                            Test = "Executable Version Info"
                            Result = "Pass"
                            Message = "Version information available: $($versionInfo.FileVersion)"
                            Details = $mainExe
                        }
                    } else {
                        $result.TestsWarning++
                        $result.Results += @{
                            Test = "Executable Version Info"
                            Result = "Warning"
                            Message = "No version information available"
                            Details = $mainExe
                        }
                    }
                }
                catch {
                    $result.TestsWarning++
                    $result.Results += @{
                        Test = "Executable Version Info"
                        Result = "Warning"
                        Message = "Cannot read version information: $_"
                        Details = $mainExe
                    }
                }
            } else {
                $result.TestsFailed++
                $result.Results += @{
                    Test = "Main Executable Integrity"
                    Result = "Fail"
                    Message = "Executable file is empty"
                    Details = $mainExe
                }
            }
        }
        catch {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Main Executable Integrity"
                Result = "Fail"
                Message = "Cannot access executable: $_"
                Details = $mainExe
            }
        }
    } else {
        $result.TestsFailed++
        $result.Results += @{
            Test = "Main Executable Integrity"
            Result = "Fail"
            Message = "Main executable not found"
            Details = $mainExe
        }
    }

    # Dependency validation
    $dllFiles = Get-ChildItem $binPath -Filter "*.dll" -File
    foreach ($dll in $dllFiles) {
        $result.TestsRun++
        try {
            $fileInfo = Get-Item $dll.FullName
            if ($fileInfo.Length -gt 0) {
                $result.TestsPassed++
                $result.Results += @{
                    Test = "Dependency: $($dll.Name)"
                    Result = "Pass"
                    Message = "Valid DLL file: $($fileInfo.Length) bytes"
                    Details = $dll.FullName
                }
            } else {
                $result.TestsFailed++
                $result.Results += @{
                    Test = "Dependency: $($dll.Name)"
                    Result = "Fail"
                    Message = "DLL file is empty"
                    Details = $dll.FullName
                }
            }
        }
        catch {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Dependency: $($dll.Name)"
                Result = "Fail"
                Message = "Cannot access DLL: $_"
                Details = $dll.FullName
            }
        }
    }

    return $result
}

function Test-DocumentationCompleteness {
    <#
    .SYNOPSIS
    Validates documentation for completeness and quality
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $docsPath = Join-Path $PackagePath "docs"
    if (-not (Test-Path $docsPath)) {
        $result.TestsRun++
        $result.TestsFailed++
        $result.Results += @{
            Test = "Documentation Directory"
            Result = "Fail"
            Message = "Documentation directory not found"
            Details = $docsPath
        }
        return $result
    }

    # Required documentation files
    $requiredDocs = @(
        "README.md",
        "USER-MANUAL.md",
        "TROUBLESHOOTING.md",
        "CONFIG-REFERENCE.md"
    )

    foreach ($doc in $requiredDocs) {
        $result.TestsRun++
        $docPath = Join-Path $docsPath $doc

        if (Test-Path $docPath) {
            $content = Get-Content $docPath -Raw
            if ($content.Length -gt 100) {
                $result.TestsPassed++
                $result.Results += @{
                    Test = "Documentation: $doc"
                    Result = "Pass"
                    Message = "Document exists with adequate content: $($content.Length) characters"
                    Details = $docPath
                }
            } else {
                $result.TestsWarning++
                $result.Results += @{
                    Test = "Documentation: $doc"
                    Result = "Warning"
                    Message = "Document exists but content is minimal: $($content.Length) characters"
                    Details = $docPath
                }
            }
        } else {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Documentation: $doc"
                Result = "Fail"
                Message = "Required documentation file missing"
                Details = $docPath
            }
        }
    }

    # Font information validation
    $result.TestsRun++
    $fontInfoPath = Join-Path $PackagePath "fonts\FONT-INFO.md"
    if (Test-Path $fontInfoPath) {
        $result.TestsPassed++
        $result.Results += @{
            Test = "Font Information Documentation"
            Result = "Pass"
            Message = "Font information document exists"
            Details = $fontInfoPath
        }
    } else {
        $result.TestsWarning++
        $result.Results += @{
            Test = "Font Information Documentation"
            Result = "Warning"
            Message = "Font information document missing"
            Details = $fontInfoPath
        }
    }

    return $result
}

#endregion

#region Dynamic Testing

function Invoke-DynamicTesting {
    <#
    .SYNOPSIS
    Performs dynamic testing by executing components and validating behavior
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath,

        [hashtable]$Config
    )

    Write-BuildLog "Starting dynamic testing" -Level "Debug"

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
        Errors = @()
        Warnings = @()
    }

    try {
        # Application startup test
        $startupResult = Test-ApplicationStartup -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $startupResult

        # Configuration loading test
        $configResult = Test-ConfigurationLoading -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $configResult

        # PowerShell script execution test
        $scriptResult = Test-ScriptExecution -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $scriptResult

        Write-BuildLog "Dynamic testing completed: $($result.TestsPassed)/$($result.TestsRun) tests passed" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Dynamic testing failed: $_"
        Write-BuildLog "Dynamic testing error: $_" -Level "Error"
        throw
    }
}

function Test-ApplicationStartup {
    <#
    .SYNOPSIS
    Tests application startup and basic functionality
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $exePath = Join-Path $PackagePath "bin\EscPosDummyPrinter.exe"

    if (-not (Test-Path $exePath)) {
        $result.TestsRun++
        $result.TestsSkipped++
        $result.Results += @{
            Test = "Application Startup"
            Result = "Skipped"
            Message = "Executable not found"
            Details = $exePath
        }
        return $result
    }

    # Test version command
    $result.TestsRun++
    try {
        $versionOutput = & $exePath --version 2>&1
        if ($LASTEXITCODE -eq 0) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Application Version Command"
                Result = "Pass"
                Message = "Version command successful: $versionOutput"
                Details = $exePath
            }
        } else {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Application Version Command"
                Result = "Fail"
                Message = "Version command failed with exit code: $LASTEXITCODE"
                Details = $exePath
            }
        }
    }
    catch {
        $result.TestsFailed++
        $result.Results += @{
            Test = "Application Version Command"
            Result = "Fail"
            Message = "Version command execution failed: $_"
            Details = $exePath
        }
    }

    # Test help command
    $result.TestsRun++
    try {
        $helpOutput = & $exePath --help 2>&1
        if ($LASTEXITCODE -eq 0) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Application Help Command"
                Result = "Pass"
                Message = "Help command successful"
                Details = $exePath
            }
        } else {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Application Help Command"
                Result = "Warning"
                Message = "Help command returned non-zero exit code: $LASTEXITCODE"
                Details = $exePath
            }
        }
    }
    catch {
        $result.TestsWarning++
        $result.Results += @{
            Test = "Application Help Command"
            Result = "Warning"
            Message = "Help command execution failed: $_"
            Details = $exePath
        }
    }

    return $result
}

function Test-ConfigurationLoading {
    <#
    .SYNOPSIS
    Tests configuration file loading and validation
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $configPath = Join-Path $PackagePath "bin\config.yml"

    if (-not (Test-Path $configPath)) {
        $result.TestsRun++
        $result.TestsSkipped++
        $result.Results += @{
            Test = "Configuration Loading"
            Result = "Skipped"
            Message = "Configuration file not found"
            Details = $configPath
        }
        return $result
    }

    # Test configuration file loading
    $result.TestsRun++
    try {
        $configContent = Get-Content $configPath -Raw
        $config = ConvertTo-HashtableFromYaml -YamlContent $configContent

        if ($config -and $config.Count -gt 0) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Configuration File Loading"
                Result = "Pass"
                Message = "Configuration loaded successfully with $($config.Count) sections"
                Details = $configPath
            }
        } else {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Configuration File Loading"
                Result = "Fail"
                Message = "Configuration loaded but appears to be empty"
                Details = $configPath
            }
        }
    }
    catch {
        $result.TestsFailed++
        $result.Results += @{
            Test = "Configuration File Loading"
            Result = "Fail"
            Message = "Configuration loading failed: $_"
            Details = $configPath
        }
    }

    return $result
}

function Test-ScriptExecution {
    <#
    .SYNOPSIS
    Tests PowerShell script execution and validation
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $scriptsPath = Join-Path $PackagePath "scripts"

    if (-not (Test-Path $scriptsPath)) {
        $result.TestsRun++
        $result.TestsSkipped++
        $result.Results += @{
            Test = "Script Execution"
            Result = "Skipped"
            Message = "Scripts directory not found"
            Details = $scriptsPath
        }
        return $result
    }

    # Test status script with ValidateOnly parameter
    $statusScript = Join-Path $scriptsPath "Get-VirtualPrinterStatus.ps1"
    if (Test-Path $statusScript) {
        $result.TestsRun++
        try {
            $output = & PowerShell -ExecutionPolicy Bypass -File $statusScript -OutputFormat JSON 2>&1
            if ($LASTEXITCODE -eq 0 -or $LASTEXITCODE -eq 1) { # Allow exit code 1 for status checks
                $result.TestsPassed++
                $result.Results += @{
                    Test = "Status Script Execution"
                    Result = "Pass"
                    Message = "Status script executed successfully"
                    Details = $statusScript
                }
            } else {
                $result.TestsFailed++
                $result.Results += @{
                    Test = "Status Script Execution"
                    Result = "Fail"
                    Message = "Status script failed with exit code: $LASTEXITCODE"
                    Details = $statusScript
                }
            }
        }
        catch {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Status Script Execution"
                Result = "Fail"
                Message = "Status script execution failed: $_"
                Details = $statusScript
            }
        }
    }

    # Test configuration script validation
    $configScript = Join-Path $scriptsPath "Manage-Configuration.ps1"
    if (Test-Path $configScript) {
        $result.TestsRun++
        try {
            $output = & PowerShell -ExecutionPolicy Bypass -File $configScript -Action Validate 2>&1
            if ($LASTEXITCODE -eq 0) {
                $result.TestsPassed++
                $result.Results += @{
                    Test = "Configuration Script Validation"
                    Result = "Pass"
                    Message = "Configuration validation script executed successfully"
                    Details = $configScript
                }
            } else {
                $result.TestsWarning++
                $result.Results += @{
                    Test = "Configuration Script Validation"
                    Result = "Warning"
                    Message = "Configuration validation returned non-zero exit code: $LASTEXITCODE"
                    Details = $configScript
                }
            }
        }
        catch {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Configuration Script Validation"
                Result = "Fail"
                Message = "Configuration script execution failed: $_"
                Details = $configScript
            }
        }
    }

    return $result
}

#endregion

#region Integration Testing

function Invoke-IntegrationTesting {
    <#
    .SYNOPSIS
    Performs integration testing to validate component interactions
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath,

        [hashtable]$Config
    )

    Write-BuildLog "Starting integration testing" -Level "Debug"

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
        Errors = @()
        Warnings = @()
    }

    try {
        # Component integration test
        $componentResult = Test-ComponentIntegration -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $componentResult

        # End-to-end workflow test
        $workflowResult = Test-EndToEndWorkflow -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $workflowResult

        Write-BuildLog "Integration testing completed: $($result.TestsPassed)/$($result.TestsRun) tests passed" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Integration testing failed: $_"
        Write-BuildLog "Integration testing error: $_" -Level "Error"
        throw
    }
}

function Test-ComponentIntegration {
    <#
    .SYNOPSIS
    Tests integration between package components
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    # Test scripts can find required files
    $result.TestsRun++
    $requiredPaths = @(
        "bin\EscPosDummyPrinter.exe",
        "bin\config.yml",
        "docs\README.md"
    )

    $missingPaths = @()
    foreach ($path in $requiredPaths) {
        $fullPath = Join-Path $PackagePath $path
        if (-not (Test-Path $fullPath)) {
            $missingPaths += $path
        }
    }

    if ($missingPaths.Count -eq 0) {
        $result.TestsPassed++
        $result.Results += @{
            Test = "Component File Dependencies"
            Result = "Pass"
            Message = "All required component files found"
            Details = $PackagePath
        }
    } else {
        $result.TestsFailed++
        $result.Results += @{
            Test = "Component File Dependencies"
            Result = "Fail"
            Message = "Missing required files: $($missingPaths -join ', ')"
            Details = $PackagePath
        }
    }

    # Test script cross-references
    $result.TestsRun++
    $scriptsPath = Join-Path $PackagePath "scripts"
    if (Test-Path $scriptsPath) {
        $scriptFiles = Get-ChildItem $scriptsPath -Filter "*.ps1" -File
        $referenceErrors = @()

        foreach ($script in $scriptFiles) {
            $content = Get-Content $script.FullName -Raw

            # Check for hardcoded paths that should be relative
            if ($content -match 'C:\\|D:\\|E:\\') {
                $referenceErrors += "$($script.Name): Contains hardcoded absolute paths"
            }

            # Check for proper relative path usage
            if ($content -match '\.\.\\\w+' -and $content -notmatch '\.\.\\bin|\.\.\\docs|\.\.\\output') {
                $referenceErrors += "$($script.Name): Uses non-standard relative paths"
            }
        }

        if ($referenceErrors.Count -eq 0) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Script Cross-References"
                Result = "Pass"
                Message = "All script cross-references are valid"
                Details = $scriptsPath
            }
        } else {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Script Cross-References"
                Result = "Warning"
                Message = "Potential reference issues: $($referenceErrors -join '; ')"
                Details = $scriptsPath
            }
        }
    } else {
        $result.TestsSkipped++
        $result.Results += @{
            Test = "Script Cross-References"
            Result = "Skipped"
            Message = "Scripts directory not found"
            Details = $scriptsPath
        }
    }

    return $result
}

function Test-EndToEndWorkflow {
    <#
    .SYNOPSIS
    Tests complete end-to-end workflows
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    # Test setup workflow simulation
    $result.TestsRun++
    try {
        # Simulate checking system requirements
        $systemCheck = $true

        # Check PowerShell version
        if ($PSVersionTable.PSVersion.Major -lt 5) {
            $systemCheck = $false
        }

        # Check required paths exist
        $requiredComponents = @(
            "bin\EscPosDummyPrinter.exe",
            "scripts\Install-VirtualPrinter.ps1",
            "scripts\Get-VirtualPrinterStatus.ps1"
        )

        foreach ($component in $requiredComponents) {
            if (-not (Test-Path (Join-Path $PackagePath $component))) {
                $systemCheck = $false
                break
            }
        }

        if ($systemCheck) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Setup Workflow Simulation"
                Result = "Pass"
                Message = "All setup prerequisites met"
                Details = $PackagePath
            }
        } else {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Setup Workflow Simulation"
                Result = "Fail"
                Message = "Setup prerequisites not met"
                Details = $PackagePath
            }
        }
    }
    catch {
        $result.TestsFailed++
        $result.Results += @{
            Test = "Setup Workflow Simulation"
            Result = "Fail"
            Message = "Setup workflow test failed: $_"
            Details = $PackagePath
        }
    }

    return $result
}

#endregion

#region Performance Testing

function Invoke-PerformanceTesting {
    <#
    .SYNOPSIS
    Performs performance testing and benchmarking
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath,

        [hashtable]$Config
    )

    Write-BuildLog "Starting performance testing" -Level "Debug"

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
        Errors = @()
        Warnings = @()
    }

    try {
        # Package size test
        $sizeResult = Test-PackageSize -PackagePath $PackagePath -Config $Config
        $result = Merge-TestResults -Result $result -NewResult $sizeResult

        # Startup performance test
        $startupResult = Test-StartupPerformance -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $startupResult

        Write-BuildLog "Performance testing completed: $($result.TestsPassed)/$($result.TestsRun) tests passed" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Performance testing failed: $_"
        Write-BuildLog "Performance testing error: $_" -Level "Error"
        throw
    }
}

function Test-PackageSize {
    <#
    .SYNOPSIS
    Tests package size constraints
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath,

        [hashtable]$Config
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $result.TestsRun++
    try {
        $size = Get-ChildItem $PackagePath -Recurse -File | Measure-Object -Property Length -Sum
        $sizeMB = [math]::Round($size.Sum / 1MB, 2)

        # Default size limit: 50MB
        $maxSizeMB = if ($Config.performance -and $Config.performance.maxPackageSizeMB) {
            $Config.performance.maxPackageSizeMB
        } else {
            50
        }

        if ($sizeMB -le $maxSizeMB) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Package Size Constraint"
                Result = "Pass"
                Message = "Package size within limits: ${sizeMB}MB (limit: ${maxSizeMB}MB)"
                Details = $PackagePath
            }
        } else {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Package Size Constraint"
                Result = "Warning"
                Message = "Package size exceeds limit: ${sizeMB}MB > ${maxSizeMB}MB"
                Details = $PackagePath
            }
        }
    }
    catch {
        $result.TestsFailed++
        $result.Results += @{
            Test = "Package Size Constraint"
            Result = "Fail"
            Message = "Failed to calculate package size: $_"
            Details = $PackagePath
        }
    }

    return $result
}

function Test-StartupPerformance {
    <#
    .SYNOPSIS
    Tests application startup performance
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $exePath = Join-Path $PackagePath "bin\EscPosDummyPrinter.exe"

    if (-not (Test-Path $exePath)) {
        $result.TestsRun++
        $result.TestsSkipped++
        $result.Results += @{
            Test = "Startup Performance"
            Result = "Skipped"
            Message = "Executable not found"
            Details = $exePath
        }
        return $result
    }

    $result.TestsRun++
    try {
        $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        $output = & $exePath --version 2>&1
        $stopwatch.Stop()

        $startupTime = $stopwatch.ElapsedMilliseconds

        # Startup should complete within 5 seconds
        if ($startupTime -lt 5000) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Application Startup Performance"
                Result = "Pass"
                Message = "Startup completed in ${startupTime}ms (acceptable)"
                Details = $exePath
            }
        } else {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Application Startup Performance"
                Result = "Warning"
                Message = "Startup took ${startupTime}ms (may be slow)"
                Details = $exePath
            }
        }
    }
    catch {
        $result.TestsFailed++
        $result.Results += @{
            Test = "Application Startup Performance"
            Result = "Fail"
            Message = "Startup performance test failed: $_"
            Details = $exePath
        }
    }

    return $result
}

#endregion

#region Security Testing

function Invoke-SecurityTesting {
    <#
    .SYNOPSIS
    Performs security testing and vulnerability assessment
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath,

        [hashtable]$Config
    )

    Write-BuildLog "Starting security testing" -Level "Debug"

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
        Errors = @()
        Warnings = @()
    }

    try {
        # File permissions test
        $permissionsResult = Test-FilePermissions -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $permissionsResult

        # Script security test
        $scriptSecurityResult = Test-ScriptSecurity -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $scriptSecurityResult

        Write-BuildLog "Security testing completed: $($result.TestsPassed)/$($result.TestsRun) tests passed" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Security testing failed: $_"
        Write-BuildLog "Security testing error: $_" -Level "Error"
        throw
    }
}

function Test-FilePermissions {
    <#
    .SYNOPSIS
    Tests file permissions and access controls
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    # Test executable permissions
    $result.TestsRun++
    $exePath = Join-Path $PackagePath "bin\EscPosDummyPrinter.exe"

    if (Test-Path $exePath) {
        try {
            $acl = Get-Acl $exePath
            $accessRules = $acl.Access

            # Check if file has reasonable permissions
            $hasProperPermissions = $true
            foreach ($rule in $accessRules) {
                if ($rule.AccessControlType -eq "Allow" -and
                    $rule.FileSystemRights -match "FullControl" -and
                    $rule.IdentityReference -eq "Everyone") {
                    $hasProperPermissions = $false
                    break
                }
            }

            if ($hasProperPermissions) {
                $result.TestsPassed++
                $result.Results += @{
                    Test = "Executable File Permissions"
                    Result = "Pass"
                    Message = "File permissions are appropriately restrictive"
                    Details = $exePath
                }
            } else {
                $result.TestsWarning++
                $result.Results += @{
                    Test = "Executable File Permissions"
                    Result = "Warning"
                    Message = "File may have overly permissive access rights"
                    Details = $exePath
                }
            }
        }
        catch {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Executable File Permissions"
                Result = "Warning"
                Message = "Cannot check file permissions: $_"
                Details = $exePath
            }
        }
    } else {
        $result.TestsSkipped++
        $result.Results += @{
            Test = "Executable File Permissions"
            Result = "Skipped"
            Message = "Executable not found"
            Details = $exePath
        }
    }

    return $result
}

function Test-ScriptSecurity {
    <#
    .SYNOPSIS
    Tests PowerShell scripts for security best practices
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $scriptsPath = Join-Path $PackagePath "scripts"
    if (-not (Test-Path $scriptsPath)) {
        return $result
    }

    $scriptFiles = Get-ChildItem $scriptsPath -Filter "*.ps1" -File

    foreach ($script in $scriptFiles) {
        $content = Get-Content $script.FullName -Raw

        # Check for dangerous operations
        $result.TestsRun++
        $dangerousPatterns = @(
            'Invoke-Expression',
            'iex ',
            'Download.*Execute',
            'Net\.WebClient',
            '\.DownloadString',
            'Start-Process.*Hidden'
        )

        $foundDangerous = @()
        foreach ($pattern in $dangerousPatterns) {
            if ($content -match $pattern) {
                $foundDangerous += $pattern
            }
        }

        if ($foundDangerous.Count -eq 0) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Script Security: $($script.Name)"
                Result = "Pass"
                Message = "No dangerous operations detected"
                Details = $script.FullName
            }
        } else {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Script Security: $($script.Name)"
                Result = "Warning"
                Message = "Potentially dangerous operations: $($foundDangerous -join ', ')"
                Details = $script.FullName
            }
        }

        # Check for proper input validation
        $result.TestsRun++
        if ($content -match 'param\s*\([\s\S]*?\[ValidateSet|Mandatory.*=.*true|\[Parameter\(') {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Input Validation: $($script.Name)"
                Result = "Pass"
                Message = "Parameter validation implemented"
                Details = $script.FullName
            }
        } else {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Input Validation: $($script.Name)"
                Result = "Warning"
                Message = "Limited parameter validation detected"
                Details = $script.FullName
            }
        }
    }

    return $result
}

#endregion

#region Documentation Testing

function Invoke-DocumentationTesting {
    <#
    .SYNOPSIS
    Performs comprehensive documentation quality testing
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath,

        [hashtable]$Config
    )

    Write-BuildLog "Starting documentation testing" -Level "Debug"

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
        Errors = @()
        Warnings = @()
    }

    try {
        # Documentation quality test
        $qualityResult = Test-AdvancedDocumentationQuality -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $qualityResult

        # Link validation test
        $linkResult = Test-DocumentationLinks -PackagePath $PackagePath
        $result = Merge-TestResults -Result $result -NewResult $linkResult

        Write-BuildLog "Documentation testing completed: $($result.TestsPassed)/$($result.TestsRun) tests passed" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Documentation testing failed: $_"
        Write-BuildLog "Documentation testing error: $_" -Level "Error"
        throw
    }
}

function Test-AdvancedDocumentationQuality {
    <#
    .SYNOPSIS
    Advanced documentation quality testing
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $docsPath = Join-Path $PackagePath "docs"
    if (-not (Test-Path $docsPath)) {
        return $result
    }

    $docFiles = Get-ChildItem $docsPath -Filter "*.md" -File -Recurse

    foreach ($doc in $docFiles) {
        $content = Get-Content $doc.FullName -Raw

        # Test markdown structure
        $result.TestsRun++
        $headerCount = ($content | Select-String "^#+ " -AllMatches).Matches.Count
        if ($headerCount -gt 0) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Markdown Structure: $($doc.Name)"
                Result = "Pass"
                Message = "Document has proper header structure ($headerCount headers)"
                Details = $doc.FullName
            }
        } else {
            $result.TestsWarning++
            $result.Results += @{
                Test = "Markdown Structure: $($doc.Name)"
                Result = "Warning"
                Message = "Document lacks proper header structure"
                Details = $doc.FullName
            }
        }

        # Test code block formatting
        $result.TestsRun++
        $codeBlocks = ($content | Select-String "```" -AllMatches).Matches.Count
        if ($codeBlocks % 2 -eq 0) {
            $result.TestsPassed++
            $result.Results += @{
                Test = "Code Block Formatting: $($doc.Name)"
                Result = "Pass"
                Message = "Properly formatted code blocks ($($codeBlocks/2) blocks)"
                Details = $doc.FullName
            }
        } else {
            $result.TestsFailed++
            $result.Results += @{
                Test = "Code Block Formatting: $($doc.Name)"
                Result = "Fail"
                Message = "Unmatched code block markers"
                Details = $doc.FullName
            }
        }
    }

    return $result
}

function Test-DocumentationLinks {
    <#
    .SYNOPSIS
    Tests internal links in documentation
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackagePath
    )

    $result = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsWarning = 0
        TestsSkipped = 0
        Results = @()
    }

    $docsPath = Join-Path $PackagePath "docs"
    if (-not (Test-Path $docsPath)) {
        return $result
    }

    $docFiles = Get-ChildItem $docsPath -Filter "*.md" -File -Recurse

    foreach ($doc in $docFiles) {
        $content = Get-Content $doc.FullName -Raw

        # Find markdown links
        $linkPattern = '\[([^\]]+)\]\(([^)]+)\)'
        $matches = [regex]::Matches($content, $linkPattern)

        foreach ($match in $matches) {
            $linkText = $match.Groups[1].Value
            $linkUrl = $match.Groups[2].Value

            $result.TestsRun++

            # Test internal file links
            if ($linkUrl -match '^[^:]+\.md$|^[^:]+\.md#') {
                $targetFile = $linkUrl -replace '#.*$', ''
                $targetPath = Join-Path (Split-Path $doc.FullName -Parent) $targetFile

                if (Test-Path $targetPath) {
                    $result.TestsPassed++
                    $result.Results += @{
                        Test = "Internal Link: $linkText"
                        Result = "Pass"
                        Message = "Link target exists: $targetFile"
                        Details = $doc.FullName
                    }
                } else {
                    $result.TestsFailed++
                    $result.Results += @{
                        Test = "Internal Link: $linkText"
                        Result = "Fail"
                        Message = "Link target not found: $targetFile"
                        Details = $doc.FullName
                    }
                }
            } else {
                # External links - just note them
                $result.TestsPassed++
                $result.Results += @{
                    Test = "External Link: $linkText"
                    Result = "Pass"
                    Message = "External link noted: $linkUrl"
                    Details = $doc.FullName
                }
            }
        }
    }

    return $result
}

#endregion

#region Utility Functions

function Merge-TestResults {
    <#
    .SYNOPSIS
    Merges test results from multiple test functions
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Result,

        [Parameter(Mandatory = $true)]
        [hashtable]$NewResult
    )

    $Result.TestsRun += $NewResult.TestsRun
    $Result.TestsPassed += $NewResult.TestsPassed
    $Result.TestsFailed += $NewResult.TestsFailed
    $Result.TestsWarning += $NewResult.TestsWarning
    $Result.TestsSkipped += $NewResult.TestsSkipped
    $Result.Results += $NewResult.Results

    if ($NewResult.Errors) { $Result.Errors += $NewResult.Errors }
    if ($NewResult.Warnings) { $Result.Warnings += $NewResult.Warnings }

    return $Result
}

function New-QASummary {
    <#
    .SYNOPSIS
    Generates a summary of QA results
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Results
    )

    $duration = if ($Results.EndTime -and $Results.StartTime) {
        $Results.EndTime - $Results.StartTime
    } else {
        New-TimeSpan
    }

    return @{
        TotalDuration = $duration
        SuccessRate = if ($Results.TotalTests -gt 0) {
            [math]::Round(($Results.PassedTests / $Results.TotalTests) * 100, 1)
        } else {
            0
        }
        TestSuiteResults = $Results.TestSuites.Keys | ForEach-Object {
            @{
                Suite = $_
                Passed = $Results.TestSuites[$_].TestsPassed
                Total = $Results.TestSuites[$_].TestsRun
                Rate = if ($Results.TestSuites[$_].TestsRun -gt 0) {
                    [math]::Round(($Results.TestSuites[$_].TestsPassed / $Results.TestSuites[$_].TestsRun) * 100, 1)
                } else {
                    0
                }
            }
        }
        CriticalIssues = $Results.Errors.Count
        Warnings = $Results.Warnings.Count
        OverallStatus = $Results.OverallResult
    }
}

function New-QARecommendations {
    <#
    .SYNOPSIS
    Generates recommendations based on QA results
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Results
    )

    $recommendations = @()

    # Analyze failure patterns
    if ($Results.FailedTests -gt 0) {
        $recommendations += "Address $($Results.FailedTests) failed test(s) before distribution"
    }

    if ($Results.WarningTests -gt 5) {
        $recommendations += "Consider addressing $($Results.WarningTests) warning(s) to improve quality"
    }

    # Test suite specific recommendations
    foreach ($suite in $Results.TestSuites.Keys) {
        $suiteResult = $Results.TestSuites[$suite]
        $successRate = if ($suiteResult.TestsRun -gt 0) {
            ($suiteResult.TestsPassed / $suiteResult.TestsRun) * 100
        } else {
            100
        }

        if ($successRate -lt 80) {
            $recommendations += "Improve $suite test suite (current success rate: $([math]::Round($successRate, 1))%)"
        }
    }

    # Performance recommendations
    if ($Results.TestSuites.ContainsKey("Performance")) {
        $perfResults = $Results.TestSuites["Performance"]
        if ($perfResults.TestsWarning -gt 0) {
            $recommendations += "Review performance optimization opportunities"
        }
    }

    # Security recommendations
    if ($Results.TestSuites.ContainsKey("Security")) {
        $secResults = $Results.TestSuites["Security"]
        if ($secResults.TestsWarning -gt 0 -or $secResults.TestsFailed -gt 0) {
            $recommendations += "Address security concerns before distribution"
        }
    }

    # Documentation recommendations
    if ($Results.TestSuites.ContainsKey("Documentation")) {
        $docResults = $Results.TestSuites["Documentation"]
        if ($docResults.TestsWarning -gt 2) {
            $recommendations += "Improve documentation completeness and quality"
        }
    }

    if ($recommendations.Count -eq 0) {
        $recommendations += "Quality assurance standards met - package ready for distribution"
    }

    return $recommendations
}

function New-QualityAssuranceReport {
    <#
    .SYNOPSIS
    Generates a comprehensive QA report
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Results,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath
    )

    $reportPath = Join-Path $OutputPath "qa-report.html"
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

    $htmlReport = @"
<!DOCTYPE html>
<html>
<head>
    <title>Quality Assurance Report</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background-color: #f5f5f5; }
        .container { max-width: 1200px; margin: 0 auto; background-color: white; padding: 20px; border-radius: 8px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
        .header { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; padding: 20px; border-radius: 8px; margin-bottom: 20px; }
        .summary { display: flex; justify-content: space-around; margin: 20px 0; }
        .metric { text-align: center; padding: 15px; background-color: #f8f9fa; border-radius: 8px; }
        .metric h3 { margin: 0; font-size: 2em; }
        .metric p { margin: 5px 0 0 0; color: #666; }
        .passed { color: #28a745; }
        .failed { color: #dc3545; }
        .warning { color: #ffc107; }
        .skipped { color: #6c757d; }
        .test-suite { margin: 20px 0; padding: 15px; border: 1px solid #dee2e6; border-radius: 8px; }
        .test-suite h3 { margin-top: 0; color: #495057; }
        .test-result { margin: 10px 0; padding: 10px; border-left: 4px solid #dee2e6; background-color: #f8f9fa; }
        .test-result.pass { border-left-color: #28a745; }
        .test-result.fail { border-left-color: #dc3545; }
        .test-result.warning { border-left-color: #ffc107; }
        .test-result.skip { border-left-color: #6c757d; }
        .recommendations { background-color: #e7f3ff; padding: 15px; border-radius: 8px; margin: 20px 0; }
        .footer { text-align: center; margin-top: 30px; padding-top: 20px; border-top: 1px solid #dee2e6; color: #666; }
        table { width: 100%; border-collapse: collapse; margin: 15px 0; }
        th, td { padding: 12px; text-align: left; border-bottom: 1px solid #dee2e6; }
        th { background-color: #f8f9fa; font-weight: 600; }
        .progress-bar { width: 100%; height: 20px; background-color: #e9ecef; border-radius: 10px; overflow: hidden; }
        .progress-fill { height: 100%; background: linear-gradient(90deg, #28a745 0%, #20c997 100%); transition: width 0.3s ease; }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>Quality Assurance Report</h1>
            <p>Generated: $timestamp</p>
            <p>Overall Result: <strong>$($Results.OverallResult)</strong></p>
        </div>

        <div class="summary">
            <div class="metric">
                <h3 class="passed">$($Results.PassedTests)</h3>
                <p>Passed</p>
            </div>
            <div class="metric">
                <h3 class="failed">$($Results.FailedTests)</h3>
                <p>Failed</p>
            </div>
            <div class="metric">
                <h3 class="warning">$($Results.WarningTests)</h3>
                <p>Warnings</p>
            </div>
            <div class="metric">
                <h3 class="skipped">$($Results.SkippedTests)</h3>
                <p>Skipped</p>
            </div>
        </div>

        <div style="margin: 20px 0;">
            <h3>Success Rate: $($Results.Summary.SuccessRate)%</h3>
            <div class="progress-bar">
                <div class="progress-fill" style="width: $($Results.Summary.SuccessRate)%;"></div>
            </div>
        </div>

        <h2>Test Suite Results</h2>
        <table>
            <thead>
                <tr>
                    <th>Test Suite</th>
                    <th>Tests Run</th>
                    <th>Passed</th>
                    <th>Failed</th>
                    <th>Warnings</th>
                    <th>Success Rate</th>
                </tr>
            </thead>
            <tbody>
"@

    foreach ($suite in $Results.TestSuites.Keys) {
        $suiteResult = $Results.TestSuites[$suite]
        $successRate = if ($suiteResult.TestsRun -gt 0) {
            [math]::Round(($suiteResult.TestsPassed / $suiteResult.TestsRun) * 100, 1)
        } else {
            0
        }

        $htmlReport += @"
                <tr>
                    <td><strong>$suite</strong></td>
                    <td>$($suiteResult.TestsRun)</td>
                    <td class="passed">$($suiteResult.TestsPassed)</td>
                    <td class="failed">$($suiteResult.TestsFailed)</td>
                    <td class="warning">$($suiteResult.TestsWarning)</td>
                    <td>${successRate}%</td>
                </tr>
"@
    }

    $htmlReport += @"
            </tbody>
        </table>

        <h2>Detailed Test Results</h2>
"@

    foreach ($suite in $Results.TestSuites.Keys) {
        $suiteResult = $Results.TestSuites[$suite]
        $htmlReport += @"
        <div class="test-suite">
            <h3>$suite Test Suite</h3>
"@

        foreach ($test in $suiteResult.Results) {
            $cssClass = switch ($test.Result) {
                "Pass" { "pass" }
                "Fail" { "fail" }
                "Warning" { "warning" }
                "Skipped" { "skip" }
                default { "" }
            }

            $htmlReport += @"
            <div class="test-result $cssClass">
                <strong>$($test.Test)</strong> - $($test.Result)<br>
                <small>$($test.Message)</small>
            </div>
"@
        }

        $htmlReport += "</div>"
    }

    if ($Results.Recommendations.Count -gt 0) {
        $htmlReport += @"
        <div class="recommendations">
            <h2>Recommendations</h2>
            <ul>
"@

        foreach ($recommendation in $Results.Recommendations) {
            $htmlReport += "<li>$recommendation</li>"
        }

        $htmlReport += @"
            </ul>
        </div>
"@
    }

    $duration = if ($Results.Summary.TotalDuration) {
        $Results.Summary.TotalDuration.ToString("mm\:ss")
    } else {
        "Unknown"
    }

    $htmlReport += @"
        <div class="footer">
            <p>Quality Assurance completed in $duration</p>
            <p>Report generated by ESC/POS Dummy Printer Quality Assurance Framework</p>
        </div>
    </div>
</body>
</html>
"@

    Set-Content -Path $reportPath -Value $htmlReport -Encoding UTF8

    return @{
        ReportPath = $reportPath
        Success = $true
    }
}

function Export-QAResults {
    <#
    .SYNOPSIS
    Exports QA results to JSON format
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Results,

        [Parameter(Mandatory = $true)]
        [string]$ExportPath
    )

    try {
        $jsonResults = $Results | ConvertTo-Json -Depth 10
        Set-Content -Path $ExportPath -Value $jsonResults -Encoding UTF8
        Write-BuildLog "QA results exported to: $ExportPath" -Level "Success"
    }
    catch {
        Write-BuildLog "Failed to export QA results: $_" -Level "Error"
        throw
    }
}

#endregion

# Export public functions
Export-ModuleMember -Function @(
    'Invoke-QualityAssurance',
    'Invoke-StaticAnalysis',
    'Invoke-DynamicTesting',
    'Invoke-IntegrationTesting',
    'Invoke-PerformanceTesting',
    'Invoke-SecurityTesting',
    'Invoke-DocumentationTesting',
    'New-QualityAssuranceReport',
    'Export-QAResults'
)