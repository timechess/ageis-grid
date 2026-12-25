#Requires -Version 7.0
# Portable Windows editor and the three release templates used by the workflow.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Directory)

$ErrorActionPreference = 'Stop'
$version = '4.8'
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
) -Sha512 '77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a'
Expand-GodotAsset -Asset "$($name)_export_templates.tpz" -Destination $templates -Entries @(
    'templates/windows_release_x86_64.exe', 'templates/windows_release_x86_64_console.exe',
    'templates/linux_release.x86_64', 'templates/web_nothreads_release.zip',
    'templates/icudt_godot.dat'
) -Sha512 '1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307'

[IO.File]::WriteAllText("$editor/_sc_", '')
$engine = Join-Path $editor "$($name)_win64_console.exe"
$actual = & $engine --version
if ($LASTEXITCODE -or !$actual.StartsWith("$version.stable.official.")) {
    throw "Unexpected Godot version: $actual"
}
Write-Host "Godot $actual"
$engine
