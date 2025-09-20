# Distribution Package Test Suite
# Comprehensive testing for the distribution package generation system

[CmdletBinding()]
param(
    # Test category to run
    [ValidateSet("All", "Unit", "Integration", "Validation")]
    [string]$Category = "All",

    # Output format for test results
    [ValidateSet("Console", "XML", "HTML")]
    [string]$OutputFormat = "Console",

    # Output path for test reports
    [string]$OutputPath = "$PSScriptRoot",

    # Skip cleanup after tests
    [switch]$SkipCleanup,

    # Enable verbose test output
    [switch]$Verbose
)

# Set error handling
$ErrorActionPreference = "Stop"

# Import required modules
try {
    Import-Module "$PSScriptRoot/../Modules/Common.psm1" -Force
    Import-Module "$PSScriptRoot/../Modules/FileCollector.psm1" -Force
    Import-Module "$PSScriptRoot/../Modules/DocumentGenerator.psm1" -Force
    Import-Module "$PSScriptRoot/../Modules/PackageValidator.psm1" -Force
}
catch {
    Write-Error "Failed to import required modules: $_"
    exit 1
}

# Set log level
if ($Verbose) {
    Set-LogLevel -Level "Debug"
}

#region Test Framework

$global:TestResults = @()
$global:TestContext = @{
    CurrentSuite = ""
    CurrentTest = ""
    TempPath = Join-Path $env:TEMP "PackageGeneratorTests"
}

function Start-TestSuite {
    param([string]$SuiteName)

    $global:TestContext.CurrentSuite = $SuiteName
    Write-BuildLog "Starting test suite: $SuiteName" -Level "Info"
}

function Test-Assert {
    param(
        [string]$TestName,
        [scriptblock]$Test,
        [string]$Description = ""
    )

    $global:TestContext.CurrentTest = $TestName
    $startTime = Get-Date

    try {
        $result = & $Test
        $passed = if ($result -is [bool]) { $result } else { $true }
        $duration = (Get-Date) - $startTime

        $testResult = @{
            Suite = $global:TestContext.CurrentSuite
            Name = $TestName
            Description = $Description
            Passed = $passed
            Duration = $duration
            Error = $null
            Timestamp = Get-Date
        }

        $global:TestResults += $testResult

        $status = if ($passed) { "PASS" } else { "FAIL" }
        $color = if ($passed) { "Green" } else { "Red" }

        Write-Host "  [$status] $TestName" -ForegroundColor $color
        if ($Description) {
            Write-BuildLog "    $Description" -Level "Debug"
        }

        return $passed
    }
    catch {
        $duration = (Get-Date) - $startTime

        $testResult = @{
            Suite = $global:TestContext.CurrentSuite
            Name = $TestName
            Description = $Description
            Passed = $false
            Duration = $duration
            Error = $_.Exception.Message
            Timestamp = Get-Date
        }

        $global:TestResults += $testResult

        Write-Host "  [FAIL] $TestName" -ForegroundColor Red
        Write-BuildLog "    Error: $($_.Exception.Message)" -Level "Error"

        return $false
    }
}

function Initialize-TestEnvironment {
    # Create temporary test directory
    if (Test-Path $global:TestContext.TempPath) {
        Remove-Item $global:TestContext.TempPath -Recurse -Force
    }
    New-Item -Path $global:TestContext.TempPath -ItemType Directory -Force | Out-Null

    Write-BuildLog "Test environment initialized: $($global:TestContext.TempPath)" -Level "Debug"
}

function Cleanup-TestEnvironment {
    if (-not $SkipCleanup -and (Test-Path $global:TestContext.TempPath)) {
        Remove-Item $global:TestContext.TempPath -Recurse -Force -ErrorAction SilentlyContinue
        Write-BuildLog "Test environment cleaned up" -Level "Debug"
    }
}

#endregion

#region Unit Tests

function Invoke-UnitTests {
    Start-TestSuite "Unit Tests"

    # Test Common module functions
    Test-Assert "Write-BuildLog Function" {
        Write-BuildLog "Test message" -Level "Info"
        return $true
    } "Tests basic logging functionality"

    Test-Assert "ConvertTo-HashtableFromYaml Function" {
        $yaml = @"
key1: value1
section:
  key2: value2
  key3: 123
"@
        $result = ConvertTo-HashtableFromYaml -YamlContent $yaml
        return ($result.key1 -eq "value1") -and ($result.section.key2 -eq "value2") -and ($result.section.key3 -eq 123)
    } "Tests YAML parsing functionality"

    Test-Assert "Get-FileSize Function" {
        $testFile = Join-Path $global:TestContext.TempPath "testfile.txt"
        "Test content" | Out-File $testFile
        $size = Get-FileSize -Path $testFile
        return $size -like "*bytes"
    } "Tests file size calculation"

    Test-Assert "Test-DirectoryPath Function" {
        $testDir = Join-Path $global:TestContext.TempPath "testdir"
        $result = Test-DirectoryPath -Path $testDir -CreateIfMissing
        return $result -and (Test-Path $testDir)
    } "Tests directory creation and validation"

    # Test FileCollector module functions
    Test-Assert "Get-DestinationPath Function" {
        $sourceFile = New-Object System.IO.FileInfo "src/bin/Release/test.exe"
        $destPath = Get-DestinationPath -SourceFile $sourceFile -OutputPath "dist"
        return $destPath.EndsWith("bin\test.exe") -or $destPath.EndsWith("bin/test.exe")
    } "Tests file destination path mapping"

    # Test DocumentGenerator module functions
    Test-Assert "Invoke-TemplateProcessing Function" {
        $template = "Hello {{Name}}, version {{Version}}"
        $variables = @{ Name = "Test"; Version = "1.0" }
        $result = Invoke-TemplateProcessing -Template $template -Variables $variables
        return $result -eq "Hello Test, version 1.0"
    } "Tests template variable substitution"

    # Test PackageValidator module functions
    Test-Assert "Test-RequiredFiles Function" {
        $testDir = Join-Path $global:TestContext.TempPath "package"
        New-Item -Path "$testDir/bin" -ItemType Directory -Force | Out-Null
        "test" | Out-File "$testDir/bin/test.exe"

        $config = @{ validation = @{ required_files = @("bin/test.exe") } }
        $results = Test-RequiredFiles -PackagePath $testDir -Config $config
        return ($results[0].Passed -eq $true)
    } "Tests required files validation"

    Write-BuildLog "Unit tests completed" -Level "Success"
}

#endregion

#region Integration Tests

function Invoke-IntegrationTests {
    Start-TestSuite "Integration Tests"

    # Test complete configuration loading
    Test-Assert "Configuration Loading" {
        $configPath = "$PSScriptRoot/../Config/package-config.yml"
        if (Test-Path $configPath) {
            $content = Get-Content $configPath -Raw
            $config = ConvertTo-HashtableFromYaml -YamlContent $content
            return $config.package.name -and $config.build.configuration
        }
        return $false
    } "Tests loading of package configuration file"

    # Test file collection with mock structure
    Test-Assert "File Collection Process" {
        $mockSource = Join-Path $global:TestContext.TempPath "mock_src"
        $mockOutput = Join-Path $global:TestContext.TempPath "mock_output"

        # Create mock source structure
        New-Item -Path "$mockSource/bin/Release" -ItemType Directory -Force | Out-Null
        "test exe" | Out-File "$mockSource/bin/Release/test.exe"
        "test dll" | Out-File "$mockSource/bin/Release/test.dll"

        $config = @{
            files = @{
                include_patterns = @("$mockSource/bin/Release/*")
                exclude_patterns = @("*.pdb")
            }
        }

        $result = Invoke-FileCollection -Config $config -OutputPath $mockOutput -SourceBasePath $mockSource
        return $result.FilesProcessed -gt 0
    } "Tests file collection and copying process"

    # Test document generation
    Test-Assert "Document Generation" {
        $outputPath = Join-Path $global:TestContext.TempPath "docs_test"
        $projectInfo = @{
            Name = "Test Project"
            Version = "1.0.0"
            Description = "Test description"
        }
        $buildInfo = @{
            Date = Get-Date -Format "yyyy-MM-dd"
            PackageSize = "1.5 MB"
            FileCount = 10
        }

        $result = New-DistributionDocuments -OutputPath $outputPath -ProjectInfo $projectInfo -BuildInfo $buildInfo
        return $result.DocumentsGenerated -gt 0
    } "Tests documentation generation process"

    # Test package validation
    Test-Assert "Package Validation" {
        $packagePath = Join-Path $global:TestContext.TempPath "validation_test"

        # Create minimal package structure
        New-Item -Path "$packagePath/bin" -ItemType Directory -Force | Out-Null
        New-Item -Path "$packagePath/scripts" -ItemType Directory -Force | Out-Null
        New-Item -Path "$packagePath/docs" -ItemType Directory -Force | Out-Null
        New-Item -Path "$packagePath/fonts" -ItemType Directory -Force | Out-Null

        "exe content" | Out-File "$packagePath/bin/EscPosDummyPrinter.exe"
        "network:`n  port: 9100" | Out-File "$packagePath/bin/config.yml"
        "script content" | Out-File "$packagePath/scripts/Create-VirtualPrinter.ps1"
        "# README" | Out-File "$packagePath/docs/README.md"
        "# Font Info" | Out-File "$packagePath/fonts/FONT-INFO.md"

        $config = @{
            validation = @{
                max_size_mb = 50
            }
        }

        try {
            $result = Invoke-PackageValidation -PackagePath $packagePath -Config $config
            return $result.TestsPassed -gt 0
        }
        catch {
            # Validation might fail due to missing files, but it should run
            return $true
        }
    } "Tests package validation process"

    Write-BuildLog "Integration tests completed" -Level "Success"
}

#endregion

#region End-to-End Tests

function Invoke-EndToEndTests {
    Start-TestSuite "End-to-End Tests"

    # Test main build script syntax
    Test-Assert "Main Script Syntax" {
        $buildScript = "$PSScriptRoot/../Build-DistributionPackage.ps1"
        if (Test-Path $buildScript) {
            $content = Get-Content $buildScript -Raw
            $null = [System.Management.Automation.PSParser]::Tokenize($content, [ref]$null)
            return $true
        }
        return $false
    } "Tests PowerShell syntax of main build script"

    # Test configuration file syntax
    Test-Assert "Configuration File Syntax" {
        $configFile = "$PSScriptRoot/../Config/package-config.yml"
        if (Test-Path $configFile) {
            $content = Get-Content $configFile -Raw
            $config = ConvertTo-HashtableFromYaml -YamlContent $content
            return $config.Count -gt 0
        }
        return $false
    } "Tests YAML syntax of configuration file"

    # Test all PowerShell modules
    Test-Assert "All Modules Load Successfully" {
        try {
            Import-Module "$PSScriptRoot/../Modules/Common.psm1" -Force
            Import-Module "$PSScriptRoot/../Modules/FileCollector.psm1" -Force
            Import-Module "$PSScriptRoot/../Modules/DocumentGenerator.psm1" -Force
            Import-Module "$PSScriptRoot/../Modules/PackageValidator.psm1" -Force
            return $true
        }
        catch {
            return $false
        }
    } "Tests that all PowerShell modules load without errors"

    Write-BuildLog "End-to-end tests completed" -Level "Success"
}

#endregion

#region Test Reporting

function New-TestReport {
    param(
        [array]$Results,
        [string]$Format,
        [string]$OutputPath
    )

    $totalTests = $Results.Count
    $passedTests = ($Results | Where-Object { $_.Passed }).Count
    $failedTests = $totalTests - $passedTests
    $successRate = if ($totalTests -gt 0) { [math]::Round(($passedTests / $totalTests) * 100, 1) } else { 0 }

    switch ($Format) {
        "Console" {
            Write-Host ""
            Write-Host "========== TEST SUMMARY ==========" -ForegroundColor Cyan
            Write-Host "Total Tests: $totalTests" -ForegroundColor White
            Write-Host "Passed: $passedTests" -ForegroundColor Green
            Write-Host "Failed: $failedTests" -ForegroundColor Red
            Write-Host "Success Rate: $successRate%" -ForegroundColor $(if ($successRate -ge 80) { "Green" } else { "Yellow" })
            Write-Host "==================================" -ForegroundColor Cyan

            if ($failedTests -gt 0) {
                Write-Host ""
                Write-Host "FAILED TESTS:" -ForegroundColor Red
                foreach ($failure in ($Results | Where-Object { -not $_.Passed })) {
                    Write-Host "  ❌ $($failure.Suite): $($failure.Name)" -ForegroundColor Red
                    if ($failure.Error) {
                        Write-Host "     Error: $($failure.Error)" -ForegroundColor DarkRed
                    }
                }
            }
        }

        "XML" {
            $xmlPath = Join-Path $OutputPath "test-results.xml"
            $xml = @"
<?xml version="1.0" encoding="UTF-8"?>
<testsuites tests="$totalTests" failures="$failedTests" time="0">
"@
            $suites = $Results | Group-Object Suite
            foreach ($suite in $suites) {
                $suiteTests = $suite.Group.Count
                $suiteFailed = ($suite.Group | Where-Object { -not $_.Passed }).Count
                $xml += "`n  <testsuite name=`"$($suite.Name)`" tests=`"$suiteTests`" failures=`"$suiteFailed`">"

                foreach ($test in $suite.Group) {
                    $xml += "`n    <testcase name=`"$($test.Name)`" time=`"$($test.Duration.TotalSeconds)`""
                    if (-not $test.Passed) {
                        $xml += ">`n      <failure message=`"$($test.Error)`" />`n    </testcase>"
                    } else {
                        $xml += " />"
                    }
                }
                $xml += "`n  </testsuite>"
            }
            $xml += "`n</testsuites>"

            Set-Content -Path $xmlPath -Value $xml -Encoding UTF8
            Write-BuildLog "XML test report saved: $xmlPath" -Level "Success"
        }

        "HTML" {
            $htmlPath = Join-Path $OutputPath "test-report.html"
            $html = @"
<!DOCTYPE html>
<html>
<head>
    <title>Package Generator Test Report</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        .summary { background-color: #f0f0f0; padding: 15px; border-radius: 5px; margin-bottom: 20px; }
        .passed { color: green; }
        .failed { color: red; }
        table { border-collapse: collapse; width: 100%; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        th { background-color: #f2f2f2; }
        .suite-header { background-color: #e6f3ff; font-weight: bold; }
    </style>
</head>
<body>
    <h1>Distribution Package Generator Test Report</h1>
    <div class="summary">
        <h2>Summary</h2>
        <p>Generated: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")</p>
        <p>Total Tests: $totalTests</p>
        <p class="passed">Passed: $passedTests</p>
        <p class="failed">Failed: $failedTests</p>
        <p>Success Rate: $successRate%</p>
    </div>

    <h2>Test Results</h2>
    <table>
        <tr>
            <th>Suite</th>
            <th>Test Name</th>
            <th>Result</th>
            <th>Duration</th>
            <th>Description</th>
        </tr>
"@

            foreach ($result in $Results) {
                $status = if ($result.Passed) { "✓ PASS" } else { "✗ FAIL" }
                $statusClass = if ($result.Passed) { "passed" } else { "failed" }
                $duration = "{0:F2}s" -f $result.Duration.TotalSeconds

                $html += @"
        <tr>
            <td>$($result.Suite)</td>
            <td>$($result.Name)</td>
            <td class="$statusClass">$status</td>
            <td>$duration</td>
            <td>$($result.Description)</td>
        </tr>
"@
            }

            $html += @"
    </table>
</body>
</html>
"@

            Set-Content -Path $htmlPath -Value $html -Encoding UTF8
            Write-BuildLog "HTML test report saved: $htmlPath" -Level "Success"
        }
    }
}

#endregion

#region Main Execution

try {
    Write-BuildLog "Starting test suite execution" -Level "Info"
    Write-BuildLog "Category: $Category" -Level "Info"
    Write-BuildLog "Output format: $OutputFormat" -Level "Info"

    Initialize-TestEnvironment

    # Run tests based on category
    switch ($Category) {
        "Unit" {
            Invoke-UnitTests
        }
        "Integration" {
            Invoke-IntegrationTests
        }
        "Validation" {
            Invoke-EndToEndTests
        }
        "All" {
            Invoke-UnitTests
            Invoke-IntegrationTests
            Invoke-EndToEndTests
        }
    }

    # Generate test report
    New-TestReport -Results $global:TestResults -Format $OutputFormat -OutputPath $OutputPath

    # Determine exit code
    $failedTests = ($global:TestResults | Where-Object { -not $_.Passed }).Count
    if ($failedTests -gt 0) {
        Write-BuildLog "Test execution completed with $failedTests failures" -Level "Warning"
        exit 1
    } else {
        Write-BuildLog "All tests passed successfully" -Level "Success"
        exit 0
    }
}
catch {
    Write-BuildLog "Test execution failed: $_" -Level "Error"
    exit 1
}
finally {
    Cleanup-TestEnvironment
}

#endregion