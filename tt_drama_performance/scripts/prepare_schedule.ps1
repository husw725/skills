# Preview by default. Use only on the designated destination after publication checks.
[CmdletBinding(DefaultParameterSetName='Preview')]
param(
    [Parameter(ParameterSetName='Register')][switch] $RegisterDisabled,
    [Parameter(ParameterSetName='Enable')][switch] $EnableExisting,
    [string] $TargetComputer
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$name = 'TTDramaDaily'
if (Test-Path -LiteralPath (Join-Path $root '.collection-disabled')) {
    throw 'This copy is retired. Scheduling is blocked.'
}
$identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
$account = $identity.Name
$description = "TTDramaDaily Windows migration on $env:COMPUTERNAME ($($identity.User.Value))"
if (($RegisterDisabled -or $EnableExisting) -and $TargetComputer -ne $env:COMPUTERNAME) {
    throw 'Specify -TargetComputer with the confirmed destination computer name.'
}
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
$definition = New-ScheduledTask -Description $description -Action $action -Trigger $triggers -Settings $settings -Principal $principal
Write-Output "Computer: $env:COMPUTERNAME  Account: $account  Directory: $root"
$definition.Triggers | Select-Object StartBoundary, Delay
if (-not ($RegisterDisabled -or $EnableExisting)) {
    Write-Output 'Preview only. No task created.'
    return
}
$existing = Get-ScheduledTask -TaskPath '\' | Where-Object { $_.TaskName -eq $name }
if ($RegisterDisabled -and $existing) {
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

function Assert-ProjectCheckout([string] $directory, [string] $repository) {
    if (-not (Test-Path -LiteralPath (Join-Path $directory '.git') -PathType Container)) {
        throw "Expected a Git clone for $repository. Do not schedule an extracted ZIP."
    }
    $branch = git -C $directory branch --show-current
    if ($LASTEXITCODE -ne 0 -or $branch -ne 'main') { throw "Expected $repository on main." }
    $pattern = '^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)husw725/' + [regex]::Escape($repository) + '(\.git)?/?$'
    foreach ($mode in @('fetch', 'push')) {
        $options = @('remote','get-url','--all')
        if ($mode -eq 'push') { $options += '--push' }
        $urls = @(git -C $directory @options origin)
        if ($LASTEXITCODE -ne 0 -or $urls.Count -ne 1 -or $urls[0] -notmatch $pattern) {
            throw "Unexpected $repository $mode remote. Review origin."
        }
    }
}
$pages = $cfg.pages_repo_dir
if (-not [IO.Path]::IsPathRooted($pages)) { $pages = Join-Path $root $pages }
Assert-ProjectCheckout (Split-Path -Parent $root) 'skills'
Assert-ProjectCheckout $pages 'tt-drama-report'
if ((Split-Path -Leaf $root) -ne 'tt_drama_performance') { throw 'Unexpected project directory.' }
if ($RegisterDisabled) {
    Register-ScheduledTask -TaskName $name -TaskPath '\' -InputObject $definition | Select-Object TaskName, State
    return
}
# Never enable a different job that happens to share the task name.
if (-not $existing -or $existing.State.ToString() -ne 'Disabled' -or $existing.Settings.Enabled -or
    $existing.Description -ne $description -or $existing.Principal.UserId -notin @($account, $identity.User.Value) -or
    $existing.Actions.Count -ne 1 -or $existing.Actions[0].WorkingDirectory -ne $root -or
    $existing.Actions[0].Execute -ne $action.Execute -or $existing.Actions[0].Arguments -ne $action.Arguments) {
    throw 'Expected the disabled task prepared for this computer, user and project. Nothing enabled.'
}
$existing | Enable-ScheduledTask | Select-Object TaskName, State
