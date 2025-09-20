# Distribution Package Generation Scripts

This directory contains the complete system for generating end-user distribution packages of the ESC/POS Dummy Printer.

## Directory Structure

```
script/
├── Build-DistributionPackage.ps1  # Main package generation script
├── Modules/                        # PowerShell modules
│   ├── FileCollector.psm1         # File collection and transformation
│   ├── DocumentGenerator.psm1     # Documentation generation
│   ├── PackageValidator.psm1      # Package validation and testing
│   └── Common.psm1                # Common utilities and functions
├── Templates/                      # Document templates
│   ├── README.template.md
│   ├── USER-MANUAL.template.md
│   ├── FONT-INFO.template.md
│   ├── TROUBLESHOOTING.template.md
│   └── CONFIG-REFERENCE.template.md
├── Config/                         # Configuration files
│   └── package-config.yml          # Package generation configuration
└── Tests/                          # Test scripts
    └── Test-DistributionPackage.ps1
```

## Usage

### Basic Package Generation
```powershell
# Generate distribution package with default settings
.\Build-DistributionPackage.ps1

# Generate with custom output path
.\Build-DistributionPackage.ps1 -OutputPath "C:\MyDist"

# Generate with verbose output
.\Build-DistributionPackage.ps1 -Verbose
```

### Advanced Options
```powershell
# Clean build (rebuild everything)
.\Build-DistributionPackage.ps1 -CleanFirst

# Skip MSBuild (use existing binaries)
.\Build-DistributionPackage.ps1 -SkipBuild

# Skip documentation generation
.\Build-DistributionPackage.ps1 -SkipDocGeneration
```

## Configuration

Package generation behavior is controlled by `Config/package-config.yml`. Key settings include:

- **build.configuration**: Build configuration (Debug/Release)
- **files.include_patterns**: Files to include in package
- **validation.max_size_mb**: Maximum package size limit
- **documentation.auto_generate**: Enable/disable document generation

## Generated Package Structure

The generated distribution package (`./dist/`) contains:

```
dist/
├── bin/                    # Executable files and configs
├── scripts/                # End-user PowerShell scripts
├── docs/                   # User documentation
└── fonts/                  # Font information (no actual font files)
```

## Requirements

- Windows 10/11 (x64)
- PowerShell 5.0+
- .NET Framework 4.8
- MSBuild (Visual Studio 2022 Preview)

## Troubleshooting

If package generation fails:

1. Check MSBuild path in configuration
2. Ensure source solution builds successfully
3. Verify file permissions for output directory
4. Check logs in `./script/build.log`

For detailed troubleshooting, see the generated `TROUBLESHOOTING.md` in the distribution package.