# Build Orchestrator Module
# Handles MSBuild integration and overall build process control

[CmdletBinding()]
param()

# Import common utilities
Import-Module "$PSScriptRoot\Common.psm1" -Force

#region Build Orchestrator Functions

function Invoke-BuildOrchestration {
    <#
    .SYNOPSIS
    Orchestrates the complete build process

    .PARAMETER Config
    Configuration hashtable containing build settings

    .PARAMETER SkipBuild
    Skip the actual MSBuild step

    .PARAMETER SkipTests
    Skip running tests after build
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config,

        [switch]$SkipBuild,

        [switch]$SkipTests
    )

    Write-BuildLog "Starting build orchestration" -Level "Info"

    $buildResult = @{
        Success = $false
        BuildTime = [TimeSpan]::Zero
        TestResults = $null
        OutputPath = ""
        Errors = @()
    }

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

    try {
        # Phase 1: Pre-build validation
        Write-BuildLog "=== Pre-Build Validation ===" -Level "Info"
        Invoke-PreBuildValidation -Config $Config

        # Phase 2: MSBuild execution
        if (-not $SkipBuild) {
            Write-BuildLog "=== MSBuild Execution ===" -Level "Info"
            $buildOutput = Invoke-MSBuildExecution -Config $Config
            $buildResult.OutputPath = $buildOutput.OutputPath
        } else {
            Write-BuildLog "=== MSBuild Skipped ===" -Level "Warning"
            $buildResult.OutputPath = Get-DefaultOutputPath -Config $Config
        }

        # Phase 3: Post-build validation
        Write-BuildLog "=== Post-Build Validation ===" -Level "Info"
        Invoke-PostBuildValidation -Config $Config -OutputPath $buildResult.OutputPath

        # Phase 4: Dependency collection
        Write-BuildLog "=== Dependency Collection ===" -Level "Info"
        $dependencies = Get-BuildDependencies -Config $Config -OutputPath $buildResult.OutputPath
        Write-BuildLog "Collected $($dependencies.Count) dependencies" -Level "Success"

        # Phase 5: Test execution (if not skipped)
        if (-not $SkipTests -and -not $Config.build.skip_tests) {
            Write-BuildLog "=== Test Execution ===" -Level "Info"
            $buildResult.TestResults = Invoke-BuildTests -Config $Config -OutputPath $buildResult.OutputPath
        } else {
            Write-BuildLog "=== Tests Skipped ===" -Level "Warning"
        }

        $stopwatch.Stop()
        $buildResult.BuildTime = $stopwatch.Elapsed
        $buildResult.Success = $true

        Write-BuildLog "Build orchestration completed successfully in $($buildResult.BuildTime.ToString('mm\:ss'))" -Level "Success"
        return $buildResult
    }
    catch {
        $stopwatch.Stop()
        $buildResult.BuildTime = $stopwatch.Elapsed
        $buildResult.Errors += $_.Exception.Message
        Write-BuildLog "Build orchestration failed: $_" -Level "Error"
        throw
    }
}

#endregion

#region Pre-Build Validation

function Invoke-PreBuildValidation {
    <#
    .SYNOPSIS
    Validates the build environment before starting
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config
    )

    Write-BuildLog "Validating build environment" -Level "Info"

    # Validate MSBuild path
    $msbuildPath = $Config.build.msbuild_path
    if (-not $msbuildPath) {
        throw "MSBuild path not specified in configuration"
    }

    Test-FilePath -Path $msbuildPath -Description "MSBuild executable"

    # Test MSBuild version
    try {
        $versionOutput = & $msbuildPath /version /nologo 2>&1
        $versionLine = $versionOutput | Where-Object { $_ -match "^\d+\.\d+" } | Select-Object -First 1
        Write-BuildLog "MSBuild version: $versionLine" -Level "Info"
    }
    catch {
        Write-BuildLog "Could not determine MSBuild version: $_" -Level "Warning"
    }

    # Validate solution file
    $solutionPath = $Config.build.solution_path
    if (-not $solutionPath) {
        throw "Solution path not specified in configuration"
    }

    Test-FilePath -Path $solutionPath -Description "Solution file"

    # Check solution file format
    $solutionContent = Get-Content $solutionPath -TotalCount 10
    if ($solutionContent[0] -notlike "Microsoft Visual Studio Solution File*") {
        Write-BuildLog "Warning: Solution file format may be invalid" -Level "Warning"
    }

    # Validate .NET Framework version
    $targetFramework = Get-TargetFrameworkFromSolution -SolutionPath $solutionPath
    Write-BuildLog "Target framework: $targetFramework" -Level "Info"

    # Check disk space
    $outputPath = $Config.output.dist_path
    $availableSpace = Get-AvailableDiskSpace -Path $outputPath
    $requiredSpace = 100MB  # Minimum required space

    if ($availableSpace -lt $requiredSpace) {
        throw "Insufficient disk space. Available: $(Get-FileSize -Path $availableSpace), Required: $(Get-FileSize -Path $requiredSpace)"
    }

    Write-BuildLog "Pre-build validation completed successfully" -Level "Success"
}

function Get-TargetFrameworkFromSolution {
    <#
    .SYNOPSIS
    Extracts target framework information from solution
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$SolutionPath
    )

    $solutionDir = Split-Path $SolutionPath -Parent
    $projectFiles = Get-ChildItem "$solutionDir\**\*.csproj" -Recurse

    foreach ($projectFile in $projectFiles | Select-Object -First 1) {
        try {
            $projectContent = Get-Content $projectFile.FullName -Raw
            if ($projectContent -match '<TargetFramework[^>]*>([^<]+)</TargetFramework[^>]*>') {
                return $matches[1]
            }
            if ($projectContent -match '<TargetFrameworkVersion[^>]*>([^<]+)</TargetFrameworkVersion[^>]*>') {
                return $matches[1]
            }
        }
        catch {
            continue
        }
    }

    return "Unknown"
}

function Get-AvailableDiskSpace {
    <#
    .SYNOPSIS
    Gets available disk space for a given path
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    try {
        $drive = [System.IO.Path]::GetPathRoot((Resolve-Path $Path -ErrorAction SilentlyContinue))
        if (-not $drive) {
            $drive = [System.IO.Path]::GetPathRoot((Split-Path $Path -Parent))
        }

        $driveInfo = Get-WmiObject -Class Win32_LogicalDisk | Where-Object { $_.DeviceID -eq $drive.TrimEnd('\') }
        if ($driveInfo) {
            return [long]$driveInfo.FreeSpace
        }
    }
    catch {
        Write-BuildLog "Could not determine available disk space: $_" -Level "Warning"
    }

    return [long]::MaxValue  # Return max value if we can't determine space
}

#endregion

#region MSBuild Execution

function Invoke-MSBuildExecution {
    <#
    .SYNOPSIS
    Executes MSBuild with proper configuration
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config
    )

    $msbuildPath = $Config.build.msbuild_path
    $solutionPath = $Config.build.solution_path
    $configuration = $Config.build.configuration
    $platform = $Config.build.platform -or "Any CPU"

    Write-BuildLog "Starting MSBuild execution" -Level "Info"
    Write-BuildLog "Solution: $solutionPath" -Level "Debug"
    Write-BuildLog "Configuration: $configuration" -Level "Debug"
    Write-BuildLog "Platform: $platform" -Level "Debug"

    # Prepare build arguments
    $buildArgs = @(
        "`"$solutionPath`"",
        "/p:Configuration=$configuration",
        "/p:Platform=`"$platform`"",
        "/restore",
        "/verbosity:$($Config.build.verbosity -or 'minimal')"
    )

    # Add parallel build if enabled
    if ($Config.build.parallel_build) {
        $maxCpuCount = $Config.performance.max_threads -or [Environment]::ProcessorCount
        $buildArgs += "/maxcpucount:$maxCpuCount"
    }

    # Add additional MSBuild properties
    if ($Config.build.additional_properties) {
        foreach ($prop in $Config.build.additional_properties.GetEnumerator()) {
            $buildArgs += "/p:$($prop.Key)=$($prop.Value)"
        }
    }

    # Build command for logging
    $buildCommand = "$msbuildPath $($buildArgs -join ' ')"
    Write-BuildLog "MSBuild command: $buildCommand" -Level "Debug"

    # Execute MSBuild with timeout
    $timeout = $Config.build.timeout_minutes -or 10
    $timeoutMs = $timeout * 60 * 1000

    try {
        $process = Start-Process -FilePath $msbuildPath -ArgumentList $buildArgs -NoNewWindow -PassThru -RedirectStandardOutput -RedirectStandardError

        $outputBuilder = New-Object System.Text.StringBuilder
        $errorBuilder = New-Object System.Text.StringBuilder

        # Start reading output asynchronously
        $outputAction = {
            while (-not $process.StandardOutput.EndOfStream) {
                $line = $process.StandardOutput.ReadLine()
                [void]$outputBuilder.AppendLine($line)
                Write-BuildLog "MSBuild: $line" -Level "Debug"
            }
        }

        $errorAction = {
            while (-not $process.StandardError.EndOfStream) {
                $line = $process.StandardError.ReadLine()
                [void]$errorBuilder.AppendLine($line)
                Write-BuildLog "MSBuild Error: $line" -Level "Warning"
            }
        }

        $outputJob = Start-Job -ScriptBlock $outputAction
        $errorJob = Start-Job -ScriptBlock $errorAction

        # Wait for process completion or timeout
        if (-not $process.WaitForExit($timeoutMs)) {
            $process.Kill()
            throw "MSBuild timed out after $timeout minutes"
        }

        # Clean up jobs
        Stop-Job $outputJob, $errorJob -ErrorAction SilentlyContinue
        Remove-Job $outputJob, $errorJob -ErrorAction SilentlyContinue

        # Check exit code
        if ($process.ExitCode -ne 0) {
            $errorOutput = $errorBuilder.ToString()
            Write-BuildLog "MSBuild failed with exit code: $($process.ExitCode)" -Level "Error"
            Write-BuildLog "MSBuild errors: $errorOutput" -Level "Error"
            throw "MSBuild failed with exit code: $($process.ExitCode)"
        }

        $output = $outputBuilder.ToString()
        Write-BuildLog "MSBuild completed successfully" -Level "Success"

        # Parse output to find build output path
        $outputPath = Get-BuildOutputPath -Config $Config -MSBuildOutput $output

        return @{
            Success = $true
            OutputPath = $outputPath
            ExitCode = $process.ExitCode
            Output = $output
            BuildTime = $process.ExitTime - $process.StartTime
        }
    }
    catch {
        Write-BuildLog "MSBuild execution failed: $_" -Level "Error"
        throw
    }
}

function Get-BuildOutputPath {
    <#
    .SYNOPSIS
    Determines the build output path from configuration and MSBuild output
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config,

        [string]$MSBuildOutput = ""
    )

    $configuration = $Config.build.configuration
    $solutionDir = Split-Path $Config.build.solution_path -Parent

    # Try to find main project output
    $possiblePaths = @(
        Join-Path $solutionDir "src\bin\$configuration"
        Join-Path $solutionDir "bin\$configuration"
        Join-Path $solutionDir "*\bin\$configuration"
    )

    foreach ($path in $possiblePaths) {
        $resolvedPaths = Resolve-Path $path -ErrorAction SilentlyContinue
        if ($resolvedPaths) {
            $targetPath = $resolvedPaths | Where-Object {
                Test-Path (Join-Path $_ "EscPosDummyPrinter.exe")
            } | Select-Object -First 1

            if ($targetPath) {
                Write-BuildLog "Found build output: $targetPath" -Level "Success"
                return $targetPath.Path
            }
        }
    }

    # Fallback to default
    $defaultPath = Join-Path $solutionDir "src\bin\$configuration"
    Write-BuildLog "Using default build output path: $defaultPath" -Level "Warning"
    return $defaultPath
}

function Get-DefaultOutputPath {
    <#
    .SYNOPSIS
    Gets default output path when build is skipped
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config
    )

    $configuration = $Config.build.configuration
    $solutionDir = Split-Path $Config.build.solution_path -Parent
    return Join-Path $solutionDir "src\bin\$configuration"
}

#endregion

#region Post-Build Validation

function Invoke-PostBuildValidation {
    <#
    .SYNOPSIS
    Validates build output after MSBuild completion
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath
    )

    Write-BuildLog "Validating build output" -Level "Info"

    # Check if output directory exists
    if (-not (Test-Path $OutputPath)) {
        throw "Build output directory not found: $OutputPath"
    }

    # Check for main executable
    $mainExe = Join-Path $OutputPath "EscPosDummyPrinter.exe"
    if (-not (Test-Path $mainExe)) {
        throw "Main executable not found: $mainExe"
    }

    # Verify executable is not corrupted
    try {
        $fileInfo = Get-Item $mainExe
        if ($fileInfo.Length -eq 0) {
            throw "Main executable is empty: $mainExe"
        }

        # Try to get file version info
        $versionInfo = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($mainExe)
        Write-BuildLog "Executable version: $($versionInfo.FileVersion)" -Level "Info"
    }
    catch {
        Write-BuildLog "Could not validate executable: $_" -Level "Warning"
    }

    # Check for required dependencies
    $requiredDeps = $Config.files.required_dependencies -or @()
    foreach ($dep in $requiredDeps) {
        $depPath = Join-Path $OutputPath $dep
        if (-not (Test-Path $depPath)) {
            Write-BuildLog "Warning: Required dependency not found: $dep" -Level "Warning"
        } else {
            Write-BuildLog "Found dependency: $dep" -Level "Debug"
        }
    }

    # Check for configuration files
    $configFiles = @("App.config", "*.dll.config")
    foreach ($configPattern in $configFiles) {
        $configs = Get-ChildItem $OutputPath -Filter $configPattern -ErrorAction SilentlyContinue
        if ($configs) {
            Write-BuildLog "Found configuration files: $($configs.Count)" -Level "Debug"
        }
    }

    Write-BuildLog "Post-build validation completed successfully" -Level "Success"
}

#endregion

#region Dependency Collection

function Get-BuildDependencies {
    <#
    .SYNOPSIS
    Collects build dependencies and validates them
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath
    )

    Write-BuildLog "Collecting build dependencies" -Level "Info"

    $dependencies = @()

    # Collect DLL files
    $dllFiles = Get-ChildItem $OutputPath -Filter "*.dll" -File
    foreach ($dll in $dllFiles) {
        # Skip test assemblies and system assemblies
        if ($dll.Name -like "*Test*" -or $dll.Name -like "System.*" -or $dll.Name -like "Microsoft.*") {
            continue
        }

        $dependencies += @{
            Name = $dll.Name
            Path = $dll.FullName
            Size = $dll.Length
            Type = "Assembly"
            Version = try { [System.Reflection.AssemblyName]::GetAssemblyName($dll.FullName).Version.ToString() } catch { "Unknown" }
        }
    }

    # Collect known NuGet dependencies
    $nugetDeps = $Config.files.required_dependencies -or @()
    foreach ($nugetDep in $nugetDeps) {
        $depPath = Join-Path $OutputPath $nugetDep
        if (Test-Path $depPath) {
            $depFile = Get-Item $depPath
            $dependencies += @{
                Name = $depFile.Name
                Path = $depFile.FullName
                Size = $depFile.Length
                Type = "NuGet"
                Version = try { [System.Reflection.AssemblyName]::GetAssemblyName($depFile.FullName).Version.ToString() } catch { "Unknown" }
            }
        }
    }

    # Collect configuration dependencies
    $configFiles = Get-ChildItem $OutputPath -Filter "*.config" -File
    foreach ($config in $configFiles) {
        $dependencies += @{
            Name = $config.Name
            Path = $config.FullName
            Size = $config.Length
            Type = "Configuration"
            Version = "N/A"
        }
    }

    Write-BuildLog "Collected $($dependencies.Count) dependencies" -Level "Success"

    # Log dependency summary
    $depsByType = $dependencies | Group-Object Type
    foreach ($group in $depsByType) {
        Write-BuildLog "  $($group.Name): $($group.Count) files" -Level "Info"
    }

    return $dependencies
}

#endregion

#region Test Execution

function Invoke-BuildTests {
    <#
    .SYNOPSIS
    Executes tests after successful build
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath
    )

    Write-BuildLog "Executing build tests" -Level "Info"

    $testResults = @{
        TestsRun = 0
        TestsPassed = 0
        TestsFailed = 0
        TestsSkipped = 0
        Duration = [TimeSpan]::Zero
        Results = @()
    }

    try {
        # Look for test assemblies
        $testAssemblies = Get-ChildItem "$OutputPath\..\..\..\tests\bin\*" -Filter "*Test*.dll" -Recurse -ErrorAction SilentlyContinue

        if ($testAssemblies.Count -eq 0) {
            Write-BuildLog "No test assemblies found, skipping tests" -Level "Warning"
            return $testResults
        }

        Write-BuildLog "Found $($testAssemblies.Count) test assemblies" -Level "Info"

        # Try to find MSTest or VSTest runner
        $testRunner = Get-TestRunner -Config $Config

        if (-not $testRunner) {
            Write-BuildLog "No test runner found, skipping tests" -Level "Warning"
            return $testResults
        }

        Write-BuildLog "Using test runner: $testRunner" -Level "Info"

        foreach ($testAssembly in $testAssemblies) {
            Write-BuildLog "Running tests in: $($testAssembly.Name)" -Level "Info"

            try {
                $testResult = Invoke-TestAssembly -TestRunner $testRunner -AssemblyPath $testAssembly.FullName
                $testResults.TestsRun += $testResult.TestsRun
                $testResults.TestsPassed += $testResult.TestsPassed
                $testResults.TestsFailed += $testResult.TestsFailed
                $testResults.TestsSkipped += $testResult.TestsSkipped
                $testResults.Duration = $testResults.Duration.Add($testResult.Duration)
                $testResults.Results += $testResult.Results
            }
            catch {
                Write-BuildLog "Failed to run tests in $($testAssembly.Name): $_" -Level "Error"
                $testResults.TestsFailed++
            }
        }

        if ($testResults.TestsFailed -gt 0) {
            Write-BuildLog "Tests completed with failures: $($testResults.TestsFailed) failed, $($testResults.TestsPassed) passed" -Level "Warning"
        } else {
            Write-BuildLog "All tests passed: $($testResults.TestsPassed) passed" -Level "Success"
        }

        return $testResults
    }
    catch {
        Write-BuildLog "Test execution failed: $_" -Level "Error"
        throw
    }
}

function Get-TestRunner {
    <#
    .SYNOPSIS
    Finds an appropriate test runner
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config
    )

    # Check for VSTest
    $vstestPaths = @(
        "/mnt/c/Program Files/Microsoft Visual Studio/2022/Enterprise/Common7/IDE/CommonExtensions/Microsoft/TestWindow/vstest.console.exe",
        "/mnt/c/Program Files/Microsoft Visual Studio/2022/Preview/Common7/IDE/CommonExtensions/Microsoft/TestWindow/vstest.console.exe",
        "/mnt/c/Program Files (x86)/Microsoft Visual Studio/2019/Enterprise/Common7/IDE/CommonExtensions/Microsoft/TestWindow/vstest.console.exe"
    )

    foreach ($vstestPath in $vstestPaths) {
        if (Test-Path $vstestPath) {
            return $vstestPath
        }
    }

    # Check for MSTest
    $mstestPaths = @(
        "/mnt/c/Program Files/Microsoft Visual Studio/2022/Enterprise/Common7/IDE/MSTest.exe",
        "/mnt/c/Program Files/Microsoft Visual Studio/2022/Preview/Common7/IDE/MSTest.exe"
    )

    foreach ($mstestPath in $mstestPaths) {
        if (Test-Path $mstestPath) {
            return $mstestPath
        }
    }

    return $null
}

function Invoke-TestAssembly {
    <#
    .SYNOPSIS
    Executes tests in a single assembly
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$TestRunner,

        [Parameter(Mandatory = $true)]
        [string]$AssemblyPath
    )

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

    try {
        if ($TestRunner -like "*vstest*") {
            $args = @($AssemblyPath, "--Logger:Console")
        } else {
            $args = @("/testcontainer:$AssemblyPath")
        }

        $result = & $TestRunner $args 2>&1
        $stopwatch.Stop()

        # Parse test results (simplified)
        $testCount = if ($result -match "Total tests: (\d+)") { [int]$matches[1] } else { 1 }
        $passedCount = if ($result -match "Passed: (\d+)") { [int]$matches[1] } else { $testCount }
        $failedCount = $testCount - $passedCount

        return @{
            TestsRun = $testCount
            TestsPassed = $passedCount
            TestsFailed = $failedCount
            TestsSkipped = 0
            Duration = $stopwatch.Elapsed
            Results = @($result)
        }
    }
    catch {
        $stopwatch.Stop()
        throw "Test execution failed: $_"
    }
}

#endregion

# Export public functions
Export-ModuleMember -Function @(
    'Invoke-BuildOrchestration',
    'Invoke-PreBuildValidation',
    'Invoke-MSBuildExecution',
    'Invoke-PostBuildValidation',
    'Get-BuildDependencies',
    'Invoke-BuildTests'
)