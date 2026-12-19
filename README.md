# LazyXi Scoop Bucket

**简体中文** · [English](README.en.md)

[![Update manifests](https://github.com/Lazy-Xi/scoop-bucket/actions/workflows/update.yml/badge.svg?branch=main)](https://github.com/Lazy-Xi/scoop-bucket/actions/workflows/update.yml)
[![Scoop](https://img.shields.io/badge/Scoop-lazyxi-16825D)](https://scoop.sh/)
![Windows x64](https://img.shields.io/badge/Windows-x64-0078D4)
[![License](https://img.shields.io/badge/License-Unlicense-64748B)](LICENSE)

LazyXi 自用的 [Scoop](https://scoop.sh/) 软件源，收录常用的 Windows x64 工具和应用。

GitHub Actions 在**每小时整点和半点**检查上游新版本，每天计划检查 48 次。

## 快速开始

首次使用时添加软件源，再按表中的名称安装软件。下面以 `picotool` 为例。

```powershell
scoop bucket add lazyxi https://github.com/Lazy-Xi/scoop-bucket
scoop install lazyxi/picotool
```

Argus 使用官方 x64 免安装版，提供 `argus` 命令和开始菜单快捷方式。旧安装版用户请先退出 Argus，运行 `scoop uninstall argus`，再运行 `scoop install lazyxi/argus`。两个版本共用 AppData 中的设置和历史记录。

安装或更新时，若已启用管理员副本或特权服务，Scoop 会请求管理员权限，关闭旧副本并同步更新。已启用的任务管理器替换也会随服务更新。取消授权后可用 `scoop update argus --force` 重试。

同步本地软件源并查看可用更新。

```powershell
scoop update
scoop status
```

## 可安装软件

点击名称查看安装清单。SHA-256 按清单中的下载顺序排列。Pico SDK 2.2.0 与对应的 TinyUSB 固定版本一起安装，自动设置 PICO_SDK_PATH。其他可选子模块未包含。

<!-- packages:start -->
| 名称 | 版本 | 哈希（SHA-256） |
| --- | --- | --- |
| [`argus`](bucket/argus.json) | `0.9.1` | `5a31d747612d70aaa94b4ea3822defb1ca948f0c1aa236446dc56589cd53d541` |
| [`cargo-espflash`](bucket/cargo-espflash.json) | `4.7.0` | `1c299f16ceec76c2934895cc52bc71b93a5c8d60d525357300626707448bc7c0` |
| [`cargo-generate`](bucket/cargo-generate.json) | `0.26.1` | `a0b3ecf69fe6da400d0a0e59519f78ee3236a72bc96f3d7079e07ed7d47f1166` |
| [`eim`](bucket/eim.json) | `0.23.4` | `9e64ca9903ff0480cc3a6a121e001012f063e42025c9d02de489a5f6b0a7f65c` |
| [`esp-generate`](bucket/esp-generate.json) | `2.0.0` | `be622038e461646ff3d7aa8bcb6d8bd91f7a86c79a2d32e328f37f52aecc769d` |
| [`espflash`](bucket/espflash.json) | `4.7.0` | `2b10333e4f4f1a26024259b0cc1942ba17f27b3c530621c6111f4c10ac70213e` |
| [`espup`](bucket/espup.json) | `0.19.0` | `b6ffcdd229181417ac40fede4eb7cb4f1f1fb2df327d25720fa1b4942390d038` |
| [`hivecast`](bucket/hivecast.json) | `3.1.0` | `116aff82c3ac2528f3343c88fb6ee05d6e7d80d4c93bfa93174d0a2e5bc85d62` |
| [`nano`](bucket/nano.json) | `9.4` | `69a416fe2f5f66ca521c5a79754a3bb3466e80b28f19aa25ebff6d527d9efe1f` |
| [`pico-sdk`](bucket/pico-sdk.json) | `2.2.0` | `848afc05f3af55e475a083f2d0533ac3c845341eb4ea6a35acf77a0897be3f3c`<br>`3011c90c128988012b553e5d2f0a90bc0b64046591c964bc1f9f6659edcd7e4b` |
| [`picotool`](bucket/picotool.json) | `2.3.1-0` | `68730be0813f8f35be2cca147cf7f1572662d5dcf0f5ba468e02a6dd9e85db2b` |
| [`srun`](bucket/srun.json) | `0.6.2` | `da3ce5855e18cada4f6a8cdb64b519e1bfa95f481d2316f5afd194282ae4760c` |
<!-- packages:end -->

[仓库许可](LICENSE)适用于清单和脚本。各软件遵循上游项目的许可。
