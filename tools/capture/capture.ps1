param(
    [ValidateSet('save','story','all')][string]$Regression,
    [string]$Project = (Join-Path $PSScriptRoot '..\..\godot-lakeside'),
    [string]$Scenario, [string]$Output, [string]$Resolution = '1280x720',
    [ValidateSet('high','balanced','low')][string]$Quality,
    [ValidateRange(0,100000)][int]$Frames = 0,
    [switch]$Hud, [switch]$ShowKnownWarnings,
    [ValidateSet('quick','world','all')][string]$Suite,
    [switch]$AllQualities, [switch]$Fixed,
    [ValidateRange(0,3600)][int]$Samples = 0,
    [ValidateRange(0,30)][int]$VideoSeconds = 0,
    [string]$Before, [double]$MaxRmse = -1, [double]$MinFps = 0,
    [string]$Godot = 'godot'
)
$ErrorActionPreference = 'Stop'
if ($Regression) {
    foreach ($key in $PSBoundParameters.Keys) {
        if ($key -notin 'Regression','Project','Godot','Output') { throw "Cannot combine -Regression with -$key" }
    }
    $options = @($Regression,'--project',(Resolve-Path -LiteralPath $Project).Path,'--godot',$Godot)
    if ($Output) { $options += @('--output',$Output) }
    & python -B -X utf8 "$PSScriptRoot\regression.py" @options
    if ($LASTEXITCODE -ne 0) { throw "Regression failed ($LASTEXITCODE)" }
    return
}
$options = @('run','--project',(Resolve-Path -LiteralPath $Project).Path,'--resolution',$Resolution,
    '--godot',$Godot,'--samples',"$Samples",'--video',"$VideoSeconds",'--frames',"$Frames",
    '--max-rmse',"$MaxRmse",'--min-fps',"$MinFps")
foreach ($key in 'Scenario','Suite','Output','Quality','Before') {
    $value = Get-Variable -Name $key -ValueOnly
    if ($value) { $options += @("--$($key.ToLowerInvariant())",$value) }
}
if ($AllQualities) { $options += '--matrix' }
if ($Fixed) { $options += '--fixed' }
if ($Hud) { $options += '--hud' }
if ($ShowKnownWarnings) { $options += '--verbose' }
& python -B -X utf8 "$PSScriptRoot\review.py" @options
if ($LASTEXITCODE -ne 0) { throw "Capture failed ($LASTEXITCODE)" }
