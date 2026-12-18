# PowerShell 7. Use the same Godot version for import and export templates.
[CmdletBinding()]
param(
    [string]$Godot = 'Godot_v4.7.1-stable_win64_console.exe',
    [string]$OutputDirectory = (Join-Path $PSScriptRoot '../build'),
    [uri]$SourceUrl
)
$ErrorActionPreference = 'Stop'
$engine = (Get-Command $Godot -CommandType Application -TotalCount 1).Source
$base = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$release = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
$tempRoot = (Resolve-Path -LiteralPath ([IO.Path]::GetTempPath())).Path
$tempPath = Join-Path $tempRoot ('Ageis-Export-' + [guid]::NewGuid().ToString('N'))
$stage = Join-Path $tempPath 'project'
$out = Join-Path $tempPath 'artifacts'
$windows = '星轨协议-试玩版-Windows.zip'

function Invoke-FlightExport {
    param([string]$Label, [string[]]$Flags)
    $log = Join-Path $tempPath "$Label.log"
    $stdout = Join-Path $tempPath "$Label.stdout"
    & $engine --headless --path $stage --log-file $log @Flags *> $stdout
    $code = $LASTEXITCODE
    $lines = @(Get-Content -LiteralPath $log,$stdout -Encoding UTF8)
    $issues = @($lines | Where-Object { $_ -match 'ERROR:|SCRIPT ERROR|WARNING:' } | Select-Object -Unique)
    if ($issues.Count) { $issues | Select-Object -First 10 | Write-Host }
    if ($code -or ($issues -match 'ERROR:|SCRIPT ERROR')) {
        $lines | Select-Object -Last 12 | Write-Host
        throw "$Label failed (exit $code)"
    }
    Write-Host "$Label finished"
}

function New-FlightZip {
    param([string]$File, [IO.FileInfo[]]$Items)
    $archive = [IO.Compression.ZipFile]::Open($File, 'Create')
    try {
        foreach ($item in $Items) {
            $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $item.FullName, $item.Name, 'Optimal')
        }
    } finally {
        $archive.Dispose()
    }
    $test = [IO.Compression.ZipFile]::OpenRead($File)
    try {
        if ($test.Entries.Count -ne $Items.Count) { throw "Incomplete archive $File" }
        foreach ($item in $Items) {
            $entry = $test.GetEntry($item.Name)
            if ($entry.Length -ne $item.Length) { throw "Wrong size in $File for $item" }
            $stream = $entry.Open()
            try {
                $archived = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash
                if ((Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash -ne $archived) {
                    throw "Checksum error in $File for $item"
                }
            } finally { $stream.Dispose() }
        }
    } finally { $test.Dispose() }
}

try {
    foreach ($folder in $stage,$out) { $null = [IO.Directory]::CreateDirectory($folder) }
    # Only game sources and production resources enter the build. Never stage
    # editor caches, local profiles, automated tests or developer materials.
    Copy-Item -Recurse -LiteralPath "$base/src","$base/assets" -Destination $stage
    Copy-Item -LiteralPath "$base/ship_icon.png","$base/ship_icon.png.import","$base/project.godot","$base/export_presets.cfg" -Destination $stage
    $version = (Select-String -LiteralPath "$stage/project.godot" -Pattern '^config/version="([^"]+)"').Matches[0].Groups[1].Value
    $presets = Get-Content -LiteralPath "$stage/export_presets.cfg" -Raw -Encoding UTF8
    if (($presets -split '(?m)^platform=').Count -ne 2 -or !$presets.Contains('platform="Windows Desktop"') -or
        !$presets.Contains('binary_format/architecture="x86_64"') -or
        !$presets.Contains('binary_format/embed_pck=true') -or
        !$presets.Contains('application/file_version="' + $version + '.0"') -or
        !$presets.Contains('application/product_version="' + $version + '.0"')) {
        throw "Expected an embedded Windows x86_64 preset with file and product version $version.0."
    }
    Invoke-FlightExport -Label 'Import' -Flags @('--import')
    Invoke-FlightExport -Label 'Windows' -Flags @('--export-release','Windows Desktop',"$out/星轨协议.exe")
    $log = Join-Path $tempPath 'smoke.log'
    $process = Start-Process -FilePath "$out/星轨协议.exe" -ArgumentList @('--headless','--quit-after','10','--log-file',('"' + $log + '"')) -WindowStyle Hidden -WorkingDirectory $out -PassThru
    if (!$process.WaitForExit(60000)) { $process.Kill(); throw 'Packaged game did not exit in time' }
    $smoke = Get-Content -Raw -LiteralPath $log
    if ($process.ExitCode -or $smoke -notmatch 'Godot Engine' -or $smoke -match 'ERROR:|WARNING:|SCRIPT ERROR') {
        Write-Host $smoke
        throw 'Windows smoke test failed'
    }

    $guide = Get-Content -LiteralPath "$base/docs/试玩说明.md" -Raw -Encoding UTF8
    if ($SourceUrl) {
        $guide += "`n本次构建的完整源码 / Corresponding source`n$($SourceUrl.AbsoluteUri)`n"
    }
    $guide = $guide -replace '(?m)^#+ ','' -replace '\*\*','' -replace '\r?\n',[Environment]::NewLine
    [IO.File]::WriteAllText("$out/试玩说明.txt", $guide, [Text.UTF8Encoding]::new($true))
    Copy-Item -LiteralPath "$base/LICENSE" -Destination "$out/LICENSE.txt"
    Copy-Item -LiteralPath "$base/docs/licenses/GODOT_LICENSE.txt","$base/docs/licenses/GODOT_COPYRIGHT.txt" -Destination $out
    $license = Get-Content -LiteralPath "$base/assets/fonts/OFL.txt" -Raw -Encoding UTF8
    [IO.File]::WriteAllText("$out/OFL.txt", "Flight Lab CN is a renamed subset of Source Han Sans CN Medium 2.005." + [Environment]::NewLine + $license)

    $files = '星轨协议.exe','试玩说明.txt','LICENSE.txt','OFL.txt','GODOT_LICENSE.txt','GODOT_COPYRIGHT.txt'
    $items = foreach ($name in $files) { Get-Item -LiteralPath (Join-Path $out $name) }
    New-FlightZip -File "$out/$windows" -Items $items
    $sums = foreach ($file in $windows,'星轨协议.exe') {
        (Get-FileHash -LiteralPath "$out/$file" -Algorithm SHA256).Hash.ToLowerInvariant() + '  ' + $file
    }
    [IO.File]::WriteAllLines("$out/SHA256SUMS.txt", [string[]]$sums)
    $null = [IO.Directory]::CreateDirectory($release)
    if ($release -eq (Join-Path $base "build")) { [IO.File]::WriteAllText("$release/.gdignore", "") }
    Get-ChildItem -LiteralPath $out -File | Copy-Item -Destination $release -Force
    foreach ($item in Get-ChildItem -LiteralPath $out -Recurse -File) {
        $dst = Join-Path $release ([IO.Path]::GetRelativePath($out, $item.FullName))
        if ((Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath $item.FullName).Hash) { throw "Bad copy to $dst" }
    }
    Write-Host "Windows startup and SHA-256 checks passed. Packages at $release"
    Get-ChildItem -LiteralPath $release -File | Select-Object Name,Length
} finally {
    if (Test-Path -LiteralPath $tempPath) {
        $resolved = (Resolve-Path -LiteralPath $tempPath).Path
        if ($resolved -eq $tempPath -and (Split-Path $resolved -Parent) -eq $tempRoot.TrimEnd('\','/') -and
            (Split-Path $resolved -Leaf) -match '^Ageis-Export-[a-f0-9]{32}$') {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}

