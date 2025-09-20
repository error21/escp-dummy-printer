# Configuration Files

This directory contains configuration files for the distribution package generation system.

## Files

- **package-config.yml**: Main configuration file controlling package generation behavior

## Configuration Sections

### package
Basic package information:
- `name`: Package name
- `version`: Version number
- `description`: Package description

### build
Build-related settings:
- `configuration`: Build configuration (Debug/Release)
- `solution_path`: Path to solution file
- `msbuild_path`: Path to MSBuild executable

### files
File inclusion/exclusion patterns:
- `include_patterns`: Glob patterns for files to include
- `exclude_patterns`: Glob patterns for files to exclude

### output
Output configuration:
- `dist_path`: Distribution package output path
- `max_size_mb`: Maximum allowed package size

### validation
Quality assurance settings:
- `required_files`: List of files that must be present
- `test_configurations`: Test scenarios to validate

## Environment Variables

Configuration values can be overridden using environment variables:
- `PACKAGE_OUTPUT_PATH`: Override output path
- `PACKAGE_BUILD_CONFIG`: Override build configuration
- `PACKAGE_SKIP_TESTS`: Skip validation tests