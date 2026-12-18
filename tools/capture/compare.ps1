param(
    [Parameter(Mandatory)][string]$Before,
    [Parameter(Mandatory)][string]$After,
    [string]$Output, [ValidateRange(160,1600)][int]$CellWidth = 512,
    [double]$MaxRmse = -1, [switch]$AllowSettingsChange
)
$ErrorActionPreference = 'Stop'
$options = @('compare','--before',$Before,'--after',$After,'--width',"$CellWidth",'--max-rmse',"$MaxRmse")
if ($Output) { $options += @('--output',$Output) }
if ($AllowSettingsChange) { $options += '--allow-settings-change' }
& python -B -X utf8 "$PSScriptRoot\review.py" @options
if ($LASTEXITCODE -ne 0) { throw "Comparison failed ($LASTEXITCODE)" }
