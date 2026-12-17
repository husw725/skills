# 美国 Windows 新机接手短剧日报

**2026-12-17 美国 Windows 已完成安装、登录、首轮采集和 S3 发布。** 使用桌面「TT Drama - Project」打开已安装目录，日常维护从第 4、5 节接手。定时任务只向 S3 发布，无需登录 GitHub。原 Windows 的 TTDramaDaily 已禁用，原目录保留 `.collection-disabled`。旧机和开发 Mac 均不登录、不采集。

## 1. 仅重装时取代码与恢复档案

美国新机目录为 `%USERPROFILE%\TTDrama\skills\tt_drama_performance`。目录已存在时保留本地工作树，避免重复克隆或覆盖数据。更新代码前核对本地改动及待更新的文件，保留新机上的 `data/`、`report.html` 和私有配置。

全新安装时先核对电脑名和当前账号。使用已安装 Python 3.13、Git 和 Google Chrome 的同一用户，在空工作目录中打开 PowerShell。Git 只用于取得代码。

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
Set-Location -LiteralPath .\skills\tt_drama_performance -ErrorAction Stop
git log -1 --oneline -- .
git status --short -- .
```

**生产档案以美国新机为准。** 日常运行不会将原始档案和每轮修订提交到 Git。S3 的 `data/` 只含报告分片，无法完整恢复原始采集档案。重装前请暂停任务，待当前进程结束后另存最新的项目 `data/` 和 `report.html`，在新目录恢复后再做离线验收。

原交接包仅供离线核验。在压缩包所在文件夹用 `Get-FileHash .\tt-drama-us-windows-20261216.zip -Algorithm SHA256` 与随包的 `.sha256` 校验值核对，再解压到空目录。ZIP 内的 `tt_drama_performance/` 可独立打开 `report.html`，也可执行下一节的离线检查。只选一份安装运行，不从原电脑搬运 config.json、浏览器目录、Cookie、SSH 密钥、.venv、告警状态或本机停采标记。

## 2. 安装并离线验收

安装依赖需访问包源，随后程序离线核验存档。安装不登录、不发布、不创建任务，遇到非零返回值先排查再继续。以下命令均在项目根目录的 PowerShell 执行。

```powershell
.\install.bat
if ($LASTEXITCODE -ne 0) { throw "安装或存档检查失败" }
```

- 原交接包数据来自主仓库 `348fe4b0`，报告生成于北京时间 2026-12-09 19:10，主数据截至 2026-12-06。美国新机首轮采集后已有 553 份存档，覆盖 288/289 天，主数据截至 2026-12-14。后续以最新验收结果为准。
- 原始交接副本的 `data/v2/latest.json` 应存在。只读检查应为 538 份存档、0 个问题，2026-03-01 至 2026-12-06 覆盖 280/281 天，缺 2026-03-29。历史修订也在 data/ 中。旧 Mac 两份未提交的旧版数据另留原处。
- 可选回归命令为 `.\.venv\Scripts\python.exe -m unittest discover -s tests -p "test_*.py"`。这些是离线测试，使用临时目录。不要在新机运行旧机器的临时诊断脚本。

## 3. 仅在美国目标机登录并试采

1. 确认系统日期、时区和正常网络。首次安装按模板试采，`headless=false`、`git_push=false`、`s3_publish=false`、`ai_insights=false`，`dingtalk_webhook`、`pages_repo_dir`、`s3_report_path` 和密钥字段均为空。AI 开关由报告生成器单独读取，试采时保持关闭。已上线的机器只需在登录失效时执行下一步，保留生产配置。
2. 确认没有采集进程，再双击桌面「TikTok 短剧数据后台登录」或在项目根目录运行 `.\login.bat`。该入口总会打开专用浏览器供手工登录，最多等待 10 分钟。登录态仅留在新机。确认退出码 0 后再继续。专用浏览器按 UTC 解释平台日历，避免美国西部时间下日历少显示一天并禁选最新日。Windows 时区保持本地设置，仍按页面实际返回的起止日和逐日对账结果验收。
3. 运行 `.\.venv\Scripts\python.exe daily_update.py --local-only`。这一步真实访问平台并更新本地 data/、report.html 和运行状态，跳过发布与通知。等待完成，避免并发打开同一浏览器目录。返回 2 需在新机复核登录，4 可能是采集部分失败，5 表示该副本已停用，均先停止启用流程。
4. 运行 `.\.venv\Scripts\python.exe daily_update.py --audit`，核对最新截止日、缺日与 `report.html` 的数据质量说明。沿用 2026-03-01 起的日档、修订、失败记录和分集进度。自动尝试停机期间可查询的数据，缺日不补零。逐秒视频仅能从实际快照继续记录。

## 4. 仅向 S3 发布并验证

新机私有配置 `config.json` 限当前运行用户访问，并由 Git 忽略。请通过新机的凭据管理或受信渠道配置凭据，不把密钥写入交接记录、命令历史或仓库。

| 配置 | 正式运行值 |
| --- | --- |
| headless | `true`，日常采集复用专用浏览器登录态，无需显示 Chrome 窗口 |
| git_push | `false`，日常任务不调用 Git，不从仓库拉取代码，也不向仓库推送数据或报告 |
| pages_repo_dir | `""`，停止更新 GitHub Pages |
| s3_publish | `true`，独立开启 S3 发布 |
| s3_report_path | `report/tt_drama`，程序补全桶和目录前缀 |
| s3_fast_report | true，保留完整报告及同源按剧动态分片 |
| S3 身份 | 可在私有配置中成对提供 `s3_ak`、`s3_sk`，或使用运行用户的 `S3_UPLOAD_AK`、`S3_UPLOAD_SK` 环境变量或 boto3 默认凭据链 |
| dingtalk_webhook | 原机有配置，迁移包已排除。经用户决定恢复通知时才用新机私密配置填入 |
| ai_insights | 原机开启，依赖同一用户已安装并登录的 Claude CLI。需要恢复时再启用，关闭时仍可生成报告 |

日常任务由 `run_daily.bat` 调用 `daily_update.py`，自动采集并发布。避免使用 `--push`，它会重新开启 Git 推送。只需首次发布或在上传失败后重发时，确认没有采集任务在运行，再单独执行以下命令。程序会检查已验收的新版报告与本地存档、截止日和重算内容是否一致，检查通过后直接写入 S3，不会重新采集。

```powershell
.\.venv\Scripts\python.exe daily_update.py --publish-s3-only
if ($LASTEXITCODE -ne 0) { throw "检查存档、报告一致性和 S3 上传日志" }
```

先上传[完整报告](https://starlitshorts.s3.amazonaws.com/aigc/drama/report/tt_drama/report.html)，再上传同目录 `data/` 下的分片，最后更新 [S3 快速页](https://starlitshorts.s3.amazonaws.com/aigc/drama/report/tt_drama/report-fast.html)。中途失败可能导致两个入口版本不同。检查两条上传成功日志，打开两个入口核对生成时间、数据截止日，并在快速页切换剧目测试「分集运营」加载。保留旧哈希分片，避免影响已有引用。

## 5. 最后才启用单机定时

保持原北京时间 03、07、11、15、19、23 整点。换算为 UTC 后也是每天 03、07、11、15、19、23 整点这六个时点的集合。用 UTC 定时可避开美国夏令时变化，不要修改系统时区。平台查询日期仍以平台可查截止日为准。新机日志、报告生成时间默认采用该机本地时间。

按 [Windows 定时设置](WINDOWS_SETUP.md) 核对现有 TTDramaDaily 任务、启动方式、运行账号和下一执行时间。新装时先预览，核对新机名后注册禁用任务，验收通过再启用。调度用户须能读取专用浏览器登录态和 S3 凭据。检查首次定时日志、退出码和下一时点后再结束交接。

若目标机上线异常，先禁用目标机任务，保留其本地档案和当前在线报告，检查数据与发布进度。原 Windows 保持停用。
