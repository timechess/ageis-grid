# Windows / Godot 4.8. Tests use disposable saves and no private tools.
[CmdletBinding()]
param(
    [string]$Godot = 'Godot_v4.8-stable_win64_console.exe',
    [switch]$Graphics,
    [switch]$SkipImport,
    [string]$DamageLog,
    [string[]]$Suite,
    [string[]]$Group,
    [switch]$List,
    [ValidateRange(1,100000)][int]$Runs = 60,
    [int]$Seed = 20261222,
    [string]$CurveCsv
)
$ErrorActionPreference = 'Stop'
$base = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
# A suite has exactly one owner. Graphics changes the available backends,
# not the test category. The default regression excludes simulation studies.
$groups = [ordered]@{
    Core = @(
        'CombatOrders','Pact','PortRules','RuleSource','TextConsistency','SchemaCoverage','Power','LivePower','Relay','Review','Trigger','Value',
        'Archive','Dock','Market','ModeFlow','Modes','Session','StrategyRecords','Voyage',
        'Boss','Duel','Endurance','Fleet','NewFleet','Passage','Sector','BossTrace',
        'Control','Flight','PilotInput','Rebound','Style','Pilot','Visual','Signal','Music','Interface','Render','Shutdown'
    )
    Coop = 'Feed','StrategyDraft','Room','Peers'
    AI = @('Autopilot')
    Balance = 'Output','Curve'
}
$gpuOnly = 'Render','Interface','Shutdown'
$scenes = @(Get-ChildItem -LiteralPath "$base/tests" -Recurse -Filter '*Checks.tscn' -File | Sort-Object FullName)
$available = @($scenes.BaseName -replace 'Checks$','') + 'BossTrace','Room','Peers','Curve'
$declared = @($groups.Values | ForEach-Object { $_ })
$diff = @(Compare-Object $available $declared)
if ($diff.Count -or ($declared | Group-Object | Where-Object Count -gt 1)) {
    throw "Test groups must match the available suites exactly once. Check: $($diff.InputObject -join ', ')"
}
if ($Suite -and $Group) { throw 'Choose either -Group or -Suite.' }
if ($Suite) {
    $selected = @(($Suite -split ',').Trim() | Sort-Object -Unique)
} else {
    $requested = if ($Group) { ($Group -split ',').Trim() } elseif ($List) {
        $groups.Keys
    } elseif ($CurveCsv -or $PSBoundParameters.ContainsKey('Runs') -or $PSBoundParameters.ContainsKey('Seed')) {
        'Balance'
    } elseif ($DamageLog) { 'Balance' } else { 'Core','Coop','AI' }
    $selected = @(foreach ($key in $requested) {
        if (-not $groups.Contains($key)) { throw "Unknown group '$key'. Choose Core, Coop, AI or Balance." }
        $groups[$key] | Where-Object { $List -or $Graphics -or $_ -notin $gpuOnly }
    }) | Sort-Object -Unique
}
$unknown = @($selected | Where-Object { $_ -notin $available -or (-not $Graphics -and -not $List -and $_ -in $gpuOnly) })
if (-not $selected -or $unknown.Count) { throw "Unknown or unavailable suite '$($unknown -join ', ')'. Use -List or -Graphics." }
if ($DamageLog -and 'Output' -notin $selected) { throw '-DamageLog requires Output.' }
if (($CurveCsv -or $PSBoundParameters.ContainsKey('Runs') -or $PSBoundParameters.ContainsKey('Seed')) -and 'Curve' -notin $selected) {
    throw 'Curve options require -Group Balance or -Suite Curve.'
}
foreach ($key in $groups.Keys) {
    $members = @($groups[$key] | Where-Object { $_ -in $selected })
    if ($members.Count) { Write-Host ("{0} ({1})  {2}" -f $key,$members.Count,($members -join ', ')) }
}
if ($List) {
    Write-Host "Default: Core + Coop + AI. Requires -Graphics: $($gpuOnly -join ', ')."
    return
}
$engine = (Get-Command $Godot -CommandType Application -TotalCount 1).Source
# Register the native peer before the first headless editor scan.
$extensions = Join-Path $base '.godot/extension_list.cfg'
if (-not (Test-Path -LiteralPath $extensions)) {
    $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $extensions))
    [IO.File]::WriteAllText($extensions, "res://addons/webrtc_native/webrtc_native.gdextension`n")
}
$tempRoot = (Resolve-Path -LiteralPath ([IO.Path]::GetTempPath())).Path
$tempPath = Join-Path $tempRoot ("Ageis-Check-" + [guid]::NewGuid().ToString('N'))
$null = [IO.Directory]::CreateDirectory($tempPath)
$video = @('--audio-driver','Dummy','--rendering-method','gl_compatibility','--resolution','1920x1080','--position','-3200,-1800','--disable-vsync')

function Invoke-FlightCheck {
    param([string]$Label, [string[]]$Flags, [string]$Finish)
    $log = Join-Path $tempPath "$Label.log"
    $stdout = Join-Path $tempPath "$Label.stdout"
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $oldData = $env:APPDATA
    try {
        if ($IsWindows -and $Label -eq 'Shutdown') {
            # Boot the actual game scene with a saved, non-default window.
            # Neither a muted personal profile nor a local save may affect it.
            $env:APPDATA = Join-Path $tempPath 'profile'
            $game = (Select-String -LiteralPath "$base/project.godot" '^config/name="([^"]+)"').Matches[0].Groups[1].Value
            $user = [IO.Directory]::CreateDirectory("$env:APPDATA/Godot/app_userdata/$game").FullName
            [IO.File]::WriteAllLines("$user/settings.cfg", @('[display]','width=960','language="en"'))
            $Flags += @('--','restored-window')
        }
        & $engine --path $base --log-file $log @Flags *> $stdout
        $code = $LASTEXITCODE
    } finally {
        $env:APPDATA = $oldData
    }
    Write-Verbose ("{0} {1:F2}s" -f $Label, $watch.Elapsed.TotalSeconds)
    $lines = @(Get-Content -LiteralPath $log -Encoding UTF8)
    $problems = @($lines + (Get-Content -LiteralPath $stdout) | Where-Object { $_ -match 'ERROR:|WARNING:|SCRIPT ERROR|^Fail:' })
    if ($code -ne 0 -or $problems.Count -or ($Finish -and -not ($lines -match $Finish))) {
        $problems | Select-Object -First 8 | Write-Host
        $lines | Select-Object -Last 8 | Write-Host
        throw "$Label did not finish cleanly (exit $code)"
    }
    $lines | Where-Object { $_ -match ' checks:? |^Frame |^Mixer|^Pilot range:|^Range ' } | Write-Host
    return $log
}

try {
    if (-not $SkipImport) {
        $null = Invoke-FlightCheck -Label 'Import' -Flags @('--headless','--import')
    }
    $total = 0
    if (-not $scenes.Count) { throw 'No test scenes found.' }
    foreach ($scene in $scenes) {
        $case = $scene.BaseName -replace 'Checks$',''
        if ($case -notin $selected -or $case -eq 'Session') { continue }
        $path = [IO.Path]::GetRelativePath($base, $scene.FullName).Replace('\','/')
        $flags = if ($Graphics -and $case -in 'Render','Signal','Interface','Shutdown','Feed') { $video } else { @('--headless') }
        # The mixer captures six seconds of wall time. An empty viewport
        # runs much faster than the gameplay renderer without a cap.
        if ($case -eq 'Signal' -and $Graphics) { $flags += @('--max-fps','120') }
        # GPU capture also waits on actual rendered frames under load.
        $limit = if ($case -eq 'Render') { '9000' } else { '3000' }
        $flags = @($flags) + @('--quit-after',$limit,"res://$path")
        $pattern = "^$case checks:? ([1-9][0-9]*) failures:? 0$"
        $log = Invoke-FlightCheck -Label $case -Flags $flags -Finish $pattern
        $summary = Select-String -LiteralPath $log -Pattern $pattern | Select-Object -Last 1
        $total += [int]$summary.Matches[0].Groups[1].Value
    }
    if ('Session' -in $selected) {
        # These two processes share only a version-scoped disposable save.
        $checkpoint = Join-Path $tempPath 'session'
        $null = [IO.Directory]::CreateDirectory($checkpoint)
        foreach ($part in 'save','load') {
            $flags = @('--headless','--quit-after','500','res://tests/campaign/SessionChecks.tscn','--',"part=$part","folder=$checkpoint")
            $pattern = '^Session checks: ([1-9][0-9]*) failures: 0$'
            $log = Invoke-FlightCheck -Label "Session-$part" -Flags $flags -Finish $pattern
            $summary = Select-String -LiteralPath $log -Pattern $pattern | Select-Object -Last 1
            $total += [int]$summary.Matches[0].Groups[1].Value
        }
    }
    if ('Room' -in $selected) {
        $pattern = '^Room checks: ([1-9][0-9]*) failures: 0$'
        $log = Invoke-FlightCheck -Label 'Room' -Flags @('--headless','--script','res://tests/coop/RoomCheck.gd') -Finish $pattern
        $total += [int](Select-String -LiteralPath $log -Pattern $pattern).Matches[0].Groups[1].Value
    }
    if ('Peers' -in $selected) {
        foreach ($check in 'Radio','Directory','Lobby','Party','Volley','Network') {
            $flags = @('--headless','--max-fps','120','--quit-after','5000','--script',"res://tests/coop/$($check)Check.gd")
            $null = Invoke-FlightCheck -Label $check -Flags $flags -Finish '^PASS '
            if ($check -eq 'Radio') {
                $null = Invoke-FlightCheck -Label 'RetryRadio' -Flags ($flags + @('--','retry')) -Finish '^PASS '
            }
            if ($check -eq 'Directory') {
                $null = Invoke-FlightCheck -Label 'AutoDirectory' -Flags ($flags + @('--','auto')) -Finish '^PASS '
            }
        }
        Write-Host "Eight LAN and WebRTC checks passed."
    }
    if ('BossTrace' -in $selected) {
        $trace = Invoke-FlightCheck -Label 'BossTrace' -Flags @('--headless','--quit-after','60','res://tests/combat/BossTrace.tscn','--','feedback') -Finish '^Boss trace failures: 0$'
        $windows = @(Select-String -LiteralPath $trace -Pattern '^CLOCK,').Count
        if ($windows -ne 21) { throw "Expected 21 combat windows, got $windows." }
        Write-Host "$windows short boss combat traces verified."
    }
    if ('Curve' -in $selected) {
        $csv = Join-Path $tempPath 'curve.csv'
        $flags = @('--headless','--script','res://tests/balance/CurveStudy.gd','--',"runs=$Runs","seed=$Seed","out=$csv")
        $log = Invoke-FlightCheck -Label 'Curve' -Flags $flags -Finish '^CURVE complete '
        Get-Content -LiteralPath $log -Encoding UTF8 | Where-Object { $_ -match '^CURVE ' } | Write-Host
        if (([IO.File]::ReadLines($csv) | Measure-Object).Count -ne 1+15*$Runs) { throw 'Incomplete curve data.' }
        if ($CurveCsv) { Copy-Item -LiteralPath $csv -Destination $CurveCsv -Force }
    }
    if ($DamageLog) {
        Copy-Item -LiteralPath "$tempPath/Output.log" -Destination $DamageLog -Force
    }
    $count = @($selected | Where-Object { $_ -notin 'BossTrace','Peers','Curve' }).Count
    if ($count) { Write-Host "$total checks passed in $count suites." }
} finally {
    if (Test-Path -LiteralPath $tempPath) {
        $resolved = (Resolve-Path -LiteralPath $tempPath).Path
        if ($resolved -eq $tempPath -and (Split-Path $resolved -Parent) -eq $tempRoot.TrimEnd('\','/') -and
            (Split-Path $resolved -Leaf) -match '^Ageis-Check-[a-f0-9]{32}$') {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
