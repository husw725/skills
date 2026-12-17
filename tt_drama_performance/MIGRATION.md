# 美国 Windows 新机接手短剧日报

2026-12-16 已确认目标机也是 Windows。原 Windows 的 TTDramaDaily 已禁用，原目录保留 `.collection-disabled`。旧机和开发 Mac 都不要登录或启动采集。仅在美国新机的日常桌面账号下操作。2026-12-17 新机已完成前两节安装和离线验收。使用桌面 TT Drama - Project 打开已安装目录，从第 3 节接手，避免重复克隆。

## 1. 取代码与已发布档案

远程进入美国 Windows 桌面后，先核对电脑名和当前账号。使用已安装 Python 3.13、Git 和 Google Chrome 的同一用户，打开 PowerShell，在空工作目录中并排克隆两个仓库。第二个仓库负责原分享页。

```powershell
$env:COMPUTERNAME
whoami
python --version
if ($LASTEXITCODE -ne 0) { throw "需要 Python" }
git --version
if ($LASTEXITCODE -ne 0) { throw "需要 Git" }
git clone --depth 1 --filter=blob:none --sparse --branch main https://github.com/husw725/skills.git
if ($LASTEXITCODE -ne 0) { throw "主仓库克隆失败" }
git -C skills sparse-checkout set tt_drama_performance
if ($LASTEXITCODE -ne 0) { throw "项目检出失败" }
git clone --depth 1 --branch main https://github.com/husw725/tt-drama-report.git
if ($LASTEXITCODE -ne 0) { throw "分享页克隆失败" }
Set-Location -LiteralPath .\skills\tt_drama_performance -ErrorAction Stop
git log -1 --oneline -- .
git status --short -- .
```

若目录已存在，先核对远端和本地改动，保留未提交内容。不要覆盖旧工作树。新机需用安装任务的同一桌面用户配置 Git 身份和两个仓库的写权限。

如需先离线查看，在压缩包所在文件夹用 `Get-FileHash .\tt-drama-us-windows-20261216.zip -Algorithm SHA256` 与随包的 `.sha256` 校验值核对，再解压到空目录。ZIP 内的 `tt_drama_performance/` 可独立打开 `report.html`，也可执行下一节的离线检查。ZIP 无 Git 历史，正式采集和发布使用上面的 Git 工作树，避免产生两套进度。只选一份运行，不从原电脑搬运 config.json、浏览器目录、Cookie、SSH 密钥、.venv、告警状态或本机停采标记。

## 2. 安装并离线验收

安装依赖需访问包源，随后程序离线核验存档。安装不登录、不发布、不创建任务，遇到非零返回值先排查再继续。以下命令均在项目根目录的 PowerShell 执行。

```powershell
.\install.bat
if ($LASTEXITCODE -ne 0) { throw "安装或存档检查失败" }
```

- 交接数据来自主仓库 `348fe4b0`，Pages 仓库 `f89510c`。最后报告生成于北京时间 2026-12-09 19:10，主数据截至 2026-12-06。新机若取得较新的已验收提交，保留较新版本。
- 原始交接副本的 `data/v2/latest.json` 应存在。只读检查应为 538 份存档、0 个问题，2026-03-01 至 2026-12-06 覆盖 280/281 天，缺 2026-03-29。历史修订也在 data/ 中。旧 Mac 两份未提交的旧版数据另留原处。
- 可选回归命令为 `.\.venv\Scripts\python.exe -m unittest discover -s tests -p "test_*.py"`。这些是离线测试，使用临时目录。不要在新机运行旧机器的临时诊断脚本。

## 3. 仅在美国目标机登录并试采

1. 确认系统日期、时区和正常网络。保持桌面用户已登录。配置采用新模板，`headless=false`，`git_push=false`、`ai_insights=false`，`dingtalk_webhook`、`pages_repo_dir`、`s3_report_path` 和密钥字段均为空。AI 开关由报告生成器单独读取，试采时保持关闭。
2. 双击桌面「TikTok 短剧数据后台登录」或在 Git 工作树中运行 `.\login.bat`，在目标机新开的专用浏览器中手工登录，程序最多等待 10 分钟。登录态仅留在新机。确认退出码 0 后再继续。专用浏览器按 UTC 解释平台日历，避免美国西部时间下日历少显示一天并禁选最新日。Windows 时区保持本地设置，仍按页面实际返回的起止日和逐日对账结果验收。
3. 运行 `.\.venv\Scripts\python.exe daily_update.py --local-only`。这一步真实访问平台并更新本地 data/、report.html 和运行状态，跳过发布与通知。等待完成，避免并发打开同一浏览器目录。返回 2 需在新机复核登录，4 可能是采集部分失败，5 表示该副本已停用，均先停止启用流程。
4. 运行 `.\.venv\Scripts\python.exe daily_update.py --audit`，核对最新截止日、缺日与 `report.html` 的数据质量说明。沿用 2026-03-01 起的日档、修订、失败记录和分集进度。自动尝试停机期间可查询的数据，缺日不补零。逐秒视频仅能从实际快照继续记录。

## 4. 恢复发布并验证

确认工作树仅有本轮预期的数据及报告变更。新机私有配置 `config.json` 必须被 Git 忽略。请通过新机的凭据管理或受信渠道配置凭据，不把密钥写入交接记录、命令历史或仓库。

| 配置 | 正式运行值 |
| --- | --- |
| git_push | true，启用主 Git、S3 及 Pages 发布流程 |
| pages_repo_dir | `../../tt-drama-report`，相对项目根目录，须为独立 Git 仓库 |
| s3_report_path | `report/tt_drama`，程序补全桶和目录前缀 |
| s3_fast_report | true，保留完整报告及同源按剧动态分片 |
| S3 身份 | 优先使用目标运行用户的 boto3 凭据链，或成对的 S3_UPLOAD_AK 和 S3_UPLOAD_SK 环境变量 |
| dingtalk_webhook | 原机有配置，迁移包已排除。经用户决定恢复通知时才用新机私密配置填入 |
| ai_insights | 原机开启，依赖同一用户已安装并登录的 Claude CLI。需要恢复时再启用，关闭时仍可生成报告 |

先核实两个仓库的远端和分支均正确，Git 身份及推送权限可用。首次正式运行 `.\.venv\Scripts\python.exe daily_update.py --push` 会重新采集并写入真实发布目标，确认已到切换时点再执行。成功后运行 `.\.venv\Scripts\python.exe daily_update.py --audit`，检查主仓库与 Pages 最新提交、实际页面生成时间、数据日期和「分集运营」按剧加载。缺少配置的分发通道会跳过，不能只看退出码。故障时各通道可能进度不同，先查日志和各端提交，保留本地未推送数据。

- [S3 快速页](https://starlitshorts.s3.amazonaws.com/aigc/drama/report/tt_drama/report-fast.html) 与 [原分享页](https://husw725.github.io/tt-drama-report/) 均需验证。
- [完整报告](https://starlitshorts.s3.amazonaws.com/aigc/drama/report/tt_drama/report.html) 和旧 hash 数据文件保留，避免影响现有引用。

## 5. 最后才启用单机定时

保持原北京时间 03、07、11、15、19、23 整点。换算为 UTC 后也是每天 03、07、11、15、19、23 整点这六个时点的集合。用 UTC 定时可避开美国夏令时变化，不要修改系统时区。平台查询日期仍以平台可查截止日为准。新机日志、报告生成时间默认采用该机本地时间。

按 [Windows 定时设置](WINDOWS_SETUP.md) 预览，核对新机名后注册禁用任务，验收通过再启用。保留登录后延迟 3 分钟补跑及禁止并发。先确认调度用户能访问图形桌面和 Git/S3 凭据。定时运行时保持桌面会话，远程断开不要注销。检查首次定时日志、退出码和下一时点后再结束交接。

若目标机上线异常，先禁用目标机任务，保留其本地档案和当前在线报告，检查数据与发布进度。原 Windows 保持停用。
