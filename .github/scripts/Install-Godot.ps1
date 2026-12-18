#Requires -Version 7.0
# Portable Windows editor and the three release templates used by the workflow.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Directory)

$ErrorActionPreference = 'Stop'
$version = '4.7.1'
$name = "Godot_v$version-stable"
$source = "https://github.com/godotengine/godot-builds/releases/download/$version-stable"
$root = [IO.Directory]::CreateDirectory($Directory).FullName
$editor = [IO.Directory]::CreateDirectory("$root/godot").FullName
$templates = [IO.Directory]::CreateDirectory("$editor/editor_data/export_templates/$version.stable").FullName

function Expand-GodotAsset {
    param([string]$Asset, [string]$Sha512, [string]$Destination, [string[]]$Entries)
    $path = Join-Path $root $Asset
    if (!(Test-Path -LiteralPath $path)) {
        curl.exe --fail --location --silent --show-error --retry 3 --connect-timeout 30 --output $path "$source/$Asset"
        if ($LASTEXITCODE) { throw "Failed to download $Asset" }
    }
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA512).Hash -ne $Sha512) {
        throw "SHA-512 mismatch for $Asset"
    }
    $zip = [IO.Compression.ZipFile]::OpenRead($path)
    try {
        foreach ($entryName in $Entries) {
            $entry = $zip.GetEntry($entryName)
            if (!$entry) { throw "Missing $entryName in $Asset" }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $Destination $entry.Name), $true)
        }
    } finally {
        $zip.Dispose()
    }
}

# Pinned from the matching godot-builds release's SHA512-SUMS.txt.
Expand-GodotAsset -Asset "$($name)_win64.exe.zip" -Destination $editor -Entries @(
    "$($name)_win64.exe", "$($name)_win64_console.exe"
) -Sha512 'a6b02c527c18ba9936e63562032701432b2dc57d98d6483ceaccb00fe14af16af5773ae8a55e7b4d614edf121c4d9e420d870f804edb1dac16362298a01ce6c4'
Expand-GodotAsset -Asset "$($name)_export_templates.tpz" -Destination $templates -Entries @(
    'templates/windows_release_x86_64.exe', 'templates/windows_release_x86_64_console.exe',
    'templates/linux_release.x86_64', 'templates/web_nothreads_release.zip',
    'templates/icudt_godot.dat'
) -Sha512 'afcc83d8d3d298038f19c58744a0d660fa75dd4baa33cb55d1011bb2565a2a8c2381728924564cb909e37c205a23f21b521b23bd057993afd43ae4da0b2f9d47'

[IO.File]::WriteAllText("$editor/_sc_", '')
$engine = Join-Path $editor "$($name)_win64_console.exe"
$actual = & $engine --version
if ($LASTEXITCODE -or !$actual.StartsWith("$version.stable.official.")) {
    throw "Unexpected Godot version: $actual"
}
Write-Host "Godot $actual"
$engine
