# Document Templates

This directory contains Markdown templates for generating end-user documentation.

## Templates

- **README.template.md**: Main package overview and quick start guide
- **USER-MANUAL.template.md**: Detailed user manual with setup and usage instructions
- **FONT-INFO.template.md**: Font installation and configuration guide
- **TROUBLESHOOTING.template.md**: Common issues and solutions
- **CONFIG-REFERENCE.template.md**: Complete configuration reference

## Template Variables

Templates support variable substitution using `{{VariableName}}` syntax:

- `{{ProjectName}}`: Project name from configuration
- `{{Version}}`: Current version number
- `{{BuildDate}}`: Package build date and time
- `{{PackageSize}}`: Total package size
- `{{FileCount}}`: Number of files in package

## Template Processing

Templates are processed by the DocumentGenerator module during package generation. The module:

1. Loads template files
2. Replaces variables with actual values
3. Generates final Markdown documents
4. Saves to distribution package docs/ folder