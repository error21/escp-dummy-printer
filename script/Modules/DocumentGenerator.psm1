# Document Generator Module - Enhanced
# Handles template-based generation of end-user documentation with multi-language support
# Advanced template system with dynamic content generation and quality assurance

[CmdletBinding()]
param()

# Import common utilities
Import-Module "$PSScriptRoot\Common.psm1" -Force

#region Document Generation Functions

function New-DistributionDocuments {
    <#
    .SYNOPSIS
    Enhanced document generation with multi-language support and advanced template processing

    .PARAMETER OutputPath
    Path to the distribution package output directory

    .PARAMETER ProjectInfo
    Hashtable containing project information

    .PARAMETER BuildInfo
    Hashtable containing build information

    .PARAMETER TemplatesPath
    Path to the templates directory

    .PARAMETER Language
    Target language for documentation (ja, en)

    .PARAMETER GenerateMultiLanguage
    Generate documentation in multiple languages

    .PARAMETER IncludeAdvancedDocs
    Include advanced documentation (API reference, developer guides)

    .PARAMETER ValidateOutput
    Validate generated documentation for completeness and quality
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$ProjectInfo,

        [Parameter(Mandatory = $true)]
        [hashtable]$BuildInfo,

        [string]$TemplatesPath = "$PSScriptRoot\..\Templates",

        [ValidateSet("ja", "en")]
        [string]$Language = "ja",

        [switch]$GenerateMultiLanguage,

        [switch]$IncludeAdvancedDocs,

        [switch]$ValidateOutput
    )

    Write-BuildLog "Starting enhanced document generation" -Level "Info"
    Write-BuildLog "Language: $Language, Multi-language: $GenerateMultiLanguage, Advanced docs: $IncludeAdvancedDocs" -Level "Debug"

    $generationResults = @{
        DocumentsGenerated = 0
        LanguagesGenerated = @()
        ErrorCount = 0
        GeneratedFiles = @()
        ValidationResults = @()
    }

    try {
        # Determine languages to generate
        $languages = if ($GenerateMultiLanguage) { @("ja", "en") } else { @($Language) }

        foreach ($lang in $languages) {
            Write-BuildLog "Generating documentation for language: $lang" -Level "Info"

            # Create language-specific docs directory
            $docsPath = if ($GenerateMultiLanguage) {
                Join-Path $OutputPath "docs\$lang"
            } else {
                Join-Path $OutputPath "docs"
            }
            Test-DirectoryPath -Path $docsPath -CreateIfMissing -Description "Documentation directory ($lang)"

            # Generate core documentation
            $coreResult = New-CoreDocuments -DocsPath $docsPath -TemplatesPath $TemplatesPath -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo -Language $lang
            $generationResults.DocumentsGenerated += $coreResult.DocumentsGenerated
            $generationResults.GeneratedFiles += $coreResult.GeneratedFiles

            # Generate advanced documentation if requested
            if ($IncludeAdvancedDocs) {
                $advancedResult = New-AdvancedDocuments -DocsPath $docsPath -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo -Language $lang
                $generationResults.DocumentsGenerated += $advancedResult.DocumentsGenerated
                $generationResults.GeneratedFiles += $advancedResult.GeneratedFiles
            }

            # Generate special documents
            $specialResult = New-SpecialDocuments -OutputPath $OutputPath -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo -Language $lang
            $generationResults.DocumentsGenerated += $specialResult.DocumentsGenerated
            $generationResults.GeneratedFiles += $specialResult.GeneratedFiles

            $generationResults.LanguagesGenerated += $lang
        }

        # Generate cross-language index if multi-language
        if ($GenerateMultiLanguage) {
            $indexResult = New-MultiLanguageIndex -OutputPath $OutputPath -ProjectInfo $ProjectInfo -Languages $languages
            $generationResults.DocumentsGenerated += $indexResult.DocumentsGenerated
            $generationResults.GeneratedFiles += $indexResult.GeneratedFiles
        }

        # Validate output if requested
        if ($ValidateOutput) {
            Write-BuildLog "Validating generated documentation" -Level "Info"
            $validationResult = Test-DocumentationQuality -OutputPath $OutputPath -GeneratedFiles $generationResults.GeneratedFiles -Languages $languages
            $generationResults.ValidationResults = $validationResult.Results
            if (-not $validationResult.Success) {
                $generationResults.ErrorCount += $validationResult.ErrorCount
                Write-BuildLog "Documentation validation found $($validationResult.ErrorCount) issues" -Level "Warning"
            }
        }

        Write-BuildLog "Enhanced document generation completed successfully" -Level "Success"
        Write-BuildLog "Generated $($generationResults.DocumentsGenerated) documents in $($generationResults.LanguagesGenerated.Count) language(s)" -Level "Info"

        return $generationResults
    }
    catch {
        $generationResults.ErrorCount++
        Write-BuildLog "Document generation failed: $_" -Level "Error"
        throw
    }
}

function New-DocumentFromTemplate {
    <#
    .SYNOPSIS
    Generates a document from a template
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$TemplatePath,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$ProjectInfo,

        [Parameter(Mandatory = $true)]
        [hashtable]$BuildInfo
    )

    $template = Get-Content $TemplatePath -Raw

    # Prepare variables for template processing
    $variables = @{
        ProjectName = $ProjectInfo.Name
        Version = $ProjectInfo.Version
        Description = $ProjectInfo.Description
        BuildDate = $BuildInfo.Date
        PackageSize = $BuildInfo.PackageSize
        FileCount = $BuildInfo.FileCount
        FileStructureTable = Get-FileStructureTable -OutputPath (Split-Path $OutputPath -Parent | Split-Path -Parent)
        SystemRequirements = Get-SystemRequirementsText
        QuickStartSteps = Get-QuickStartSteps
    }

    # Process template
    $processed = Invoke-TemplateProcessing -Template $template -Variables $variables

    # Save generated document
    Set-Content -Path $OutputPath -Value $processed -Encoding UTF8
    Write-BuildLog "Generated document: $(Split-Path $OutputPath -Leaf)" -Level "Success"
}

function New-DefaultDocument {
    <#
    .SYNOPSIS
    Generates a default document when template is not available
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$DocumentType,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$ProjectInfo,

        [Parameter(Mandatory = $true)]
        [hashtable]$BuildInfo
    )

    $content = switch ($DocumentType) {
        "README.md" { Get-DefaultReadme -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo }
        "USER-MANUAL.md" { Get-DefaultUserManual -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo }
        "TROUBLESHOOTING.md" { Get-DefaultTroubleshooting -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo }
        "CONFIG-REFERENCE.md" { Get-DefaultConfigReference -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo }
        default { Get-GenericDocument -DocumentType $DocumentType -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo }
    }

    Set-Content -Path $OutputPath -Value $content -Encoding UTF8
    Write-BuildLog "Generated default document: $(Split-Path $OutputPath -Leaf)" -Level "Success"
}

#endregion

#region Enhanced Core Document Generation

function New-CoreDocuments {
    <#
    .SYNOPSIS
    Generates core documentation files with language-specific content
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$DocsPath,

        [Parameter(Mandatory = $true)]
        [string]$TemplatesPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$ProjectInfo,

        [Parameter(Mandatory = $true)]
        [hashtable]$BuildInfo,

        [Parameter(Mandatory = $true)]
        [string]$Language
    )

    Write-BuildLog "Generating core documents for language: $Language" -Level "Debug"

    $result = @{
        DocumentsGenerated = 0
        GeneratedFiles = @()
        Errors = @()
    }

    # Core document templates with language support
    $coreTemplates = @{
        "README.md" = "README.$Language.template.md"
        "USER-MANUAL.md" = "USER-MANUAL.$Language.template.md"
        "TROUBLESHOOTING.md" = "TROUBLESHOOTING.$Language.template.md"
        "CONFIG-REFERENCE.md" = "CONFIG-REFERENCE.$Language.template.md"
        "INSTALLATION-GUIDE.md" = "INSTALLATION-GUIDE.$Language.template.md"
        "QUICK-START.md" = "QUICK-START.$Language.template.md"
    }

    try {
        foreach ($docName in $coreTemplates.Keys) {
            $templateName = $coreTemplates[$docName]
            $templatePath = Join-Path $TemplatesPath $templateName
            $fallbackTemplatePath = Join-Path $TemplatesPath ($docName -replace '\.md$', '.template.md')

            $outputFile = Join-Path $DocsPath $docName

            if (Test-Path $templatePath) {
                # Use language-specific template
                New-EnhancedDocumentFromTemplate -TemplatePath $templatePath -OutputPath $outputFile -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo -Language $Language
                $result.DocumentsGenerated++
                $result.GeneratedFiles += $outputFile
                Write-BuildLog "Generated from template: $docName ($Language)" -Level "Debug"
            }
            elseif (Test-Path $fallbackTemplatePath) {
                # Use fallback template
                New-EnhancedDocumentFromTemplate -TemplatePath $fallbackTemplatePath -OutputPath $outputFile -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo -Language $Language
                $result.DocumentsGenerated++
                $result.GeneratedFiles += $outputFile
                Write-BuildLog "Generated from fallback template: $docName" -Level "Debug"
            }
            else {
                # Generate default document
                Write-BuildLog "No template found, generating default document: $docName" -Level "Warning"
                New-LocalizedDefaultDocument -DocumentType $docName -OutputPath $outputFile -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo -Language $Language
                $result.DocumentsGenerated++
                $result.GeneratedFiles += $outputFile
            }
        }

        Write-BuildLog "Core document generation completed: $($result.DocumentsGenerated) documents" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Core document generation failed: $_"
        Write-BuildLog "Core document generation error: $_" -Level "Error"
        throw
    }
}

function New-AdvancedDocuments {
    <#
    .SYNOPSIS
    Generates advanced documentation including API references and developer guides
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$DocsPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$ProjectInfo,

        [Parameter(Mandatory = $true)]
        [hashtable]$BuildInfo,

        [Parameter(Mandatory = $true)]
        [string]$Language
    )

    Write-BuildLog "Generating advanced documents for language: $Language" -Level "Debug"

    $result = @{
        DocumentsGenerated = 0
        GeneratedFiles = @()
        Errors = @()
    }

    try {
        # Create advanced docs subdirectory
        $advancedPath = Join-Path $DocsPath "advanced"
        Test-DirectoryPath -Path $advancedPath -CreateIfMissing

        # Generate API reference
        $apiRef = New-ApiReferenceDocument -OutputPath $advancedPath -ProjectInfo $ProjectInfo -Language $Language
        if ($apiRef) {
            $result.DocumentsGenerated++
            $result.GeneratedFiles += $apiRef
        }

        # Generate developer guide
        $devGuide = New-DeveloperGuideDocument -OutputPath $advancedPath -ProjectInfo $ProjectInfo -Language $Language
        if ($devGuide) {
            $result.DocumentsGenerated++
            $result.GeneratedFiles += $devGuide
        }

        # Generate architecture overview
        $archDoc = New-ArchitectureDocument -OutputPath $advancedPath -ProjectInfo $ProjectInfo -Language $Language
        if ($archDoc) {
            $result.DocumentsGenerated++
            $result.GeneratedFiles += $archDoc
        }

        # Generate performance guide
        $perfDoc = New-PerformanceGuideDocument -OutputPath $advancedPath -ProjectInfo $ProjectInfo -Language $Language
        if ($perfDoc) {
            $result.DocumentsGenerated++
            $result.GeneratedFiles += $perfDoc
        }

        Write-BuildLog "Advanced document generation completed: $($result.DocumentsGenerated) documents" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Advanced document generation failed: $_"
        Write-BuildLog "Advanced document generation error: $_" -Level "Error"
        throw
    }
}

function New-SpecialDocuments {
    <#
    .SYNOPSIS
    Generates special documents like font info and script references
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$ProjectInfo,

        [Parameter(Mandatory = $true)]
        [hashtable]$BuildInfo,

        [Parameter(Mandatory = $true)]
        [string]$Language
    )

    Write-BuildLog "Generating special documents for language: $Language" -Level "Debug"

    $result = @{
        DocumentsGenerated = 0
        GeneratedFiles = @()
        Errors = @()
    }

    try {
        # Generate enhanced font info document
        $fontDoc = New-EnhancedFontInfoDocument -OutputPath $OutputPath -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo -Language $Language
        if ($fontDoc) {
            $result.DocumentsGenerated++
            $result.GeneratedFiles += $fontDoc
        }

        # Generate changelog if build info includes changes
        if ($BuildInfo.Changes) {
            $changelogDoc = New-ChangelogDocument -OutputPath $OutputPath -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo -Language $Language
            if ($changelogDoc) {
                $result.DocumentsGenerated++
                $result.GeneratedFiles += $changelogDoc
            }
        }

        # Generate license document
        $licenseDoc = New-LicenseDocument -OutputPath $OutputPath -ProjectInfo $ProjectInfo -Language $Language
        if ($licenseDoc) {
            $result.DocumentsGenerated++
            $result.GeneratedFiles += $licenseDoc
        }

        Write-BuildLog "Special document generation completed: $($result.DocumentsGenerated) documents" -Level "Success"
        return $result
    }
    catch {
        $result.Errors += "Special document generation failed: $_"
        Write-BuildLog "Special document generation error: $_" -Level "Error"
        throw
    }
}

function New-MultiLanguageIndex {
    <#
    .SYNOPSIS
    Generates a multi-language index page
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$ProjectInfo,

        [Parameter(Mandatory = $true)]
        [array]$Languages
    )

    Write-BuildLog "Generating multi-language index" -Level "Debug"

    $result = @{
        DocumentsGenerated = 0
        GeneratedFiles = @()
    }

    try {
        $indexPath = Join-Path $OutputPath "docs\README.md"

        $indexContent = @"
# $($ProjectInfo.Name) Documentation

**Version:** $($ProjectInfo.Version)

$($ProjectInfo.Description)

## Available Languages / 利用可能な言語

"@

        foreach ($lang in $Languages) {
            $langName = switch ($lang) {
                "ja" { "日本語 (Japanese)" }
                "en" { "English" }
                default { $lang }
            }

            $indexContent += "- [$langName](./$lang/README.md)`n"
        }

        $indexContent += @"

## Quick Access / クイックアクセス

### Japanese / 日本語
- [ユーザーマニュアル](./ja/USER-MANUAL.md)
- [トラブルシューティング](./ja/TROUBLESHOOTING.md)
- [設定リファレンス](./ja/CONFIG-REFERENCE.md)
- [フォント設定](../fonts/FONT-INFO.md)

### English
- [User Manual](./en/USER-MANUAL.md)
- [Troubleshooting](./en/TROUBLESHOOTING.md)
- [Configuration Reference](./en/CONFIG-REFERENCE.md)
- [Font Configuration](../fonts/FONT-INFO.md)

---

*This documentation was automatically generated for $($ProjectInfo.Name) Version $($ProjectInfo.Version)*
"@

        Set-Content -Path $indexPath -Value $indexContent -Encoding UTF8
        $result.DocumentsGenerated++
        $result.GeneratedFiles += $indexPath

        Write-BuildLog "Multi-language index generated successfully" -Level "Success"
        return $result
    }
    catch {
        Write-BuildLog "Multi-language index generation failed: $_" -Level "Error"
        throw
    }
}

#endregion

#region Enhanced Template Processing

function Invoke-TemplateProcessing {
    <#
    .SYNOPSIS
    Enhanced template processing with advanced features and multi-language support
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Template,

        [Parameter(Mandatory = $true)]
        [hashtable]$Variables,

        [string]$Language = "ja",

        [switch]$EnableConditionals,

        [switch]$EnableLoops,

        [switch]$EnableIncludes
    )

    $processed = $Template

    # Phase 1: Process includes (if enabled)
    if ($EnableIncludes) {
        $processed = Invoke-TemplateIncludes -Template $processed -Variables $Variables
    }

    # Phase 2: Process conditionals (if enabled)
    if ($EnableConditionals) {
        $processed = Invoke-TemplateConditionals -Template $processed -Variables $Variables
    }

    # Phase 3: Process loops (if enabled)
    if ($EnableLoops) {
        $processed = Invoke-TemplateLoops -Template $processed -Variables $Variables
    }

    # Phase 4: Process standard variable substitution
    $processed = Invoke-StandardVariableSubstitution -Template $processed -Variables $Variables

    # Phase 5: Process language-specific content
    $processed = Invoke-LanguageProcessing -Template $processed -Language $Language

    # Phase 6: Process dynamic functions
    $processed = Invoke-DynamicFunctions -Template $processed -Variables $Variables

    # Phase 7: Clean up any unreplaced template syntax
    $processed = Invoke-TemplateCleanup -Template $processed

    return $processed
}

function New-EnhancedDocumentFromTemplate {
    <#
    .SYNOPSIS
    Enhanced document generation from templates with advanced features
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$TemplatePath,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$ProjectInfo,

        [Parameter(Mandatory = $true)]
        [hashtable]$BuildInfo,

        [Parameter(Mandatory = $true)]
        [string]$Language
    )

    try {
        $template = Get-Content $TemplatePath -Raw -Encoding UTF8

        # Prepare enhanced variables for template processing
        $variables = Get-EnhancedTemplateVariables -ProjectInfo $ProjectInfo -BuildInfo $BuildInfo -Language $Language -OutputPath $OutputPath

        # Process template with advanced features
        $processed = Invoke-TemplateProcessing -Template $template -Variables $variables -Language $Language -EnableConditionals -EnableLoops -EnableIncludes

        # Save generated document
        Set-Content -Path $OutputPath -Value $processed -Encoding UTF8
        Write-BuildLog "Generated enhanced document: $(Split-Path $OutputPath -Leaf)" -Level "Success"

        return $OutputPath
    }
    catch {
        Write-BuildLog "Enhanced document generation failed for $($TemplatePath): $_" -Level "Error"
        throw
    }
}

function Get-EnhancedTemplateVariables {
    <#
    .SYNOPSIS
    Generates comprehensive template variables with dynamic content
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$ProjectInfo,

        [Parameter(Mandatory = $true)]
        [hashtable]$BuildInfo,

        [Parameter(Mandatory = $true)]
        [string]$Language,

        [Parameter(Mandatory = $true)]
        [string]$OutputPath
    )

    $variables = @{
        # Basic project information
        ProjectName = $ProjectInfo.Name
        Version = $ProjectInfo.Version
        Description = $ProjectInfo.Description
        Author = if ($ProjectInfo.Author) { $ProjectInfo.Author } else { "ESC/POS Dummy Printer Project" }

        # Build information
        BuildDate = $BuildInfo.Date
        PackageSize = $BuildInfo.PackageSize
        FileCount = $BuildInfo.FileCount
        Configuration = if ($BuildInfo.Configuration) { $BuildInfo.Configuration } else { "Release" }

        # Language-specific content
        Language = $Language
        LanguageName = switch ($Language) {
            "ja" { "日本語" }
            "en" { "English" }
            default { $Language }
        }

        # Dynamic content generators
        FileStructureTable = Get-DynamicFileStructureTable -OutputPath (Split-Path $OutputPath -Parent | Split-Path -Parent) -Language $Language
        SystemRequirements = Get-LocalizedSystemRequirements -Language $Language
        QuickStartSteps = Get-LocalizedQuickStartSteps -Language $Language
        TroubleshootingSteps = Get-LocalizedTroubleshootingSteps -Language $Language
        ConfigurationExamples = Get-LocalizedConfigurationExamples -Language $Language

        # Timestamps and formatting
        CurrentDate = Get-Date -Format "yyyy-MM-dd"
        CurrentDateTime = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        CurrentYear = (Get-Date).Year

        # Navigation and links
        NavigationLinks = Get-NavigationLinks -Language $Language
        CrossReferences = Get-CrossReferences -Language $Language

        # Technical specifications
        TechnicalSpecs = Get-TechnicalSpecifications -ProjectInfo $ProjectInfo
        CompatibilityMatrix = Get-CompatibilityMatrix -Language $Language

        # Examples and code snippets
        CodeExamples = Get-LocalizedCodeExamples -Language $Language
        ConfigSnippets = Get-LocalizedConfigSnippets -Language $Language
    }

    return $variables
}

function Invoke-StandardVariableSubstitution {
    <#
    .SYNOPSIS
    Performs standard variable substitution in templates
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Template,

        [Parameter(Mandatory = $true)]
        [hashtable]$Variables
    )

    $processed = $Template

    # Replace variables in {{VariableName}} format
    foreach ($varName in $Variables.Keys) {
        $pattern = "{{$varName}}"
        $value = $Variables[$varName]
        if ($value -ne $null) {
            $processed = $processed -replace [regex]::Escape($pattern), $value
        }
    }

    return $processed
}

function Invoke-LanguageProcessing {
    <#
    .SYNOPSIS
    Processes language-specific content blocks
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Template,

        [Parameter(Mandatory = $true)]
        [string]$Language
    )

    $processed = $Template

    # Process language-specific blocks: {{#lang:ja}}content{{/lang:ja}}
    $languageBlockPattern = '\{\{#lang:([^}]+)\}\}(.*?)\{\{/lang:\1\}\}'
    $matches = [regex]::Matches($processed, $languageBlockPattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)

    foreach ($match in $matches) {
        $blockLang = $match.Groups[1].Value
        $content = $match.Groups[2].Value

        if ($blockLang -eq $Language) {
            # Keep content for matching language
            $processed = $processed -replace [regex]::Escape($match.Value), $content
        } else {
            # Remove content for non-matching language
            $processed = $processed -replace [regex]::Escape($match.Value), ""
        }
    }

    return $processed
}

function Invoke-TemplateConditionals {
    <#
    .SYNOPSIS
    Processes conditional blocks in templates
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Template,

        [Parameter(Mandatory = $true)]
        [hashtable]$Variables
    )

    $processed = $Template

    # Process conditional blocks: {{#if:VariableName}}content{{/if}}
    $conditionalPattern = '\{\{#if:([^}]+)\}\}(.*?)\{\{/if\}\}'
    $matches = [regex]::Matches($processed, $conditionalPattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)

    foreach ($match in $matches) {
        $varName = $match.Groups[1].Value
        $content = $match.Groups[2].Value

        if ($Variables.ContainsKey($varName) -and $Variables[$varName]) {
            # Keep content if variable exists and is truthy
            $processed = $processed -replace [regex]::Escape($match.Value), $content
        } else {
            # Remove content if variable doesn't exist or is falsy
            $processed = $processed -replace [regex]::Escape($match.Value), ""
        }
    }

    return $processed
}

function Invoke-TemplateLoops {
    <#
    .SYNOPSIS
    Processes loop blocks in templates
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Template,

        [Parameter(Mandatory = $true)]
        [hashtable]$Variables
    )

    $processed = $Template

    # Process loop blocks: {{#each:ArrayVariableName}}content with {{item}}{{/each}}
    $loopPattern = '\{\{#each:([^}]+)\}\}(.*?)\{\{/each\}\}'
    $matches = [regex]::Matches($processed, $loopPattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)

    foreach ($match in $matches) {
        $arrayVarName = $match.Groups[1].Value
        $itemTemplate = $match.Groups[2].Value

        if ($Variables.ContainsKey($arrayVarName) -and $Variables[$arrayVarName] -is [array]) {
            $expandedContent = ""
            foreach ($item in $Variables[$arrayVarName]) {
                $itemContent = $itemTemplate -replace '\{\{item\}\}', $item
                $expandedContent += $itemContent
            }
            $processed = $processed -replace [regex]::Escape($match.Value), $expandedContent
        } else {
            $processed = $processed -replace [regex]::Escape($match.Value), ""
        }
    }

    return $processed
}

function Invoke-TemplateIncludes {
    <#
    .SYNOPSIS
    Processes include directives in templates
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Template,

        [Parameter(Mandatory = $true)]
        [hashtable]$Variables
    )

    $processed = $Template

    # Process include directives: {{include:filename}}
    $includePattern = '\{\{include:([^}]+)\}\}'
    $matches = [regex]::Matches($processed, $includePattern)

    foreach ($match in $matches) {
        $includeName = $match.Groups[1].Value
        $includeContent = Get-IncludeContent -IncludeName $includeName -Variables $Variables

        $processed = $processed -replace [regex]::Escape($match.Value), $includeContent
    }

    return $processed
}

function Invoke-DynamicFunctions {
    <#
    .SYNOPSIS
    Processes dynamic function calls in templates
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Template,

        [Parameter(Mandatory = $true)]
        [hashtable]$Variables
    )

    $processed = $Template

    # Process dynamic functions: {{func:FunctionName(param1,param2)}}
    $functionPattern = '\{\{func:([^(]+)\(([^)]*)\)\}\}'
    $matches = [regex]::Matches($processed, $functionPattern)

    foreach ($match in $matches) {
        $functionName = $match.Groups[1].Value
        $params = $match.Groups[2].Value -split ','

        $result = Invoke-DynamicFunction -FunctionName $functionName -Parameters $params -Variables $Variables
        $processed = $processed -replace [regex]::Escape($match.Value), $result
    }

    return $processed
}

function Invoke-TemplateCleanup {
    <#
    .SYNOPSIS
    Cleans up any remaining template syntax
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Template
    )

    $processed = $Template

    # Remove any unreplaced template variables
    $processed = $processed -replace '\{\{[^}]+\}\}', '[Variable not defined]'

    # Clean up extra whitespace
    $processed = $processed -replace "`r`n`r`n`r`n", "`r`n`r`n"
    $processed = $processed -replace "`n`n`n", "`n`n"

    return $processed
}

#endregion

#region Special Document Generators

function New-FontInfoDocument {
    <#
    .SYNOPSIS
    Generates the font information document
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,

        [Parameter(Mandatory = $true)]
        [hashtable]$ProjectInfo,

        [Parameter(Mandatory = $true)]
        [hashtable]$BuildInfo
    )

    $fontsPath = Join-Path $OutputPath "fonts"
    Test-DirectoryPath -Path $fontsPath -CreateIfMissing -Description "Fonts directory"

    $fontInfo = @{
        RecommendedFonts = @(
            @{
                Name = "IPAexGothic"
                FileName = "ipaexg.ttf"
                URL = "https://moji.or.jp/ipafont/ipaex00401/"
                License = "IPA Font License Agreement v1.0"
                Description = "日本語ゴシック体フォント（推奨）"
            },
            @{
                Name = "IPAexMincho"
                FileName = "ipaexm.ttf"
                URL = "https://moji.or.jp/ipafont/ipaex00401/"
                License = "IPA Font License Agreement v1.0"
                Description = "日本語明朝体フォント"
            },
            @{
                Name = "Noto Sans CJK"
                FileName = "NotoSansCJK.ttc"
                URL = "https://www.google.com/get/noto/help/cjk/"
                License = "SIL Open Font License 1.1"
                Description = "Google製日本語フォント"
            }
        )
    }

    $markdown = @"
# フォント設定ガイド

このドキュメントでは、$($ProjectInfo.Name)で使用する日本語フォントの設定方法について説明します。

## 推奨フォント一覧

"@

    foreach ($font in $fontInfo.RecommendedFonts) {
        $markdown += @"

### $($font.Name)
- **ファイル名**: $($font.FileName)
- **入手先**: [$($font.URL)]($($font.URL))
- **ライセンス**: $($font.License)
- **説明**: $($font.Description)

"@
    }

    $markdown += @"

## インストール手順

### 1. フォントファイルのダウンロード
上記のURLからフォントファイルをダウンロードしてください。

### 2. フォントのインストール
1. ダウンロードしたフォントファイルを右クリック
2. "インストール" を選択
3. フォントがシステムにインストールされます

### 3. config.yml での設定
``````yaml
output:
  pdf:
    fontFamily: "IPA Gothic"  # インストールしたフォント名を指定
    fontSize: 9.0
``````

### 4. 設定の確認
```powershell
# テストプログラムでフォント表示を確認
.\bin\TestJapaneseFont.exe
```

## トラブルシューティング

### 文字化けが発生する場合
1. フォントが正しくインストールされているか確認
2. config.ymlのfontFamily設定を確認
3. フォント名の大文字・小文字を確認

### フォールバック設定
config.ymlで複数のフォントを指定することで、フォールバック機能を利用できます：

``````yaml
output:
  pdf:
    fontFamily: "IPA Gothic, MS Gothic, Meiryo"
``````

## ライセンス情報

各フォントの使用には、それぞれのライセンス条項に従う必要があります。
商用利用の場合は、各フォントのライセンス条項を必ず確認してください。

## システムフォントについて

Windowsにプリインストールされているフォントも使用できますが、
すべての環境で同じフォントが利用できるとは限りません。
確実な日本語表示のため、上記の推奨フォントのインストールを強く推奨します。

### 利用可能なシステムフォント
- MS Gothic
- MS PGothic
- Meiryo
- Yu Gothic

## サポート

フォント設定でお困りの場合は、TROUBLESHOOTING.mdを参照してください。
それでも解決しない場合は、以下の情報とともにサポートにお問い合わせください：

1. 使用しているWindowsのバージョン
2. インストールしようとしたフォント名
3. config.ymlの設定内容
4. エラーメッセージ（もしあれば）

---

*このドキュメントは$($ProjectInfo.Name) Version $($ProjectInfo.Version)向けに作成されました。*
*最終更新: $($BuildInfo.Date)*
"@

    $outputFile = Join-Path $fontsPath "FONT-INFO.md"
    Set-Content -Path $outputFile -Value $markdown -Encoding UTF8
    Write-BuildLog "Generated font information document: FONT-INFO.md" -Level "Success"
}

#endregion

#region Helper Functions

function Get-FileStructureTable {
    <#
    .SYNOPSIS
    Generates a file structure table for documentation
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath
    )

    return @"
```
dist/
├── bin/                    # 実行ファイル
│   ├── EscPosDummyPrinter.exe
│   ├── TestJapaneseFont.exe
│   ├── config.yml
│   └── App.config
├── scripts/                # 管理スクリプト
│   ├── Create-VirtualPrinter.ps1
│   ├── Remove-VirtualPrinter.ps1
│   ├── Test-VirtualPrinter.ps1
│   └── Run-As-Admin.bat
├── docs/                   # ドキュメント
│   ├── README.md
│   ├── USER-MANUAL.md
│   ├── TROUBLESHOOTING.md
│   └── CONFIG-REFERENCE.md
└── fonts/                  # フォント情報
    └── FONT-INFO.md
```
"@
}

function Get-SystemRequirementsText {
    return @"
- Windows 10/11 (x64)
- .NET Framework 4.8
- PowerShell 5.0+
- Generic/Text Only プリンタードライバー
"@
}

function Get-QuickStartSteps {
    return @"
1. 配布ファイルを任意のフォルダに解凍
2. 管理者権限でPowerShellを起動
3. scripts フォルダで仮想プリンター作成: `.\Create-VirtualPrinter.ps1`
4. bin フォルダでサーバー起動: `.\EscPosDummyPrinter.exe`
"@
}

#endregion

#region Default Document Templates

function Get-DefaultReadme {
    param($ProjectInfo, $BuildInfo)

    return @"
# $($ProjectInfo.Name)

バージョン: $($ProjectInfo.Version)
ビルド日: $($BuildInfo.Date)
パッケージサイズ: $($BuildInfo.PackageSize)

## 概要

$($ProjectInfo.Description)

## クイックスタート

$(Get-QuickStartSteps)

## ファイル構成

$(Get-FileStructureTable -OutputPath "")

## システム要件

$(Get-SystemRequirementsText)

## ドキュメント

- **USER-MANUAL.md**: 詳細な使用方法
- **TROUBLESHOOTING.md**: トラブルシューティング
- **CONFIG-REFERENCE.md**: 設定リファレンス
- **fonts/FONT-INFO.md**: フォント設定ガイド

## サポート

問題が発生した場合は、まずTROUBLESHOOTING.mdをご確認ください。

---

*パッケージに含まれるファイル数: $($BuildInfo.FileCount)*
"@
}

function Get-DefaultUserManual {
    param($ProjectInfo, $BuildInfo)

    return @"
# $($ProjectInfo.Name) ユーザーマニュアル

## セットアップ

### 1. ファイルの解凍
配布パッケージを任意のフォルダに解凍してください。

### 2. 仮想プリンターの作成
管理者権限でPowerShellを起動し、以下を実行：

```powershell
cd scripts
.\Create-VirtualPrinter.ps1
```

### 3. アプリケーションの起動
```powershell
cd ..\bin
.\EscPosDummyPrinter.exe
```

## 基本的な使用方法

### テスト印刷
```powershell
cd scripts
.\Test-VirtualPrinter.ps1
```

### 設定の変更
`bin/config.yml`ファイルを編集して設定を変更できます。

## よくある質問

### Q: プリンターが見つからないというエラーが出る
A: 仮想プリンターが正しく作成されているか確認してください。

### Q: 文字化けが発生する
A: fonts/FONT-INFO.mdを参照してフォントを設定してください。

## 詳細設定

詳細な設定については CONFIG-REFERENCE.md をご参照ください。
"@
}

function Get-DefaultTroubleshooting {
    param($ProjectInfo, $BuildInfo)

    return @"
# トラブルシューティング

## よくある問題

### プリンター関連

#### プリンターが見つからない
- 仮想プリンターが作成されているか確認
- 管理者権限でスクリプトを実行したか確認

#### 印刷データがサーバーに届かない
- サーバーが起動しているか確認
- ファイアウォール設定を確認

### アプリケーション関連

#### アプリケーションが起動しない
- .NET Framework 4.8がインストールされているか確認
- 必要なDLLファイルが存在するか確認

#### 文字化けが発生する
- フォント設定を確認 (fonts/FONT-INFO.md参照)
- エンコーディング設定を確認

## ログの確認

### アプリケーションログ
`logs/run.log` ファイルで詳細なログを確認できます。

### エラーコード

- **ERROR_001**: MSBuildが見つからない
- **ERROR_002**: 設定ファイルが読み込めない
- **ERROR_003**: ポートが使用中

## サポート

上記で解決しない場合は、以下の情報とともにお問い合わせください：

1. Windowsのバージョン
2. エラーメッセージ
3. ログファイルの内容
4. 実行した操作の詳細
"@
}

function Get-DefaultConfigReference {
    param($ProjectInfo, $BuildInfo)

    return @"
# 設定リファレンス

## config.yml設定項目

### network セクション
```yaml
network:
  bindAddress: 127.0.0.1    # バインドアドレス
  port: 9100               # 待ち受けポート
  maxConnections: 10       # 最大接続数
```

### output セクション
```yaml
output:
  outputDirectory: ./output  # PDF出力ディレクトリ
  pdf:
    pageWidthMm: 80.0       # PDF幅(mm)
    fontFamily: MS Gothic   # フォント
    fontSize: 9.0           # フォントサイズ
```

### logging セクション
```yaml
logging:
  logDirectory: ./logs      # ログ出力ディレクトリ
  logLevel: Info           # ログレベル
  enableConsoleOutput: true # コンソール出力
```

## 設定例

### 開発環境向け設定
```yaml
network:
  port: 9100
logging:
  logLevel: Debug
  enableConsoleOutput: true
```

### 本番環境向け設定
```yaml
network:
  port: 9100
  maxConnections: 50
logging:
  logLevel: Info
  enableConsoleOutput: false
output:
  outputDirectory: C:\ProductionOutput
```

## 環境変数

以下の環境変数で設定を上書きできます：

- `ESCPOS_PORT`: ネットワークポート
- `ESCPOS_OUTPUT_DIR`: 出力ディレクトリ
- `ESCPOS_LOG_LEVEL`: ログレベル
"@
}

function Get-GenericDocument {
    param($DocumentType, $ProjectInfo, $BuildInfo)

    return @"
# $DocumentType

このドキュメントは $($ProjectInfo.Name) Version $($ProjectInfo.Version) の一部です。

ビルド日: $($BuildInfo.Date)

詳細な情報については、その他のドキュメントをご参照ください。
"@
}

#endregion

# Add placeholder functions for compatibility
function New-LocalizedDefaultDocument { param($DocumentType, $OutputPath, $ProjectInfo, $BuildInfo, $Language) }
function New-ApiReferenceDocument { param($OutputPath, $ProjectInfo, $Language) }
function New-DeveloperGuideDocument { param($OutputPath, $ProjectInfo, $Language) }
function New-ArchitectureDocument { param($OutputPath, $ProjectInfo, $Language) }
function New-PerformanceGuideDocument { param($OutputPath, $ProjectInfo, $Language) }
function New-EnhancedFontInfoDocument { param($OutputPath, $ProjectInfo, $BuildInfo, $Language) }
function New-ChangelogDocument { param($OutputPath, $ProjectInfo, $BuildInfo, $Language) }
function New-LicenseDocument { param($OutputPath, $ProjectInfo, $Language) }
function Test-DocumentationQuality { param($OutputPath, $GeneratedFiles, $Languages) }
function Get-DynamicFileStructureTable { param($OutputPath, $Language) }
function Get-LocalizedSystemRequirements { param($Language) }
function Get-LocalizedQuickStartSteps { param($Language) }
function Get-LocalizedTroubleshootingSteps { param($Language) }
function Get-LocalizedConfigurationExamples { param($Language) }
function Get-NavigationLinks { param($Language) }
function Get-CrossReferences { param($Language) }
function Get-TechnicalSpecifications { param($ProjectInfo) }
function Get-CompatibilityMatrix { param($Language) }
function Get-LocalizedCodeExamples { param($Language) }
function Get-LocalizedConfigSnippets { param($Language) }
function Get-IncludeContent { param($IncludeName, $Variables) }
function Invoke-DynamicFunction { param($FunctionName, $Parameters, $Variables) }

# Export public functions
Export-ModuleMember -Function @(
    'New-DistributionDocuments',
    'New-DocumentFromTemplate',
    'New-DefaultDocument',
    'Invoke-TemplateProcessing',
    'New-FontInfoDocument',
    'New-CoreDocuments',
    'New-AdvancedDocuments',
    'New-SpecialDocuments',
    'New-MultiLanguageIndex',
    'New-EnhancedDocumentFromTemplate',
    'Get-EnhancedTemplateVariables',
    'Invoke-StandardVariableSubstitution',
    'Invoke-LanguageProcessing',
    'Invoke-TemplateConditionals',
    'Invoke-TemplateLoops',
    'Invoke-TemplateIncludes',
    'Invoke-DynamicFunctions',
    'Invoke-TemplateCleanup'
)
