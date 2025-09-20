# PowerShell Modules

This directory contains the core PowerShell modules for the distribution package generation system.

## Modules

- **Common.psm1**: Shared utilities, logging, and helper functions
- **FileCollector.psm1**: File collection, transformation, and copying logic
- **DocumentGenerator.psm1**: Template-based document generation
- **PackageValidator.psm1**: Package validation, testing, and quality assurance

## Module Loading

All modules are automatically loaded by the main `Build-DistributionPackage.ps1` script. Each module exports specific functions for use by the main build process.

## Development

When adding new functions:
1. Add to appropriate module based on responsibility
2. Use `Export-ModuleMember` to expose public functions
3. Follow PowerShell best practices for parameter validation
4. Include comprehensive error handling
5. Add logging using the Common.psm1 logging functions