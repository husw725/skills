# Preview by default. Use only on the designated destination after publication checks.
[CmdletBinding()]
param([switch] $RegisterDisabled)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$name = 'TTDramaDaily'
if (Test-Path -LiteralPath (Join-Path $root '.collection-disabled')) {
    throw 'This copy is retired. Scheduling is blocked.'
}
$account = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$action = New-ScheduledTaskAction -Execute $env:ComSpec -Argument '/d /c run_daily.bat' -WorkingDirectory $root
$principal = New-ScheduledTaskPrincipal -UserId $account -LogonType Interactive
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Hours 72)
$settings.Enabled = $false
$now = [DateTime]::UtcNow
$triggers = foreach ($hour in 3, 7, 11, 15, 19, 23) {
    $at = $now.Date.AddHours($hour)
    if ($at -le $now) { $at = $at.AddDays(1) }
    $trigger = New-ScheduledTaskTrigger -Daily -At $at.ToLocalTime()
    $trigger.StartBoundary = $at.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)
    $trigger
}
$login = New-ScheduledTaskTrigger -AtLogOn -User $account
$login.Delay = 'PT3M'
$triggers += $login
$definition = New-ScheduledTask -Action $action -Trigger $triggers -Settings $settings -Principal $principal
Write-Output "Account: $account  Directory: $root"
$definition.Triggers | Select-Object StartBoundary, Delay
if (-not $RegisterDisabled) {
    Write-Output 'Preview only. No task created.'
    return
}
if (Get-ScheduledTask -TaskPath '\' | Where-Object { $_.TaskName -eq $name }) {
    throw 'Existing task found. Review it before proceeding.'
}
foreach ($file in @('run_daily.bat', '.venv\Scripts\python.exe', 'config.json', 'data\v2\latest.json', 'report.html')) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $file) -PathType Leaf)) { throw "Missing $file" }
}
$cfg = Get-Content -LiteralPath (Join-Path $root 'config.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if (($cfg.git_push -ne $true) -or (-not $cfg.pages_repo_dir) -or (-not $cfg.s3_report_path)) {
    throw 'Complete and verify production configuration first. See MIGRATION.md.'
}
if ($definition.Settings.Enabled -or $definition.Triggers.Count -ne 7) { throw 'Unexpected task definition' }
Register-ScheduledTask -TaskName $name -TaskPath '\' -InputObject $definition | Select-Object TaskName, State
