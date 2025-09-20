# {{ProjectName}}

**Version:** {{Version}}
**Build Date:** {{BuildDate}}
**Package Size:** {{PackageSize}}

## Overview

{{Description}}

This software is a virtual printer for ESC/POS printer development and testing. You can verify print data and test applications without requiring actual printers.

## Key Features

- **Virtual Printer Function**: Operates as a standard Windows printer driver
- **ESC/POS Command Support**: Supports standard ESC/POS command set
- **PDF Output**: Saves print data as PDF files
- **Japanese Font Support**: Accurate Japanese character printing support
- **Network Support**: Receives print data via TCP socket
- **Real-time Monitoring**: Real-time display and monitoring of print data

## System Requirements

{{SystemRequirements}}

## Quick Start

{{QuickStartSteps}}

## File Structure

{{FileStructureTable}}

{{#if:IncludeAdvancedDocs}}
## Documentation

### Basic Documentation
- **[User Manual](USER-MANUAL.md)**: Detailed usage and setup instructions
- **[Installation Guide](INSTALLATION-GUIDE.md)**: Step-by-step installation procedures
- **[Quick Start](QUICK-START.md)**: Minimal steps to get started quickly
- **[Configuration Reference](CONFIG-REFERENCE.md)**: Detailed configuration file explanation
- **[Troubleshooting](TROUBLESHOOTING.md)**: Common problems and solutions

### Advanced Documentation
- **[API Reference](advanced/API-REFERENCE.md)**: Developer API specifications
- **[Developer Guide](advanced/DEVELOPER-GUIDE.md)**: Customization and extension methods
- **[Architecture Overview](advanced/ARCHITECTURE.md)**: System design and component structure
- **[Performance Guide](advanced/PERFORMANCE-GUIDE.md)**: Optimization and performance improvement

### Others
- **[Font Configuration Guide](../fonts/FONT-INFO.md)**: Japanese font configuration methods
- **[Script Reference](SCRIPT-REFERENCE.md)**: Management script usage
{{/if}}

{{#lang:en}}
## Supported Features

### ESC/POS Commands
- Text output (ASCII, Japanese)
- Cut operations (full cut, partial cut)
- Feed operations
- Font switching
- Text decoration (bold, underline, invert, etc.)
- Barcode printing (Code39, EAN-13, QR code, etc.)
- Image printing (basic raster images)

### Output Formats
- PDF format (high-quality print preview)
- Text format (for debugging)
- Log format (print command history)
{{/lang:en}}

## License

This software is distributed according to [License Information](LICENSE.md).

## Contributing

We welcome contributions to the project. You can participate in the following ways:

1. **Bug Reports**: Report issues at [Issues](https://github.com/{{Author}}/{{ProjectName}}/issues)
2. **Feature Requests**: New feature ideas and improvement suggestions
3. **Documentation Improvements**: Typo corrections and content enhancement
4. **Code Contributions**: Code improvements through pull requests

## Support

If you encounter problems, please check in the following order:

1. **[Troubleshooting](TROUBLESHOOTING.md)**: Common problems and solutions
2. **[Configuration Reference](CONFIG-REFERENCE.md)**: Detailed configuration item verification
3. **Log Files**: Check log files in the `logs/` directory
4. **[Issues](https://github.com/{{Author}}/{{ProjectName}}/issues)**: Check known issues and reported problems

If the above doesn't resolve your issue, please create a new Issue with the following information:

- Windows version you're using
- {{ProjectName}} version ({{Version}})
- Detailed description of the problem
- Error messages (if any)
- Relevant portions of log files

---

**{{ProjectName}} Version {{Version}}**
**{{Author}}**
**Last Updated: {{CurrentDateTime}}**

*This README is the {{LanguageName}} version. For other language versions, see [Documentation List](../README.md).*