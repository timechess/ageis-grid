#Requires -Version 7.0
[CmdletBinding()]
param(
    [string]$Godot = 'Godot_v4.7.1-stable_win64_console.exe',
    [string]$OutputDirectory = (Join-Path $PSScriptRoot '../build'),
    [uri]$SourceUrl,
    [switch]$Itch,
    [ValidateSet('Windows','Linux','Web')][string[]]$Platforms = @('Windows','Linux','Web')
)
$ErrorActionPreference = 'Stop'
$engine = (Get-Command $Godot -CommandType Application -TotalCount 1).Source
$python = if ($IsWindows) { 'python' } else { 'python3' }
$arguments = @("$PSScriptRoot/export.py", '--godot', $engine, '--output', $OutputDirectory, '--platforms') + $Platforms
if ($Itch) { $arguments += '--itch' }
if ($SourceUrl) { $arguments += @('--source-url', $SourceUrl.AbsoluteUri) }
& $python @arguments
if ($LASTEXITCODE) { throw "Game export failed with exit code $LASTEXITCODE" }
