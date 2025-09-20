# Test Scripts

This directory contains test scripts for validating the distribution package generation system.

## Test Files

- **Test-DistributionPackage.ps1**: Main test suite for package validation

## Test Categories

### Unit Tests
- Individual module function testing
- Configuration validation
- Template processing verification

### Integration Tests
- End-to-end package generation
- MSBuild integration testing
- File collection and transformation testing

### Quality Assurance Tests
- Package size validation
- Required files verification
- PowerShell script syntax checking
- Documentation quality assessment

## Running Tests

```powershell
# Run all tests
.\Tests\Test-DistributionPackage.ps1

# Run specific test category
.\Tests\Test-DistributionPackage.ps1 -Category "Integration"

# Run with verbose output
.\Tests\Test-DistributionPackage.ps1 -Verbose
```

## Test Reports

Test results are saved to:
- `./script/test-results.xml` (machine-readable)
- `./script/test-report.html` (human-readable)

## Continuous Integration

Tests are designed to be run as part of a CI/CD pipeline to ensure package quality before distribution.