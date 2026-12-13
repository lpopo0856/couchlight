# SPDX-License-Identifier: GPL-3.0-or-later
# Languages for everything a user sees. Strings live in lang\<code>.json; English fills in any missing key.
# The choice ('auto' follows Windows) is stored per user in the profile folder as language.txt.
$script:Languages = [ordered]@{ 'en' = 'English'; 'zh-TW' = '繁體中文'; 'zh-CN' = '简体中文'; 'ja' = '日本語'; 'ko' = '한국어' }
$script:LangDir = Join-Path (Split-Path $PSScriptRoot -Parent) 'lang'
$script:Strings = $null

# Windows display language -> one of ours. Traditional Chinese for TW/HK/MO and zh-Hant, Simplified for other Chinese.
function Resolve-Language([string]$Choice, [string]$Culture) {
    if ($Choice -and $script:Languages.Contains($Choice)) { return $Choice }
    switch -Regex ($Culture) {
        '^zh-(TW|HK|MO)$|^zh-Hant' { return 'zh-TW' }
        '^zh' { return 'zh-CN' }
        '^ja' { return 'ja' }
        '^ko' { return 'ko' }
        default { return 'en' }
    }
}

function Get-LanguageFile {
    $dir = if ($script:homeDir) { $script:homeDir } else { Join-Path $env:LOCALAPPDATA 'Couchlight' }
    Join-Path $dir 'language.txt'
}

function Get-LanguageChoice {
    $file = Get-LanguageFile
    $choice = if (Test-Path -LiteralPath $file) { (Get-Content -LiteralPath $file -Raw).Trim() } else { '' }
    if ($script:Languages.Contains($choice)) { $choice } else { 'auto' }
}

function Set-LanguageChoice([string]$Choice) {
    if ($Choice -ne 'auto' -and !$script:Languages.Contains($Choice)) { throw "Unknown language: $Choice" }
    $file = Get-LanguageFile
    [void][IO.Directory]::CreateDirectory((Split-Path $file -Parent))
    Set-Content -LiteralPath $file -Value $Choice -Encoding utf8
    Initialize-Language
}

function Read-LanguageTable([string]$Code) {
    $file = Join-Path $script:LangDir "$Code.json"
    if (Test-Path -LiteralPath $file) { Get-Content -LiteralPath $file -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable } else { @{} }
}

function Initialize-Language {
    $script:Lang = Resolve-Language (Get-LanguageChoice) (Get-UICulture).Name
    $script:Fallback = Read-LanguageTable 'en'
    $script:Strings = if ($script:Lang -eq 'en') { $script:Fallback } else { Read-LanguageTable $script:Lang }
    $file = Get-LanguageFile
    $script:LangStamp = if (Test-Path -LiteralPath $file) { (Get-Item -LiteralPath $file).LastWriteTimeUtc } else { [datetime]::MinValue }
}

# True when another Couchlight window changed the language since this process loaded it.
function Test-LanguageChanged {
    $file = Get-LanguageFile
    $stamp = if (Test-Path -LiteralPath $file) { (Get-Item -LiteralPath $file).LastWriteTimeUtc } else { [datetime]::MinValue }
    $stamp -ne $script:LangStamp
}

# T 'key' [format arguments...]
function T([string]$Key) {
    if ($null -eq $script:Strings) { Initialize-Language }
    $text = $script:Strings[$Key]
    if ($null -eq $text) { $text = $script:Fallback[$Key] }
    if ($null -eq $text) { $text = $Key }
    if ($args.Count) { [string]::Format($text, [object[]]$args) } else { $text }
}

# A UI font that covers the current language's script.
function Get-UiFontName {
    if ($null -eq $script:Strings) { Initialize-Language }
    switch ($script:Lang) {
        'zh-TW' { 'Microsoft JhengHei UI' }
        'zh-CN' { 'Microsoft YaHei UI' }
        'ja'    { 'Yu Gothic UI' }
        'ko'    { 'Malgun Gothic' }
        default { 'Segoe UI' }
    }
}

# Help file for the current language, falling back to English.
function Get-ReadmePath([string]$Root) {
    if ($null -eq $script:Strings) { Initialize-Language }
    $name = if ($script:Lang -eq 'en') { 'README.md' } else { "README.$($script:Lang).md" }
    $path = Join-Path $Root $name
    if (Test-Path -LiteralPath $path) { $path } else { Join-Path $Root 'README.md' }
}

# Globe picture for language menus, from the Windows icon font, so it reads the same in every language.
function New-GlobeImage([int]$Size = 16, $Color = $null) {
    Add-Type -AssemblyName System.Drawing
    if (!$Color) { $Color = [Drawing.SystemColors]::ControlText }
    $bmp = [Drawing.Bitmap]::new($Size, $Size)
    $g = [Drawing.Graphics]::FromImage($bmp)
    try {
        $g.TextRenderingHint = [Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $font = [Drawing.Font]::new((Get-GlobeFontName), [single]($Size * 0.72), [Drawing.GraphicsUnit]::Pixel)
        $brush = [Drawing.SolidBrush]::new($Color)
        $fmt = [Drawing.StringFormat]::new(); $fmt.Alignment = 'Center'; $fmt.LineAlignment = 'Center'
        $g.DrawString([string][char]0xE774, $font, $brush, [Drawing.RectangleF]::new(0, 0, $Size, $Size), $fmt)
        $font.Dispose(); $brush.Dispose()
    } finally { $g.Dispose() }
    $bmp
}

function Get-GlobeFontName {
    Add-Type -AssemblyName System.Drawing
    $installed = [Drawing.Text.InstalledFontCollection]::new().Families.Name
    if ($installed -contains 'Segoe Fluent Icons') { 'Segoe Fluent Icons' } else { 'Segoe MDL2 Assets' }
}

# "Language" in all five languages, for tooltips next to the globe.
function Get-LanguageTooltip { 'Language · 語言 · 语言 · 言語 · 언어' }
