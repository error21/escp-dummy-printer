# Distribution Package Generation Script
# Main script for generating end-user distribution packages

[CmdletBinding()]
param(
    # Build configuration
    [ValidateSet("Debug", "Release")]
    [string]$Configuration = "Release",

    # Output path for distribution package
    [string]$OutputPath = "./dist",

    # Clean output directory before generation
    [switch]$CleanFirst,

    # Skip MSBuild step (use existing binaries)
    [switch]$SkipBuild,

    # Skip documentation generation
    [switch]$SkipDocGeneration,

    # Skip package validation
    [switch]$SkipValidation,

    # Skip tests
    [switch]$SkipTests,

    # Configuration file path
    [string]$ConfigFile = "$PSScriptRoot/Config/package-config.yml",

    # Run in development mode (relaxed validation)
    [switch]$DevelopmentMode
)

#region Initialization

# Set error handling
$ErrorActionPreference = "Stop"

# Simple local logging function until modules are fully loaded
function Write-LocalLog {
    param([string]$Message, [string]$Level = "Info")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $color = switch ($Level) {
        "Error" { "Red" }
        "Warning" { "Yellow" }
        "Success" { "Green" }
        default { "Cyan" }
    }
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
}

# Dynamic logging function that uses Write-BuildLog if available, otherwise Write-LocalLog
function Write-Log {
    param([string]$Message, [string]$Level = "Info")
    if (Get-Command Write-BuildLog -ErrorAction SilentlyContinue) {
        Write-BuildLog $Message -Level $Level
    } else {
        Write-LocalLog $Message -Level $Level
    }
}

# Import required modules
try {
    $commonModulePath = Join-Path $PSScriptRoot "Modules/Common.psm1"
    Write-Host "Importing Common module from: $commonModulePath" -ForegroundColor Cyan

    if (-not (Test-Path $commonModulePath)) {
        throw "Common module not found at: $commonModulePath"
    }

    Import-Module $commonModulePath -Force -Verbose
    Write-Host "Common module imported successfully" -ForegroundColor Green

    # List available functions
    $availableFunctions = Get-Command -Module Common
    Write-Host "Available functions: $($availableFunctions.Name -join ', ')" -ForegroundColor Yellow

    # Set up global error handling
    if (Get-Command Set-GlobalErrorHandler -ErrorAction SilentlyContinue) {
        Set-GlobalErrorHandler
        Write-Host "Global error handler set" -ForegroundColor Green
    } else {
        Write-Host "Set-GlobalErrorHandler not found!" -ForegroundColor Red
    }

    # Import other modules
    Import-Module (Join-Path $PSScriptRoot "Modules/FileCollector.psm1") -Force
    if (-not $SkipDocGeneration) {
        Import-Module (Join-Path $PSScriptRoot "Modules/DocumentGenerator.psm1") -Force
    }
    Import-Module (Join-Path $PSScriptRoot "Modules/PackageValidator.psm1") -Force
    Import-Module (Join-Path $PSScriptRoot "Modules/ScriptGenerator.psm1") -Force

    Write-Host "All modules imported successfully" -ForegroundColor Green
}
catch {
    Write-Error "Failed to import required modules: $_"
    exit 1
}

# Set log level
if ($Verbose -and (Get-Command Set-LogLevel -ErrorAction SilentlyContinue)) {
    Set-LogLevel -Level "Debug"
} elseif ($Verbose) {
    Write-LocalLog "Verbose mode enabled (Set-LogLevel not available)" -Level "Info"
}

# Test if Write-Log is now available, otherwise use local logging
if (Get-Command Write-Log -ErrorAction SilentlyContinue) {
    Write-Log "Starting distribution package generation" -Level "Info"
    Write-Log "Script version: 1.0.0" -Level "Info"
    Write-Log "PowerShell version: $($PSVersionTable.PSVersion)" -Level "Debug"
} else {
    Write-LocalLog "Starting distribution package generation" -Level "Info"
    Write-LocalLog "Script version: 1.0.0" -Level "Info"
    Write-LocalLog "PowerShell version: $($PSVersionTable.PSVersion)" -Level "Info"
    Write-LocalLog "Using local logging - Write-Log not available" -Level "Warning"
}

#endregion

#region Configuration Loading

function Get-PackageConfiguration {
    param(
        [string]$ConfigPath,
        [string]$Configuration,
        [string]$OutputPath,
        [bool]$DevelopmentMode
    )

    Write-Log "Loading configuration from: $ConfigPath" -Level "Debug"

    if (-not (Test-Path $ConfigPath)) {
        Write-Log "Configuration file not found, using defaults" -Level "Warning"
        return Get-DefaultConfiguration
    }

    try {
        $configContent = Get-Content $ConfigPath -Raw
        $config = ConvertTo-HashtableFromYaml -YamlContent $configContent

        # Apply parameter overrides
        if ($Configuration) { $config.build.configuration = $Configuration }
        if ($OutputPath) { $config.output.dist_path = $OutputPath }
        if ($DevelopmentMode) { $config.environment.development_mode = $true }

        # Apply environment variable overrides
        if ($env:PACKAGE_OUTPUT_PATH) { $config.output.dist_path = $env:PACKAGE_OUTPUT_PATH }
        if ($env:PACKAGE_BUILD_CONFIG) { $config.build.configuration = $env:PACKAGE_BUILD_CONFIG }
        if ($env:PACKAGE_LOG_LEVEL) { $config.logging.level = $env:PACKAGE_LOG_LEVEL }
        if ($env:PACKAGE_SKIP_TESTS) { $config.build.skip_tests = [bool]::Parse($env:PACKAGE_SKIP_TESTS) }
        if ($env:PACKAGE_CLEAN_OUTPUT) { $config.output.clean_output = [bool]::Parse($env:PACKAGE_CLEAN_OUTPUT) }
        if ($env:PACKAGE_MAX_SIZE_MB) { $config.validation.max_size_mb = [int]$env:PACKAGE_MAX_SIZE_MB }

        Write-Log "Configuration loaded successfully" -Level "Success"
        return $config
    }
    catch {
        Write-Log "Failed to load configuration: $_" -Level "Error"
        throw "Configuration loading failed"
    }
}

function Get-DefaultConfiguration {
    return @{
        package = @{
            name = "ESC-POS-Dummy-Printer"
            version = "1.0.0"
            description = "Virtual printer for ESC/POS development"
        }
        build = @{
            configuration = "Release"
            solution_path = "EscPosDummyPrinter.sln"
            msbuild_path = "/mnt/c/Program Files/Microsoft Visual Studio/2022/Preview/MSBuild/Current/Bin/amd64/MSBuild.exe"
        }
        output = @{
            dist_path = "./dist"
            clean_output = $true
        }
        validation = @{
            max_size_mb = 20
            auto_validate = $true
        }
        documentation = @{
            auto_generate = $true
        }
        logging = @{
            level = "Info"
        }
    }
}

#endregion

#region Build Functions

function Invoke-MSBuild {
    param(
        [hashtable]$Config
    )

    Write-Log "Starting MSBuild process" -Level "Info"

    $msbuildPath = $Config.build.msbuild_path
    $solutionPath = $Config.build.solution_path
    $configuration = $Config.build.configuration

    # Validate MSBuild path
    Test-FilePath -Path $msbuildPath -Description "MSBuild executable"

    # Validate solution path
    Test-FilePath -Path $solutionPath -Description "Solution file"

    # Prepare build arguments
    $buildArgs = @(
        $solutionPath,
        "/p:Configuration=$configuration",
        "/p:Platform=`"Any CPU`"",
        "/restore",
        "/verbosity:$($Config.build.verbosity -or 'minimal')"
    )

    if ($Config.build.parallel_build) {
        $buildArgs += "/maxcpucount"
    }

    Write-Log "MSBuild command: $msbuildPath $($buildArgs -join ' ')" -Level "Debug"

    try {
        $result = & $msbuildPath $buildArgs 2>&1

        if ($LASTEXITCODE -ne 0) {
            Write-Log "MSBuild output: $result" -Level "Error"
            throw "MSBuild failed with exit code: $LASTEXITCODE"
        }

        Write-Log "MSBuild completed successfully" -Level "Success"
        Write-Log "Build output: $result" -Level "Debug"
    }
    catch {
        Write-Log "MSBuild execution failed: $_" -Level "Error"
        throw
    }
}

#endregion

#region Main Execution

try {
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

    # Load configuration
    $config = Get-PackageConfiguration -ConfigPath $ConfigFile -Configuration $Configuration -OutputPath $OutputPath -DevelopmentMode $DevelopmentMode

    # Set log level from configuration
    if ($config.logging.level -and (Get-Command Set-LogLevel -ErrorAction SilentlyContinue)) {
        Set-LogLevel -Level $config.logging.level
    } elseif ($config.logging.level) {
        Write-Log "Log level configured: $($config.logging.level) (Set-LogLevel not available)" -Level "Info"
    }

    Write-Log "Package: $($config.package.name) v$($config.package.version)" -Level "Info"
    Write-Log "Configuration: $($config.build.configuration)" -Level "Info"
    Write-Log "Output path: $($config.output.dist_path)" -Level "Info"

    # Clean output directory if requested
    if ($CleanFirst -or $config.output.clean_output) {
        if (Test-Path $config.output.dist_path) {
            Write-Log "Cleaning output directory: $($config.output.dist_path)" -Level "Info"
            Remove-Item $config.output.dist_path -Recurse -Force
        }
    }

    # Phase 1: Build
    if (-not $SkipBuild) {
        Write-Log "=== Phase 1: Building Solution ===" -Level "Info"
        Invoke-MSBuild -Config $config
    } else {
        Write-Log "=== Phase 1: Build Skipped ===" -Level "Warning"
    }

    # Phase 2: File Collection
    Write-Log "=== Phase 2: Collecting Files ===" -Level "Info"
    $fileResult = Invoke-EnhancedFileCollection -Config $config -OutputPath $config.output.dist_path -SourceBasePath "." -ValidateAfterCollection
    Write-Log "Collected $($fileResult.FilesProcessed) files ($($fileResult.FilesTransformed) transformed), total size: $(Get-FileSize -Path $config.output.dist_path)" -Level "Success"

    # Phase 2.5: Script Generation
    Write-Log "=== Phase 2.5: Generating Distribution Scripts ===" -Level "Info"
    $scriptResult = Invoke-ScriptGeneration -Config $config -OutputPath $config.output.dist_path -SourceBasePath "." -GenerateAll
    Write-Log "Generated $($scriptResult.ScriptsGenerated) scripts and $($scriptResult.DocumentsGenerated) documents" -Level "Success"

    # Phase 3: Documentation Generation
    if (-not $SkipDocGeneration -and $config.documentation.auto_generate) {
        Write-Log "=== Phase 3: Generating Documentation ===" -Level "Info"

        $projectInfo = @{
            Name = $config.package.name
            Version = $config.package.version
            Description = $config.package.description
        }

        $buildInfo = @{
            Date = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
            Configuration = $config.build.configuration
            PackageSize = Get-FileSize -Path $config.output.dist_path
            FileCount = (Get-ChildItem $config.output.dist_path -Recurse -File).Count
        }

        $docResult = New-DistributionDocuments -OutputPath $config.output.dist_path -ProjectInfo $projectInfo -BuildInfo $buildInfo
        Write-Log "Generated $($docResult.DocumentsGenerated) documentation files" -Level "Success"
    } else {
        Write-Log "=== Phase 3: Documentation Generation Skipped ===" -Level "Warning"
    }

    # Phase 4: Package Validation
    if (-not $SkipValidation -and $config.validation.auto_validate) {
        Write-Log "=== Phase 4: Package Validation ===" -Level "Info"

        $validationResult = Invoke-PackageValidation -PackagePath $config.output.dist_path -Config $config -GenerateReport:$config.validation.generate_report

        Write-Log "Validation completed: $($validationResult.TestsPassed)/$($validationResult.TestsRun) tests passed" -Level "Success"

        if ($validationResult.TestsFailed -gt 0 -and $config.validation.fail_on_validation_error) {
            throw "Package validation failed with $($validationResult.TestsFailed) errors"
        }
    } else {
        Write-Log "=== Phase 4: Package Validation Skipped ===" -Level "Warning"
    }

    # Phase 5: Archive Creation (if enabled)
    if ($config.output.create_archive) {
        Write-Log "=== Phase 5: Creating Archive ===" -Level "Info"
        # Archive creation logic would go here
        Write-Log "Archive creation not yet implemented" -Level "Warning"
    }

    $stopwatch.Stop()
    $elapsed = $stopwatch.Elapsed

    Write-Log "=== Build Completed Successfully ===" -Level "Success"
    Write-Log "Total time: $($elapsed.ToString('mm\:ss'))" -Level "Info"
    Write-Log "Output location: $($config.output.dist_path)" -Level "Info"
    Write-Log "Package size: $(Get-FileSize -Path $config.output.dist_path)" -Level "Info"

    # Display final summary
    Write-Host ""
    Write-Host "🎉 Distribution package created successfully!" -ForegroundColor Green
    Write-Host "📁 Location: $($config.output.dist_path)" -ForegroundColor Cyan
    Write-Host "📊 Size: $(Get-FileSize -Path $config.output.dist_path)" -ForegroundColor Cyan
    Write-Host "⏱️  Time: $($elapsed.ToString('mm\:ss'))" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Next steps:" -ForegroundColor Yellow
    Write-Host "1. Test the package on a clean system" -ForegroundColor White
    Write-Host "2. Distribute the contents of the dist/ folder" -ForegroundColor White
    Write-Host "3. End users should follow the README.md instructions" -ForegroundColor White

    exit 0
}
catch {
    $stopwatch.Stop()
    Write-Log "Build failed after $($stopwatch.Elapsed.ToString('mm\:ss')): $_" -Level "Error"
    Write-Host ""
    Write-Host "❌ Distribution package generation failed!" -ForegroundColor Red
    Write-Host "💡 Check the build log for details: $($PSScriptRoot)/build.log" -ForegroundColor Yellow
    Write-Host "🔧 Common issues:" -ForegroundColor Yellow
    Write-Host "   - MSBuild not found or wrong path" -ForegroundColor White
    Write-Host "   - Solution build failed" -ForegroundColor White
    Write-Host "   - Insufficient disk space" -ForegroundColor White
    Write-Host "   - File permission issues" -ForegroundColor White

    exit 1
}

#endregion