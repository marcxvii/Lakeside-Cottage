param(
    [string]$Project = (Join-Path $PSScriptRoot '..\..\godot-lakeside'),
    [string]$Scenario = '',
    [string]$Output = '',
    [string]$Resolution = '1280x720',
    [ValidateSet('', 'high', 'balanced', 'low')]
    [string]$Quality = '',
    [int]$Frames = 0,
    [switch]$Hud,
    [switch]$ShowKnownWarnings
)
$ErrorActionPreference = 'Stop'

if ($Resolution -notmatch '^\d+x\d+$') { throw "Invalid -Resolution '$Resolution' (expected like 1280x720)" }

$projectPath = (Resolve-Path -LiteralPath $Project).Path
if (!(Test-Path -LiteralPath "$projectPath\project.godot")) { throw 'Missing project.godot' }

if ($Output) {
    $outDir = [System.IO.Path]::GetFullPath($Output)
} else {
    $outDir = Join-Path $env:TEMP ("Lakeside-" + [guid]::NewGuid().ToString('N'))
}
if (Test-Path -LiteralPath $outDir) { throw "Output directory already exists: $outDir" }

$shotNames = @('01-apartment', '02-quay-day', '03-quay-night', '04-quay-rain')
$scenarioPath = ''
if ($Scenario) {
    if (Test-Path -LiteralPath $Scenario) {
        $scenarioPath = (Resolve-Path -LiteralPath $Scenario).Path
    } elseif (Test-Path -LiteralPath (Join-Path $PSScriptRoot $Scenario)) {
        $scenarioPath = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot $Scenario)).Path
    } else {
        throw "Scenario not found: $Scenario"
    }
    $json = Get-Content -LiteralPath $scenarioPath -Raw | ConvertFrom-Json
    if ($json.PSObject.Properties['shots'] -and $json.shots) {
        $shotNames = @($json.shots | ForEach-Object { $_.name })
    }
}
if ($shotNames.Count -eq 0) { throw 'Scenario defines no shots' }
if ($Frames -le 0) { $Frames = [Math]::Max(240, 60 + 24 * $shotNames.Count) }

$options = @()
if ($Hud) { $options += '--hud' }
if ($Quality) { $options += '--quality'; $options += $Quality }
if ($scenarioPath) { $options += '--scenario'; $options += $scenarioPath }

$log = Join-Path $env:TEMP ("Lakeside-log-" + [guid]::NewGuid().ToString('N') + '.log')
$godotArgs = @(
    '--path', $projectPath,
    '--resolution', $Resolution,
    '--audio-driver', 'Dummy',
    '--script', (Join-Path $PSScriptRoot 'capture.gd'),
    '--quit-after', "$Frames",
    '--', $outDir
) + $options

$errLog = Join-Path $env:TEMP ("Lakeside-err-" + [guid]::NewGuid().ToString('N') + '.log')
$quotedArgs = $godotArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
$proc = Start-Process -FilePath 'cmd.exe' -ArgumentList ('/c godot ' + ($quotedArgs -join ' ')) -Wait -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError $errLog
$code = $proc.ExitCode
if (Test-Path -LiteralPath $errLog) {
    Add-Content -LiteralPath $log -Value (Get-Content -LiteralPath $errLog -Raw) -Encoding UTF8
    Remove-Item -LiteralPath $errLog -Force
}

# Collapse the noisy cosmo_tree_gen UID-fallback warning blocks (kept in capture.log).
$filtered = 0
$skipWarningBlock = $false
foreach ($line in (Get-Content -LiteralPath $log -ErrorAction SilentlyContinue)) {
    if ($line -match '^WARNING: res://addons/cosmo_tree_gen/.*invalid UID') {
        $skipWarningBlock = $true
        $filtered += 1
        continue
    }
    if ($skipWarningBlock) {
        if ($line -match '^\s' -or $line -eq '') {
            $filtered += 1
            continue
        }
        $skipWarningBlock = $false
    }
    Write-Output $line
}
if ($filtered -gt 0) {
    Write-Output "Filtered $filtered lines of known cosmo_tree_gen UID warnings (full log: $log)"
}

Copy-Item -LiteralPath $log -Destination (Join-Path $outDir 'capture.log') -Force
if ($code -ne 0) { throw "Godot failed ($code). Log: $log" }

foreach ($name in $shotNames) {
    $png = Join-Path $outDir "$name.png"
    if (!(Test-Path -LiteralPath $png) -or (Get-Item -LiteralPath $png).Length -eq 0) {
        throw "Missing or empty capture: $name (log: $log)"
    }
}

$captureLines = Select-String -LiteralPath $log -Pattern '^CAPTURE '
if ($captureLines.Count -ne $shotNames.Count) {
    throw "Expected $($shotNames.Count) captures, found $($captureLines.Count) (log: $log)"
}
$errLines = Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error|Shader compilation failed|ERROR:' | Where-Object { $_.Line -notmatch '^ERROR: \d+ resources still in use at exit' }
if ($errLines) {
    $errLines | ForEach-Object { Write-Host $_.Line }
    throw "Godot log contains errors: $log"
}
$exitLeaks = Select-String -LiteralPath $log -Pattern '^ERROR: \d+ resources still in use at exit'
if ($exitLeaks -and $ShowKnownWarnings) { $exitLeaks | ForEach-Object { Write-Output $_.Line } }
Write-Output "Screenshots saved to $outDir"
