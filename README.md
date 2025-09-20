# ESC/POS Dummy Printer

A virtual printer implementation that simulates the EPSON TM-m30 receipt printer for development environments. This tool receives ESC/POS print data via TCP/IP, parses the commands, filters control codes, and generates PDF receipts from the remaining text content.

## Features

- **Virtual Printer Service**: Acts as a TCP server listening on port 9100 (RAW protocol)
- **ESC/POS Command Parsing**: Processes and filters ESC/POS control codes
- **PDF Generation**: Converts filtered text to formatted PDF receipts
- **Text Encoding Support**: Auto-detection with fallback support for CP932, UTF-8, and CP437
- **Logging System**: Comprehensive logging with configurable output
- **Receipt Formatting**: Automatic line wrapping and proper spacing for receipt-style output

## Architecture

The application follows a layered architecture:

- **Network Layer**: TCP server and connection management
- **Business Layer**: ESC/POS parsing, text processing, and job processing
- **Data Layer**: PDF generation and file management
- **Cross-Cutting**: Configuration management and logging

## Requirements

- Windows 11 (x64)
- .NET Framework 4.8
- Generic/Text Only printer driver
- TCP/IP port configuration

## Installation

### 1. Printer Setup

1. Remove any existing EPSON TM-m30 drivers
2. Add a new printer with the following settings:
   - **Driver**: Generic / Text Only
   - **Port**: Standard TCP/IP Port
   - **Destination**: 127.0.0.1
   - **Port Number**: 9100
   - **Protocol**: RAW
   - **Printer Name**: TM-m30

### 2. Application Setup

1. Build the application:
   ```bash
   MSBuild.exe EscPosDummyPrinter.sln /p:Configuration=Release
   ```

2. Copy the executable to your preferred location (e.g., `C:\tools\`)

3. Create output directories:
   - `C:\out` (PDF output)
   - `C:\logs\escpos2pdf` (log files)

4. Configure the application using `config.yml` (optional)

### 3. Service Configuration

Run the application as a service or configure it to start automatically using Task Scheduler.

## Usage

### Starting the Service

```bash
EscPosDummyPrinter.exe
```

The application will:
- Start a TCP server on port 9100
- Display status information in the console
- Process incoming print jobs automatically
- Generate PDF files in the output directory

### Configuration

The application supports configuration via `config.yml`. Key settings include:

- **Network port**: TCP listening port (default: 9100)
- **Output directory**: PDF file destination
- **Text encoding**: Character encoding preferences
- **Paper width**: 58mm or 80mm receipt width
- **Font settings**: Font family and size for PDF generation

### Output Files

- **PDF Receipts**: `C:\out\receipt-{yyyyMMdd-HHmmss}-{JobId}.pdf`
- **Raw Data** (optional): `C:\out\raw-{JobId}.bin`
- **Log Files**: `C:\logs\escpos2pdf\run.log`

## ESC/POS Command Support

### Supported Commands

- **Line feeds**: LF, CRLF, ESC d n
- **Page breaks**: FF, GS V m
- **Tab characters**: Converted to 4 spaces

### Filtered Commands

The following ESC/POS commands are recognized and filtered out:

- `ESC @` (Initialize printer)
- `ESC ! n` (Character formatting)
- `ESC E n` (Bold on/off)
- `ESC a n` (Alignment)
- `GS ! n` (Character size)
- `GS h n` (Barcode height)
- `GS ( k ...` (QR codes and graphics)

## Dependencies

- **PDFsharp**: PDF generation library
- **YamlDotNet**: YAML configuration file parsing

## License

This project uses third-party libraries that are subject to their respective licenses:

- PDFsharp: MIT License
- YamlDotNet: MIT License

The original code is released into the public domain. **Fonts are not distributed with this software.**

## Development

### Building

```bash
MSBuild.exe EscPosDummyPrinter.sln /p:Configuration=Debug
```

### Testing

```bash
vstest.console.exe tests/bin/Debug/EscPosDummyPrinter.Tests.dll
```

### Project Structure

```
src/
├── Business/           # ESC/POS parsing and text processing
├── CrossCutting/       # Configuration and logging
├── Data/              # PDF generation and file operations
├── Models/            # Data transfer objects
└── Network/           # TCP server and connection management
```

## Troubleshooting

### Common Issues

1. **Port binding failure**: Ensure no other application is using port 9100
2. **PDF generation errors**: Check output directory permissions
3. **Encoding issues**: Verify text encoding settings in configuration

### Logs

Check the log files in `C:\logs\escpos2pdf\` for detailed error information and troubleshooting guidance.

## Uninstallation

1. Stop the service/application
2. Remove the printer "TM-m30" from Windows
3. Delete the TCP/IP port configuration
4. Remove application files and directories
5. Clean up any service/Task Scheduler entries

## Contributing

This is a development tool designed for specific ESC/POS printer simulation needs. Contributions are welcome for additional ESC/POS command support, enhanced PDF formatting, or improved error handling.

