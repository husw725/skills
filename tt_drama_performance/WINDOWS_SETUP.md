# 美国 Windows 新机定时设置

旧 Windows 已停采，请保留其禁用任务和本地停采标记。先完成 [迁移说明](MIGRATION.md) 的安装、手工登录、本地试采和正式发布验收。原 `install.bat` 已改为只安装依赖、初始化缺失配置、验证本地存档，不会注册任务。

在新机器的目标桌面用户下，通过 Windows PowerShell 打开项目目录。下面先预览任务定义，不会创建任务。新机默认执行策略为 Restricted，以下命令仅为当前 PowerShell 进程指定 RemoteSigned，使用 Git 检出的本地脚本。

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\prepare_schedule.ps1
if ($LASTEXITCODE -ne 0) { throw "预览失败，请先排查" }
```

预览应显示机器名、当前账号、目标项目路径、六个 UTC 整点和登录补跑。对照远程桌面的目标设备信息确认新机名，以下命令在同一 PowerShell 窗口分步执行。仅在新机正式切换时运行下列命令，注册的任务初始为禁用状态。已存在同名任务时脚本会退出，不覆盖原定义。

```powershell
$targetComputer = Read-Host '输入已核对的美国新机电脑名'
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\prepare_schedule.ps1 -RegisterDisabled -TargetComputer $targetComputer
if ($LASTEXITCODE -ne 0) { throw "注册失败，请勿继续启用" }
Get-ScheduledTask -TaskName TTDramaDaily -TaskPath '\' | Select-Object TaskName, State, Actions
(Get-ScheduledTask -TaskName TTDramaDaily -TaskPath '\').Triggers | Select-Object StartBoundary, Delay
```

确认任务状态是 Disabled，路径和时点、桌面登录用户及两端 Git/S3 凭据正确，并且没有手工采集在运行，才在新机启用。脚本核对机器名、注册时的账号、执行命令和工作目录，并检查两个仓库的 main 分支和 origin 地址。只启用本脚本为新机注册的任务。启用后可能触发错过时点的补跑。

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\prepare_schedule.ps1 -EnableExisting -TargetComputer $targetComputer
if ($LASTEXITCODE -ne 0) { throw "未能启用，请核对机器、账号、仓库和任务路径" }
Get-ScheduledTaskInfo -TaskName TTDramaDaily -TaskPath '\' | Select-Object LastRunTime, LastTaskResult, NextRunTime
```

任务使用桌面 Interactive 模式、有窗口的 Chrome、当前账号的专用 `browser_profile`。每天六个 UTC 时点，另有登录后 3 分钟触发，已有实例运行时忽略新触发。系统显示的 NextRunTime 是目标机器本地时间。保持桌面登录，远程桌面可断开，注销会让后续时点无法启动。

每轮日志在 `daily_update.log`。本地命令 `.\.venv\Scripts\python.exe daily_update.py --audit` 可以离线复核新版数据。登录失效仅在新机运行 `.\login.bat`。任务异常时，先在目标机执行 `Disable-ScheduledTask -TaskName TTDramaDaily -TaskPath '\'` 阻止后续触发，确认当前进程是否仍在运行，保留现场及未发布的数据。
