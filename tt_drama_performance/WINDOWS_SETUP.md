# 美国 Windows 新机定时设置

生产机只运行一个 Windows 计划任务 `TTDramaDaily`，任务路径为根目录。旧 Windows 保留禁用任务与 `.collection-disabled`，Mac 仅开发。新机在项目目录打开 Windows PowerShell 即可维护。配置与报告补发见 [迁移说明](MIGRATION.md)。

## 日常检查

```powershell
$job = Get-ScheduledTask -TaskName TTDramaDaily -TaskPath '\' -ErrorAction Stop
$job | Select-Object TaskName, State
$job.Principal | Select-Object UserId, LogonType, RunLevel
$job.Actions | Select-Object Execute, Arguments, WorkingDirectory
$job.Triggers | Select-Object @{n='Type';e={$_.CimClass.CimClassName}}, StartBoundary, Delay, Enabled
$job | Get-ScheduledTaskInfo | Select-Object LastRunTime, LastTaskResult, NextRunTime
if (Test-Path .\daily_update.log) { Get-Content .\daily_update.log -Encoding UTF8 -Tail 15 }
```

每天北京时间 03、07、11、15、19、23 整点触发。触发器按 UTC 设置，Windows 可能将其显示为带时区偏移的本地时间。`NextRunTime` 为美国电脑本地时间。允许错过时点后补跑，`IgnoreNew` 避免两个计划实例并行。每轮用当前用户的专用 Chrome 登录态在后台采集，写本地存档，然后发布 S3 完整报告和快速页。日常任务无需 GitHub 登录。

| 任务属性 | 运行方式 |
| --- | --- |
| Interactive 和 MSFT_TaskLogonTrigger | 当前用户登录 Windows 后延迟 3 分钟补跑，随后按时运行。远程可断开，保留 Windows 登录。 |
| Password 和 MSFT_TaskBootTrigger | Windows 启动 3 分钟后运行，未登录桌面时也按时运行。此模式替换登录触发器，避免登录后再跑一次。 |

`Ready` 表示已启用且空闲，`Running` 表示正在执行。首次运行前返回码可能为 267011。完成后核对退出码 0、日志中的两个 S3 路径及线上截止日。返回 2 表示需重新登录，等进程结束后只在新机桌面双击「TikTok 短剧数据后台登录」。返回 4 时查看日志定位采集或发布失败，保留已验收数据。返回 5 表示该目录已停采。只读复核使用 `.\.venv\Scripts\python.exe daily_update.py --audit`。

## 启用开机后无人登录运行

确认上表现有任务处于 Ready，日常配置已经按 [迁移说明第 4 节](MIGRATION.md) 验证。双击美国新机桌面 **TT Drama - Enable Startup**，或在项目里运行 `.\enable_boot.bat`。用运行任务的同一 Windows 账号确认管理员提示，在系统凭据窗口输入该账户的 Windows 登录密码。PIN、TikTok 和 GitHub 密码均不适用。密码由计划任务程序管理，不写入项目配置或命令行。脚本仅在注册时请求管理员权限，日报使用 Limited 权限。

若取消授权或凭据窗口超时，先按上方命令核对现有任务。若仍为 Interactive，当前用户登录后的定时任务可继续工作。Windows 密码变更后可重新运行该入口。完成设置后核对 Password、一个启用的启动触发器和六个每日触发器。下次正常重启后，将系统启动时间与日志、LastRunTime 和 LastTaskResult 对照，确认后台登录和 S3 均成功。

## 仅首次安装时注册

先完成登录、本地试采和正式发布验收。确认 `headless=true`、`git_push=false`、`s3_publish=true`、`s3_fast_report=true`、`s3_report_path="report/tt_drama"`。安装脚本不自动注册任务。以下命令只修改当前 PowerShell 进程的执行策略。

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\prepare_schedule.ps1
if ($LASTEXITCODE -ne 0) { throw "预览失败" }
$targetComputer = Read-Host '输入已核对的美国新机电脑名'
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\prepare_schedule.ps1 -RegisterDisabled -TargetComputer $targetComputer
if ($LASTEXITCODE -ne 0) { throw "注册失败，检查是否已有任务" }
```

先核查任务状态 Disabled、机器、账号、六个时点和登录补跑。动作应为 `cmd.exe /d /c run_daily.bat`，工作目录应为目标项目。确认无手工采集在运行后再执行以下命令，最后按上节启用开机运行。

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\prepare_schedule.ps1 -EnableExisting -TargetComputer $targetComputer
if ($LASTEXITCODE -ne 0) { throw "未能启用，请检查任务和配置" }
```

若需暂停，执行 `Disable-ScheduledTask -TaskName TTDramaDaily -TaskPath '\'` 阻止后续触发。保留正在运行的进程及数据，待其正常结束再维护。恢复前复核任务和发布配置，使用上面的 `-EnableExisting` 命令。
