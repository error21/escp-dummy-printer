# File Collector Module
# Handles file collection, transformation, and distribution package assembly

[CmdletBinding()]
param()

# Import common utilities
Import-Module "$PSScriptRoot\Common.psm1" -Force

#region Core File Collection Functions

function Invoke-FileCollection {
    <#
    .SYNOPSIS
    Collects files based on configuration and copies them to distribution package

    .PARAMETER Config
    Configuration hashtable containing file mapping rules

    .PARAMETER OutputPath
    Path to the distribution package output directory

    .PARAMETER SourceBasePath
    Base path for resolving relative source paths
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [string]$SourceBasePath = "."
    )

    Write-BuildLog "Starting file collection process" -Level "Info"

    # Ensure output directory exists
    Test-DirectoryPath -Path $OutputPath -CreateIfMissing -Description "Output directory"

    $collectedFiles = @()
    $totalBytes = 0

    try {
        # Collect files based on include patterns
        if ($Config.files -and $Config.files.include_patterns) {
            foreach ($pattern in $Config.files.include_patterns) {
                Write-BuildLog "Collecting files matching pattern: $pattern" -Level "Debug"

                $resolvedPattern = if ([System.IO.Path]::IsPathRooted($pattern)) {
                    $pattern
                } else {
                    Join-Path $SourceBasePath $pattern
                }

                $files = Get-ChildItem -Path $resolvedPattern -Recurse -File -ErrorAction SilentlyContinue

                if ($files) {
                    # Apply exclude patterns
                    $filteredFiles = $files
                    if ($Config.files.exclude_patterns) {
                        $filteredFiles = $files | Where-Object {
                            $fileName = $_.Name
                            $exclude = $false
                            foreach ($excludePattern in $Config.files.exclude_patterns) {
                                if ($fileName -like $excludePattern) {
                                    $exclude = $true
                                    break
                                }
                            }
                            return -not $exclude
                        }
                    }

                    $collectedFiles += $filteredFiles
                    $totalBytes += ($filteredFiles | Measure-Object -Property Length -Sum).Sum
                    Write-BuildLog "Found $($filteredFiles.Count) files matching pattern: $pattern" -Level "Info"
                } else {
                    Write-BuildLog "No files found matching pattern: $pattern" -Level "Warning"
                }
            }
        }

        Write-BuildLog "Total files collected: $($collectedFiles.Count)" -Level "Info"
        Write-BuildLog "Total size: $(Get-FileSize -Path $collectedFiles[0].Directory.FullName)" -Level "Info"

        # Process and copy files
        $processedCount = 0
        foreach ($file in $collectedFiles) {
            $destinationPath = Get-DestinationPath -SourceFile $file -OutputPath $OutputPath -SourceBasePath $SourceBasePath
            Invoke-FileTransformation -SourceFile $file -DestinationPath $destinationPath -Config $Config

            $processedCount++
            if ($processedCount % 10 -eq 0) {
                Write-BuildLog "Processed $processedCount/$($collectedFiles.Count) files" -Level "Debug"
            }
        }

        Write-BuildLog "File collection completed successfully" -Level "Success"
        return @{
            FilesProcessed = $collectedFiles.Count
            TotalSize = $totalBytes
            OutputPath = $OutputPath
        }
    }
    catch {
        Write-BuildLog "File collection failed: $_" -Level "Error"
        throw
    }
}

function Get-DestinationPath {
    <#
    .SYNOPSIS
    Determines the destination path for a source file in the distribution package
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [System.IO.FileInfo]$SourceFile,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [string]$SourceBasePath = "."
    )

    $relativePath = [System.IO.Path]::GetRelativePath($SourceBasePath, $SourceFile.FullName)

    # Map to distribution structure
    if ($relativePath.StartsWith("src\bin\Release") -or $relativePath.StartsWith("src/bin/Release")) {
        $subPath = $relativePath.Substring("src/bin/Release".Length).TrimStart('\', '/')
        return Join-Path $OutputPath "bin" $subPath
    }
    elseif ($SourceFile.Extension -eq ".ps1" -or $SourceFile.Extension -eq ".bat") {
        return Join-Path $OutputPath "scripts" $SourceFile.Name
    }
    elseif ($SourceFile.Name -eq "config.yml") {
        return Join-Path $OutputPath "bin" $SourceFile.Name
    }
    elseif ($SourceFile.Name -eq "App.config") {
        return Join-Path $OutputPath "bin" $SourceFile.Name
    }
    else {
        # Default: preserve relative structure
        return Join-Path $OutputPath $relativePath
    }
}

function Invoke-FileTransformation {
    <#
    .SYNOPSIS
    Transforms and copies a file to its destination
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [System.IO.FileInfo]$SourceFile,

        [Parameter(Mandatory = $true)]
        [string]$DestinationPath,

        [hashtable]$Config
    )

    # Ensure destination directory exists
    $destinationDir = Split-Path $DestinationPath -Parent
    Test-DirectoryPath -Path $destinationDir -CreateIfMissing

    # Apply transformations based on file type
    if ($SourceFile.Extension -eq ".ps1") {
        Update-PowerShellScriptForDistribution -SourceScript $SourceFile.FullName -DestinationScript $DestinationPath -Config $Config
    }
    elseif ($SourceFile.Name -eq "config.yml") {
        Update-ConfigForDistribution -SourceConfig $SourceFile.FullName -DestinationConfig $DestinationPath -Config $Config
    }
    else {
        # Simple copy for other files
        Copy-Item -Path $SourceFile.FullName -Destination $DestinationPath -Force
        Write-BuildLog "Copied: $($SourceFile.Name) -> $(Split-Path $DestinationPath -Leaf)" -Level "Debug"
    }
}

#endregion

#region File Transformation Functions

function Update-PowerShellScriptForDistribution {
    <#
    .SYNOPSIS
    Updates PowerShell scripts for distribution package
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceScript,

        [Parameter(Mandatory = $true)]
        [string]$DestinationScript,

        [hashtable]$Config
    )

    Write-BuildLog "Transforming PowerShell script: $(Split-Path $SourceScript -Leaf)" -Level "Debug"

    $content = Get-Content $SourceScript -Raw

    # Path adjustments for distribution
    $content = $content -replace 'src[\\/]bin[\\/]Debug', '../bin'
    $content = $content -replace 'src[\\/]bin[\\/]Release', '../bin'
    $content = $content -replace '\.[\\/]src[\\/]bin[\\/]Release', './bin'

    # Improve error messages for end users
    $content = $content -replace 'EscPosDummyPrinter\.exe', 'ESC/POS Dummy Printer'

    # Add distribution header
    $header = Get-DistributionHeader -Config $Config
    $content = $header + $content

    # Validate PowerShell syntax
    try {
        $null = [System.Management.Automation.PSParser]::Tokenize($content, [ref]$null)
    }
    catch {
        Write-BuildLog "PowerShell syntax validation failed for $SourceScript : $_" -Level "Error"
        throw "Invalid PowerShell syntax after transformation"
    }

    Set-Content -Path $DestinationScript -Value $content -Encoding UTF8
    Write-BuildLog "PowerShell script transformed: $(Split-Path $DestinationScript -Leaf)" -Level "Success"
}

function Update-ConfigForDistribution {
    <#
    .SYNOPSIS
    Updates configuration files for distribution package
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceConfig,

        [Parameter(Mandatory = $true)]
        [string]$DestinationConfig,

        [hashtable]$Config
    )

    Write-BuildLog "Transforming configuration file: $(Split-Path $SourceConfig -Leaf)" -Level "Debug"

    $content = Get-Content $SourceConfig -Raw

    # Adjust paths for distribution environment
    $content = $content -replace 'C:\\out', '.\output'
    $content = $content -replace 'C:\\logs\\escpos2pdf', '.\logs'

    # Update default settings for end-user friendliness
    $content = $content -replace 'logLevel: Info', 'logLevel: Info'
    $content = $content -replace 'enableConsoleOutput: true', 'enableConsoleOutput: true'

    Set-Content -Path $DestinationConfig -Value $content -Encoding UTF8
    Write-BuildLog "Configuration file transformed: $(Split-Path $DestinationConfig -Leaf)" -Level "Success"
}

function Get-DistributionHeader {
    <#
    .SYNOPSIS
    Generates a distribution header for PowerShell scripts
    #>
    [CmdletBinding()]
    param(
        [hashtable]$Config
    )

    $packageName = if ($Config.package.name) { $Config.package.name } else { "ESC/POS Dummy Printer" }
    $version = if ($Config.package.version) { $Config.package.version } else { "1.0.0" }

    return @"
# $packageName - Distribution Version
#
# This script is part of the $packageName distribution package.
# For detailed documentation, please refer to the docs/ folder.
#
# Version: $version
# Generated on: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
#
# Original script path may have been modified for distribution.
# Please refer to the USER-MANUAL.md for usage instructions.

"@
}

#endregion

#region Dependency Collection

function Get-RuntimeDependencies {
    <#
    .SYNOPSIS
    Collects runtime dependencies for .NET applications
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$BinPath,

        [string]$MainExecutable = "EscPosDummyPrinter.exe"
    )

    Write-BuildLog "Collecting runtime dependencies from: $BinPath" -Level "Info"

    $dependencies = @()
    $mainAssemblyPath = Join-Path $BinPath $MainExecutable

    if (-not (Test-Path $mainAssemblyPath)) {
        Write-BuildLog "Main executable not found: $mainAssemblyPath" -Level "Warning"
        return $dependencies
    }

    # Collect all DLL files in the bin directory (simplified approach)
    $dllFiles = Get-ChildItem -Path $BinPath -Filter "*.dll" -File

    # Known dependencies from NuGet packages
    $knownDependencies = @(
        "PdfSharp.dll",
        "YamlDotNet.dll"
    )

    foreach ($dep in $knownDependencies) {
        $depPath = Join-Path $BinPath $dep
        if (Test-Path $depPath) {
            $dependencies += $depPath
            Write-BuildLog "Found dependency: $dep" -Level "Debug"
        } else {
            Write-BuildLog "Expected dependency not found: $dep" -Level "Warning"
        }
    }

    # Include any additional DLLs that are not system assemblies
    foreach ($dll in $dllFiles) {
        if ($dll.Name -notin $knownDependencies -and $dll.Name -notlike "System.*" -and $dll.Name -notlike "Microsoft.*") {
            $dependencies += $dll.FullName
            Write-BuildLog "Found additional dependency: $($dll.Name)" -Level "Debug"
        }
    }

    Write-BuildLog "Collected $($dependencies.Count) runtime dependencies" -Level "Info"
    return $dependencies
}

#endregion

function Invoke-EnhancedFileCollection {
    <#
    .SYNOPSIS
    Enhanced file collection with comprehensive validation and transformation

    .PARAMETER Config
    Configuration hashtable containing file collection rules

    .PARAMETER OutputPath
    Path where the distribution package will be created

    .PARAMETER SourceBasePath
    Base path for source file collection

    .PARAMETER ValidateAfterCollection
    Whether to validate collected files after collection
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [string]$SourceBasePath,

        [switch]$ValidateAfterCollection
    )

    Write-BuildLog "Starting enhanced file collection process" -Level "Info"

    $collectionResults = @{
        FilesProcessed = 0
        FilesTransformed = 0
        DirectoriesCreated = 0
        Errors = @()
        CollectedFiles = @()
        TransformedFiles = @()
    }

    try {
        # Ensure output directory exists
        if (-not (Test-Path $OutputPath)) {
            New-Item -Path $OutputPath -ItemType Directory -Force | Out-Null
            $collectionResults.DirectoriesCreated++
            Write-BuildLog "Created output directory: $OutputPath" -Level "Debug"
        }

        # Phase 1: Collect binary files
        Write-BuildLog "Phase 1: Collecting binary files" -Level "Info"
        $binaryResult = Collect-BinaryFiles -Config $Config -OutputPath $OutputPath -SourceBasePath $SourceBasePath
        $collectionResults.FilesProcessed += $binaryResult.FilesProcessed
        $collectionResults.CollectedFiles += $binaryResult.CollectedFiles

        # Phase 2: Collect and transform PowerShell scripts
        Write-BuildLog "Phase 2: Collecting and transforming PowerShell scripts" -Level "Info"
        $scriptResult = Collect-PowerShellScripts -Config $Config -OutputPath $OutputPath -SourceBasePath $SourceBasePath
        $collectionResults.FilesProcessed += $scriptResult.FilesProcessed
        $collectionResults.FilesTransformed += $scriptResult.FilesTransformed
        $collectionResults.TransformedFiles += $scriptResult.TransformedFiles

        # Phase 3: Collect and transform configuration files
        Write-BuildLog "Phase 3: Collecting and transforming configuration files" -Level "Info"
        $configResult = Collect-ConfigurationFiles -Config $Config -OutputPath $OutputPath -SourceBasePath $SourceBasePath
        $collectionResults.FilesProcessed += $configResult.FilesProcessed
        $collectionResults.FilesTransformed += $configResult.FilesTransformed
        $collectionResults.TransformedFiles += $configResult.TransformedFiles

        # Phase 4: Collect runtime dependencies
        Write-BuildLog "Phase 4: Collecting runtime dependencies" -Level "Info"
        $depResult = Collect-RuntimeDependencies -Config $Config -OutputPath $OutputPath -SourceBasePath $SourceBasePath
        $collectionResults.FilesProcessed += $depResult.FilesProcessed
        $collectionResults.CollectedFiles += $depResult.CollectedFiles

        # Phase 5: Create distribution structure
        Write-BuildLog "Phase 5: Creating distribution directory structure" -Level "Info"
        $structureResult = New-DistributionStructure -OutputPath $OutputPath -Config $Config
        $collectionResults.DirectoriesCreated += $structureResult.DirectoriesCreated

        # Phase 6: Validate collection if requested
        if ($ValidateAfterCollection) {
            Write-BuildLog "Phase 6: Validating collected files" -Level "Info"
            $validationResult = Test-CollectedFiles -OutputPath $OutputPath -Config $Config
            if (-not $validationResult.Success) {
                $collectionResults.Errors += $validationResult.Errors
                Write-BuildLog "File collection validation failed: $($validationResult.Errors.Count) errors" -Level "Warning"
            }
        }

        Write-BuildLog "Enhanced file collection completed successfully" -Level "Success"
        Write-BuildLog "Files processed: $($collectionResults.FilesProcessed), Transformed: $($collectionResults.FilesTransformed), Directories: $($collectionResults.DirectoriesCreated)" -Level "Info"

        return $collectionResults
    }
    catch {
        $collectionResults.Errors += "Enhanced file collection failed: $_"
        Write-BuildLog "Enhanced file collection error: $_" -Level "Error"
        throw
    }
}

function Collect-BinaryFiles {
    <#
    .SYNOPSIS
    Enhanced binary file collection with validation and NuGet dependency resolution
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [string]$SourceBasePath
    )

    Write-BuildLog "Collecting binary files and dependencies" -Level "Info"

    $result = @{
        FilesProcessed = 0
        CollectedFiles = @()
        Errors = @()
    }

    try {
        # Determine source binary path
        $configuration = if ($Config.build.configuration) { $Config.build.configuration } else { "Release" }
        $sourceBinPath = Join-Path $SourceBasePath "src\bin\$configuration"

        if (-not (Test-Path $sourceBinPath)) {
            throw "Source binary path not found: $sourceBinPath"
        }

        # Create bin directory in output
        $outputBinPath = Join-Path $OutputPath "bin"
        Test-DirectoryPath -Path $outputBinPath -CreateIfMissing

        # Collect main executable
        $mainExe = Join-Path $sourceBinPath "EscPosDummyPrinter.exe"
        if (Test-Path $mainExe) {
            Copy-Item -Path $mainExe -Destination $outputBinPath -Force
            $result.FilesProcessed++
            $result.CollectedFiles += "bin/EscPosDummyPrinter.exe"
            Write-BuildLog "Collected main executable: EscPosDummyPrinter.exe" -Level "Success"
        } else {
            $error = "Main executable not found: $mainExe"
            $result.Errors += $error
            Write-BuildLog $error -Level "Error"
        }

        # Collect runtime dependencies using enhanced dependency detection
        if ($Config.files.auto_collect_dependencies) {
            $dependencies = Get-EnhancedRuntimeDependencies -BinPath $sourceBinPath -Config $Config

            foreach ($dep in $dependencies) {
                if (Test-Path $dep) {
                    $depName = Split-Path $dep -Leaf
                    Copy-Item -Path $dep -Destination $outputBinPath -Force
                    $result.FilesProcessed++
                    $result.CollectedFiles += "bin/$depName"
                    Write-BuildLog "Collected dependency: $depName" -Level "Debug"
                }
            }
        }

        # Collect App.config if exists
        $configFile = Join-Path $sourceBinPath "EscPosDummyPrinter.exe.config"
        if (Test-Path $configFile) {
            Copy-Item -Path $configFile -Destination $outputBinPath -Force
            $result.FilesProcessed++
            $result.CollectedFiles += "bin/EscPosDummyPrinter.exe.config"
            Write-BuildLog "Collected application config" -Level "Debug"
        }

        Write-BuildLog "Binary file collection completed: $($result.FilesProcessed) files" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Binary collection failed: $_"
        Write-BuildLog "Binary file collection error: $_" -Level "Error"
        throw
    }
}

function Collect-PowerShellScripts {
    <#
    .SYNOPSIS
    Enhanced PowerShell script collection with transformation and validation
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [string]$SourceBasePath
    )

    Write-BuildLog "Collecting and transforming PowerShell scripts" -Level "Info"

    $result = @{
        FilesProcessed = 0
        FilesTransformed = 0
        TransformedFiles = @()
        Errors = @()
    }

    try {
        # Create scripts directory in output
        $outputScriptsPath = Join-Path $OutputPath "scripts"
        Test-DirectoryPath -Path $outputScriptsPath -CreateIfMissing

        # Define script files to collect
        $scriptFiles = @(
            "Create-VirtualPrinter.ps1",
            "Create-VirtualPrinter-Fixed.ps1",
            "Remove-VirtualPrinter.ps1",
            "Test-VirtualPrinter.ps1",
            "Simple-VirtualPrinter.ps1",
            "Run-As-Admin.bat"
        )

        foreach ($scriptName in $scriptFiles) {
            $sourcePath = Join-Path $SourceBasePath $scriptName

            if (Test-Path $sourcePath) {
                $destinationPath = Join-Path $outputScriptsPath $scriptName

                if ($scriptName.EndsWith(".ps1")) {
                    # Transform PowerShell scripts
                    Update-PowerShellScriptForDistribution -SourceScript $sourcePath -DestinationScript $destinationPath -Config $Config
                    $result.FilesTransformed++
                    $result.TransformedFiles += "scripts/$scriptName"
                } else {
                    # Copy other scripts as-is
                    Copy-Item -Path $sourcePath -Destination $destinationPath -Force
                }

                $result.FilesProcessed++
                Write-BuildLog "Collected script: $scriptName" -Level "Debug"
            } else {
                Write-BuildLog "Script not found (skipping): $scriptName" -Level "Warning"
            }
        }

        Write-BuildLog "PowerShell script collection completed: $($result.FilesProcessed) files, $($result.FilesTransformed) transformed" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Script collection failed: $_"
        Write-BuildLog "PowerShell script collection error: $_" -Level "Error"
        throw
    }
}

function Collect-ConfigurationFiles {
    <#
    .SYNOPSIS
    Enhanced configuration file collection with environment-specific transformations
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [string]$SourceBasePath
    )

    Write-BuildLog "Collecting and transforming configuration files" -Level "Info"

    $result = @{
        FilesProcessed = 0
        FilesTransformed = 0
        TransformedFiles = @()
        Errors = @()
    }

    try {
        # Create bin directory in output
        $outputBinPath = Join-Path $OutputPath "bin"
        Test-DirectoryPath -Path $outputBinPath -CreateIfMissing

        # Collect main config.yml
        $sourceConfigPath = Join-Path $SourceBasePath "config.yml"
        if (Test-Path $sourceConfigPath) {
            $destinationConfigPath = Join-Path $outputBinPath "config.yml"
            Update-ConfigForDistribution -SourceConfig $sourceConfigPath -DestinationConfig $destinationConfigPath -Config $Config

            $result.FilesProcessed++
            $result.FilesTransformed++
            $result.TransformedFiles += "bin/config.yml"
            Write-BuildLog "Collected and transformed: config.yml" -Level "Success"
        } else {
            $error = "Main configuration file not found: $sourceConfigPath"
            $result.Errors += $error
            Write-BuildLog $error -Level "Warning"
        }

        Write-BuildLog "Configuration file collection completed: $($result.FilesProcessed) files" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Configuration collection failed: $_"
        Write-BuildLog "Configuration file collection error: $_" -Level "Error"
        throw
    }
}

function Collect-RuntimeDependencies {
    <#
    .SYNOPSIS
    Enhanced runtime dependency collection with NuGet package resolution
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Config,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [string]$SourceBasePath
    )

    Write-BuildLog "Collecting runtime dependencies" -Level "Info"

    $result = @{
        FilesProcessed = 0
        CollectedFiles = @()
        Errors = @()
    }

    try {
        $configuration = if ($Config.build.configuration) { $Config.build.configuration } else { "Release" }
        $sourceBinPath = Join-Path $SourceBasePath "src\bin\$configuration"
        $outputBinPath = Join-Path $OutputPath "bin"

        # Enhanced dependency collection
        $dependencies = Get-EnhancedRuntimeDependencies -BinPath $sourceBinPath -Config $Config

        foreach ($dep in $dependencies) {
            if (Test-Path $dep) {
                $depName = Split-Path $dep -Leaf
                $destinationPath = Join-Path $outputBinPath $depName

                # Only copy if not already present
                if (-not (Test-Path $destinationPath)) {
                    Copy-Item -Path $dep -Destination $destinationPath -Force
                    $result.FilesProcessed++
                    $result.CollectedFiles += "bin/$depName"
                    Write-BuildLog "Collected dependency: $depName" -Level "Debug"
                }
            }
        }

        Write-BuildLog "Runtime dependency collection completed: $($result.FilesProcessed) files" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Dependency collection failed: $_"
        Write-BuildLog "Runtime dependency collection error: $_" -Level "Error"
        throw
    }
}

function Get-EnhancedRuntimeDependencies {
    <#
    .SYNOPSIS
    Enhanced runtime dependency detection using multiple strategies
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$BinPath,

        [hashtable]$Config,

        [string]$MainExecutable = "EscPosDummyPrinter.exe"
    )

    Write-BuildLog "Enhanced dependency analysis for: $BinPath" -Level "Debug"

    $dependencies = @()

    # Strategy 1: Known dependencies from configuration
    if ($Config.files.required_dependencies) {
        foreach ($dep in $Config.files.required_dependencies) {
            $depPath = Join-Path $BinPath $dep
            if (Test-Path $depPath) {
                $dependencies += $depPath
                Write-BuildLog "Found configured dependency: $dep" -Level "Debug"
            } else {
                Write-BuildLog "Configured dependency not found: $dep" -Level "Warning"
            }
        }
    }

    # Strategy 2: NuGet packages directory scanning
    $packagesPath = Join-Path $BinPath "packages"
    if (Test-Path $packagesPath) {
        $nugetDlls = Get-ChildItem -Path $packagesPath -Filter "*.dll" -Recurse -File | Where-Object {
            $_.Directory.Name -like "*net*" -or $_.Directory.Name -like "*lib*"
        }

        foreach ($dll in $nugetDlls) {
            $dependencies += $dll.FullName
            Write-BuildLog "Found NuGet dependency: $($dll.Name)" -Level "Debug"
        }
    }

    # Strategy 3: Directory scanning for non-system assemblies
    $allDlls = Get-ChildItem -Path $BinPath -Filter "*.dll" -File

    foreach ($dll in $allDlls) {
        # Skip system assemblies
        if ($dll.Name -notlike "System.*" -and
            $dll.Name -notlike "Microsoft.*" -and
            $dll.Name -notlike "mscorlib.*" -and
            $dll.FullName -notin $dependencies) {

            $dependencies += $dll.FullName
            Write-BuildLog "Found additional dependency: $($dll.Name)" -Level "Debug"
        }
    }

    Write-BuildLog "Enhanced dependency analysis completed: $($dependencies.Count) dependencies" -Level "Info"
    return $dependencies
}

function New-DistributionStructure {
    <#
    .SYNOPSIS
    Creates the complete directory structure for distribution package
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [hashtable]$Config
    )

    Write-BuildLog "Creating distribution directory structure" -Level "Info"

    $result = @{
        DirectoriesCreated = 0
        Errors = @()
    }

    try {
        # Define required directory structure
        $directories = @(
            "bin",
            "scripts",
            "docs",
            "fonts",
            "examples",
            "logs"
        )

        foreach ($dir in $directories) {
            $dirPath = Join-Path $OutputPath $dir
            if (-not (Test-Path $dirPath)) {
                New-Item -Path $dirPath -ItemType Directory -Force | Out-Null
                $result.DirectoriesCreated++
                Write-BuildLog "Created directory: $dir" -Level "Debug"
            }
        }

        # Create placeholder files for empty directories
        $logsPlaceholder = Join-Path $OutputPath "logs\.gitkeep"
        Set-Content -Path $logsPlaceholder -Value "# Log files will be created here" -Encoding UTF8

        $examplesPlaceholder = Join-Path $OutputPath "examples\.gitkeep"
        Set-Content -Path $examplesPlaceholder -Value "# Example files and configurations" -Encoding UTF8

        Write-BuildLog "Distribution structure created: $($result.DirectoriesCreated) directories" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Directory structure creation failed: $_"
        Write-BuildLog "Directory structure creation error: $_" -Level "Error"
        throw
    }
}

function Test-CollectedFiles {
    <#
    .SYNOPSIS
    Validates collected files for completeness and integrity
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [hashtable]$Config
    )

    Write-BuildLog "Validating collected files" -Level "Info"

    $result = @{
        Success = $true
        Errors = @()
        Warnings = @()
        TestsRun = 0
        TestsPassed = 0
    }

    try {
        # Test 1: Required files presence
        $requiredFiles = @(
            "bin/EscPosDummyPrinter.exe",
            "bin/config.yml",
            "scripts/Create-VirtualPrinter.ps1",
            "scripts/Remove-VirtualPrinter.ps1"
        )

        foreach ($file in $requiredFiles) {
            $result.TestsRun++
            $filePath = Join-Path $OutputPath $file

            if (Test-Path $filePath) {
                $result.TestsPassed++
                Write-BuildLog "Required file present: $file" -Level "Debug"
            } else {
                $result.Success = $false
                $result.Errors += "Required file missing: $file"
                Write-BuildLog "Required file missing: $file" -Level "Error"
            }
        }

        # Test 2: Executable file integrity
        $result.TestsRun++
        $exePath = Join-Path $OutputPath "bin/EscPosDummyPrinter.exe"
        if (Test-Path $exePath) {
            try {
                $fileInfo = Get-Item $exePath
                if ($fileInfo.Length -gt 0) {
                    $result.TestsPassed++
                    Write-BuildLog "Executable integrity OK: $($fileInfo.Length) bytes" -Level "Debug"
                } else {
                    $result.Success = $false
                    $result.Errors += "Executable file is empty"
                }
            }
            catch {
                $result.Success = $false
                $result.Errors += "Cannot access executable: $_"
            }
        }

        # Test 3: PowerShell script syntax
        $scriptPath = Join-Path $OutputPath "scripts"
        if (Test-Path $scriptPath) {
            $scriptFiles = Get-ChildItem -Path $scriptPath -Filter "*.ps1" -File

            foreach ($script in $scriptFiles) {
                $result.TestsRun++
                try {
                    $content = Get-Content $script.FullName -Raw
                    $null = [System.Management.Automation.PSParser]::Tokenize($content, [ref]$null)
                    $result.TestsPassed++
                    Write-BuildLog "Script syntax OK: $($script.Name)" -Level "Debug"
                }
                catch {
                    $result.Success = $false
                    $result.Errors += "Script syntax error in $($script.Name): $_"
                }
            }
        }

        # Test 4: Configuration file validity
        $result.TestsRun++
        $configPath = Join-Path $OutputPath "bin/config.yml"
        if (Test-Path $configPath) {
            try {
                $configContent = Get-Content $configPath -Raw
                $config = ConvertTo-HashtableFromYaml -YamlContent $configContent
                $result.TestsPassed++
                Write-BuildLog "Configuration file syntax OK" -Level "Debug"
            }
            catch {
                $result.Success = $false
                $result.Errors += "Configuration file syntax error: $_"
            }
        }

        $successRate = if ($result.TestsRun -gt 0) { [math]::Round(($result.TestsPassed / $result.TestsRun) * 100, 1) } else { 0 }
        Write-BuildLog "File validation completed: $($result.TestsPassed)/$($result.TestsRun) tests passed ($successRate%)" -Level "Info"

        return $result
    }
    catch {
        $result.Success = $false
        $result.Errors += "File validation error: $_"
        Write-BuildLog "File validation error: $_" -Level "Error"
        return $result
    }
}

#endregion

# Export public functions
Export-ModuleMember -Function @(
    'Invoke-FileCollection',
    'Invoke-EnhancedFileCollection',
    'Get-DestinationPath',
    'Invoke-FileTransformation',
    'Update-PowerShellScriptForDistribution',
    'Update-ConfigForDistribution',
    'Get-DistributionHeader',
    'Get-RuntimeDependencies',
    'Collect-BinaryFiles',
    'Collect-PowerShellScripts',
    'Collect-ConfigurationFiles',
    'Collect-RuntimeDependencies',
    'Get-EnhancedRuntimeDependencies',
    'New-DistributionStructure',
    'Test-CollectedFiles'
)