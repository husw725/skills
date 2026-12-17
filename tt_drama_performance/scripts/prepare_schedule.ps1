# Preview by default. Run only on the designated Windows host after checking S3.
[CmdletBinding(DefaultParameterSetName='Preview')]
param(
    [Parameter(ParameterSetName='Register')][switch] $RegisterDisabled,
    [Parameter(ParameterSetName='Enable')][switch] $EnableExisting,
    [Parameter(ParameterSetName='Boot')][switch] $EnableBoot,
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
$preview = -not ($RegisterDisabled -or $EnableExisting -or $EnableBoot)
if (-not $preview -and $TargetComputer -ne $env:COMPUTERNAME) {
    throw 'Specify -TargetComputer with the confirmed destination computer name.'
}
$action = New-ScheduledTaskAction -Execute $env:ComSpec -Argument '/d /c run_daily.bat' -WorkingDirectory $root
$logonType = if ($EnableBoot) { 'Password' } else { 'Interactive' }
$principal = New-ScheduledTaskPrincipal -UserId $account -LogonType $logonType -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Hours 72)
$settings.Enabled = [bool]$EnableBoot
$now = [DateTime]::UtcNow
$triggers = foreach ($hour in 3, 7, 11, 15, 19, 23) {
    $at = $now.Date.AddHours($hour)
    if ($at -le $now) { $at = $at.AddDays(1) }
    $trigger = New-ScheduledTaskTrigger -Daily -At $at.ToLocalTime()
    $trigger.StartBoundary = $at.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)
    $trigger
}
if ($EnableBoot) {
    $extra = New-ScheduledTaskTrigger -AtStartup
} else {
    $extra = New-ScheduledTaskTrigger -AtLogOn -User $account
}
$extra.Delay = 'PT3M'
$triggers += $extra
$definition = New-ScheduledTask -Description $description -Action $action -Trigger $triggers -Settings $settings -Principal $principal
if ($preview) {
    Write-Output "Computer: $env:COMPUTERNAME  Account: $account  Directory: $root"
    $definition.Triggers | Select-Object StartBoundary, Delay
    Write-Output 'Preview only. No task created.'
    return
}
if ((Split-Path -Leaf $root) -ne 'tt_drama_performance') { throw 'Unexpected project directory.' }
foreach ($file in @('run_daily.bat', '.venv\Scripts\python.exe', 'config.json', 'data\v2\latest.json', 'report.html')) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $file) -PathType Leaf)) { throw "Missing $file" }
}
$cfg = Get-Content -LiteralPath (Join-Path $root 'config.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if ($cfg.git_push -isnot [bool] -or $cfg.git_push -or $cfg.s3_publish -isnot [bool] -or -not $cfg.s3_publish -or
    $cfg.s3_report_path -cne 'report/tt_drama' -or $cfg.s3_fast_report -isnot [bool] -or -not $cfg.s3_fast_report -or
    $cfg.headless -isnot [bool] -or -not $cfg.headless) {
    throw 'Expected verified S3-only publishing, fast report and headless Chrome. See MIGRATION.md.'
}
Remove-Variable cfg
$existing = Get-ScheduledTask -TaskPath '\' | Where-Object { $_.TaskName -eq $name }
if ($RegisterDisabled) {
    if ($existing) { throw 'Existing task found. Review it before proceeding.' }
    Register-ScheduledTask -TaskName $name -TaskPath '\' -InputObject $definition | Select-Object TaskName, State
    return
}
# Local user IDs may be returned without the computer prefix.
$ids = @($account, $identity.User.Value)
if ($account -eq "$env:COMPUTERNAME\$env:USERNAME") { $ids += $env:USERNAME }
if (-not $existing -or $existing.Description -ne $description -or $existing.Principal.UserId -notin $ids -or
    $existing.Principal.RunLevel -ne 'Limited' -or $existing.Actions.Count -ne 1 -or
    $existing.Actions[0].WorkingDirectory -ne $root -or $existing.Actions[0].Execute -ne $action.Execute -or
    $existing.Actions[0].Arguments -ne $action.Arguments) {
    throw 'Expected the task prepared for this computer, user and project.'
}
if ($EnableExisting) {
    if ($existing.State -ne 'Disabled' -or $existing.Settings.Enabled -or $existing.Triggers.Count -ne 7) {
        throw 'Expected the disabled task prepared by this script.'
    }
    $existing | Enable-ScheduledTask | Select-Object TaskName, State
    return
}
# Upgrade the same task. No logon trigger in boot mode, avoiding an extra run after sign-in.
if ($existing.State -ne 'Ready' -or -not $existing.Settings.Enabled) {
    throw 'Wait for the enabled daily task to be idle, then try again.'
}
$windowsUser = [Security.Principal.WindowsPrincipal]::new($identity)
if (-not $windowsUser.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $arguments = '-NoProfile -ExecutionPolicy RemoteSigned -File "{0}" -EnableBoot -TargetComputer "{1}"' -f $PSCommandPath, $env:COMPUTERNAME
    try {
        $child = Start-Process -FilePath "$PSHOME\powershell.exe" -ArgumentList $arguments -WorkingDirectory $root -Verb RunAs -PassThru -Wait
    } catch {
        throw 'Administrator approval cancelled or unavailable.'
    }
    switch ($child.ExitCode) {
        0  { return }
        20 { throw 'Windows credential prompt cancelled or empty. No task changes made.' }
        21 { throw 'Unexpected Windows account. Use the account that owns TTDramaDaily.' }
        22 { throw 'Windows rejected the login. Check your Windows password (not PIN) before trying again.' }
        23 { throw 'Windows did not grant access to register this task.' }
        24 { throw 'The task changed or started. Check TTDramaDaily and retry when idle.' }
        25 { throw 'Startup registration could not be verified. Review the task triggers.' }
        default { throw ('Startup setup failed. Windows result 0x{0:X8}. Check TTDramaDaily.' -f $child.ExitCode) }
    }
    return
}
try {
    $credential = Get-Credential -UserName $account -Message 'TTDramaDaily - Run at startup before sign-in. Enter the Windows account password (not a PIN).'
} catch {
    exit 20
}
if (-not $credential -or -not $credential.Password.Length) { exit 20 }
try {
    if ($credential.UserName -notin $ids) { exit 21 }
    $current = Get-ScheduledTask -TaskPath '\' -TaskName $name
    if ($current.State -ne 'Ready' -or $current.Description -ne $description -or
        (Test-Path -LiteralPath (Join-Path $root '.collection-disabled'))) { exit 24 }
    # Hand the password directly to Task Scheduler. Never pass it on the command line or write it to a file.
    Register-ScheduledTask -TaskPath '\' -TaskName $name -InputObject $definition -Force -User $account -Password ($credential.GetNetworkCredential().Password) | Out-Null
} catch {
    # Return an error number only. Never log credentials or raw registration parameters.
    $code = $_.Exception.HResult
    if ($_.FullyQualifiedErrorId -match '0x([0-9a-f]{8})') { $code = [Convert]::ToInt32($Matches[1], 16) }
    switch ($code -band 0xffff) {
        1326 { exit 22 }
        5    { exit 23 }
        default { if ($code -eq 0) { exit 1 }; exit $code }
    }
} finally {
    $credential.Password.Dispose()
    Remove-Variable credential
}
$result = Get-ScheduledTask -TaskPath '\' -TaskName $name
if (-not $result.Settings.Enabled -or $result.Principal.LogonType -ne 'Password' -or
    -not ($result.Triggers | Where-Object { $_.CimClass.CimClassName -eq 'MSFT_TaskBootTrigger' })) {
    exit 25
}
Write-Output 'TTDramaDaily startup enabled. No Windows desktop sign-in required.'
