# LazyXi Scoop Bucket

Windows x64 软件源，基于 [Scoop BucketTemplate](https://github.com/ScoopInstaller/BucketTemplate)。

~~~powershell
scoop bucket add lazyxi https://github.com/Lazy-Xi/scoop-bucket
scoop install lazyxi/picotool
scoop update
scoop status
~~~

提供 picotool、espflash、cargo-espflash、esp-generate、espup、cargo-generate 和 HiveCast。
已有同名工具时，请先确认安装来源，避免命令冲突。

## 维护

GitHub Actions 每小时整点和半点定时检查，每天计划运行 48 次，也可手动运行 Update manifests。
bin/update.ps1 通过 GitHub CLI 查询最新稳定版，下载新包并核对 SHA-256 和程序路径。
同版本摘要变化时停止更新，需维护者核查。新增软件时修改脚本中的仓库映射和匹配规则。
本地维护请在仓库根目录使用 PowerShell 7 和已登录的 gh 运行 ./bin/update.ps1。

仓库许可仅适用于清单及脚本。软件由上游分发，许可见各项目。
