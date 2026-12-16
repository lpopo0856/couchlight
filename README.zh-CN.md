# Couchlight

[English](README.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [设置细节（英文）](docs/SETUP.md) · [测试清单（英文）](docs/TESTING.md) · [GPL-3.0 许可](LICENSE)

**电脑照常用，游戏在电视上玩。** 这个 Windows 小工具配合 Sunshine、Moonlight 和虚拟显示器，把 Steam 大屏幕模式和游戏送到电视，桌面留在原来的显示器上；串流时由 Sunshine 把电脑的声音送到电视。

当前为 **v0.8.0 预览版**。需要 Windows 11 x64、Steam、Sunshine；PowerShell 7 已内置。树莓派只是其中一种 Moonlight 客户端。

## 开始使用

1. 从[最新版本](https://github.com/lpopo0856/couchlight/releases)下载 **`.msi`** 并打开。只为你的 Windows 账户安装（不需要管理员权限），已内置 PowerShell 7。安装包还没有代码签名，Windows 可能显示“Windows 已保护你的电脑”：点击 **更多信息** → **仍要运行**。
2. 保持勾选 **Launch Couchlight**，点击 **Finish**。之后可以从开始菜单、桌面快捷方式或时钟旁的图标打开 Couchlight。
3. Couchlight 会检查需要搭配的三个免费程序：[Sunshine](https://github.com/SunshineStream/Sunshine)（串流服务器）、[Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver)（给游戏用的虚拟显示器）和 [ViGEmBus](https://github.com/nefarius/ViGEmBus)（虚拟手柄）。缺少的会列在 **必要程序** 窗口，清楚写出要下载什么：固定版本的 GitHub 官方发行文件，下载后核对 SHA-256 与发行者签名。点击 **下载并安装**，同意一次管理员权限即可。已经装好的不会改动。由 Couchlight 安装的 Sunshine 会直接设好由 Couchlight 管理的管理员密码，不需要打开 Sunshine 网页。如果要求重启，请重新启动 Windows。
4. 点击 **设置…**，确认自动选好的虚拟显示器和分辨率，点击 **保存**。程序会询问是否写入 Sunshine（会先备份原设置，需要管理员权限），以及是否在登录时自动启动。
5. 如果你在用 Couchlight 之前就用过 Sunshine：点击 **账号密码…**，选择 **使用当前密码**（输入你原来的 Sunshine 账号密码）或 **重置为新的随机密码**。
6. 配对：在电视的 Moonlight 选择这台电脑，Couchlight 的 PIN 窗口会自动出现，输入 PIN 点击 **配对**。
7. 更新时直接安装新版 MSI；卸载请到 **设置 → 应用**。如果三个程序中有由 Couchlight 安装的，卸载时会询问是否一并移除；你自己安装的程序不会被移除，也不会被问到。你的设置保留在 `%LOCALAPPDATA%\Couchlight`。

用 Moonlight 连接并打开 Steam 大屏幕模式。控制面板会显示当前状态、用通俗的话说明遇到的问题，卡住时可以点击 **救援恢复**。

## 控制面板

| 区域 | 显示 | 按钮 |
|---|---|---|
| Couchlight | 监控、开机自动启动、串流、虚拟显示器、问题 | 启动 / 停止、开机自动启动、设置…、救援恢复 |
| Sunshine | Sunshine、开机自动启动、设置是否已应用、电视音频、管理账号、已配对设备 | 启动 / 停止、开机自动启动、配对设备…、账号密码…、打开管理页 |

Couchlight 运行时，右下角时钟旁的通知区域会显示它的图标。双击打开控制面板；右键可以配对、打开 Sunshine 管理页、切换语言或停止。

**配对：** 在 Moonlight 中选择这台电脑，Couchlight 会自动弹出 PIN 码窗口，输入 Moonlight 显示的 PIN 码并点击“配对”即可，无需进入 Sunshine 网页。窗口会显示请求来自哪里（你的局域网、VPN 或互联网）和剩余的有效时间；不认识的设备请点击“拒绝”。在已配对列表中点击“暂停”，可以让某台设备暂时无法连接，而不必解除配对。Sunshine 的管理密码由 Couchlight 管理（账号 `couchlight`，随机生成，只有你的 Windows 账户能解密）；“账号密码…”可以显示和复制，随时都能自己登录。

**语言：** English、繁體中文、简体中文、日本語、한국어。默认跟随 Windows 显示语言；点击控制面板右上角的地球按钮（或任务栏图标菜单中的地球项）可以换成其他语言。

## 功能

- 读取 Sunshine 的显示器列表，自动推荐虚拟显示器和对应的 Sunshine 设置。
- 使用 Sunshine 的扩展显示模式，物理显示器保持开启、可以照常使用。
- 自动找出所有 Steam 游戏库，把大屏幕模式和游戏窗口移到虚拟显示器。默认排除 Wallpaper Engine、SteamVR 等非游戏程序，也可以自行添加。
- 可选择在游戏启动时切换焦点（让手柄有响应）。
- 把 Sunshine 的 `audio_sink` 设为你选择的虚拟扬声器：串流时 Sunshine 把电脑的声音全部转到电视，断开后切回。
- 串流中 Sunshine 意外停止时，15 秒后恢复本机显示器布局。
- 设置、恢复数据和 Sunshine 原设置的备份都放在 `%LOCALAPPDATA%\Couchlight`。

不替代 Sunshine、不创建第二个 Windows 会话；只有在你点击 **下载并安装** 时才会安装 Sunshine、虚拟显示器驱动或 ViGEmBus。只在本机与 Sunshine 通信（`https://localhost:47990`）。所有下载都要经过你同意：上述程序的 GitHub 官方发行文件，以及内置管理页需要、从 nuget.org 下载的 Microsoft WebView2 SDK。

## 命令行

界面中的功能也可以用 PowerShell 7 执行：

```powershell
pwsh -NoProfile -File .\Couchlight.ps1 inspect      # 列出显示器、音频设备和 Steam
pwsh -NoProfile -File .\Couchlight.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus
pwsh -NoProfile -File .\Couchlight.ps1 apply        # 写入 Sunshine（先备份）
pwsh -NoProfile -File .\Couchlight.ps1 start        # 在后台启动监控
pwsh -NoProfile -File .\Couchlight.ps1 install      # 登录时自动启动
pwsh -NoProfile -File .\Couchlight.ps1 status
pwsh -NoProfile -File .\Couchlight.ps1 components          # Sunshine / VDD / ViGEmBus 是否已安装
pwsh -NoProfile -File .\Couchlight.ps1 components-install  # 下载、验证并安装缺少的程序
```

安装版位于 `%LOCALAPPDATA%\Programs\Couchlight`，内置自己的 PowerShell：在该文件夹中运行 `.\pwsh\pwsh.exe -NoProfile -File .\Couchlight.ps1 <命令>`。发布页上的 ZIP 是给想从文件夹直接运行的人：解压后双击 `Couchlight.cmd`（需要 PowerShell 7.4 以上）。如果 Windows 以“未经数字签名”拒绝运行，请在该文件夹中运行一次 `Get-ChildItem -Recurse | Unblock-File`。所有命令见[设置细节](docs/SETUP.md)。

## 限制

- 同一台 Sunshine 主机的所有 Moonlight 客户端共用这份设置，Sunshine 的日志无法区分客户端。
- 电视和电脑共用 Windows 前台焦点，点击桌面窗口可能让游戏暂停。建议使用无边框窗口；部分独占全屏游戏可能不受控制。
- 串流时电脑的声音会全部送到电视，断开前电脑扬声器不会发声。按程序分流音频的功能已在 0.3.0 移除。
- 在树莓派 5 + Windows 11 实机开发。其他硬件需要[你的测试反馈](docs/TESTING.md)。

## 项目

[参与贡献](CONTRIBUTING.md) · [安全](SECURITY.md) · [第三方组件](THIRD_PARTY.md) · [更新日志](CHANGELOG.md)（英文）

独立社区项目，与各厂商无关。

本项目自 0.7.0 起采用 [GNU 通用公共许可证第 3 版或更新版本（GPL-3.0-or-later）](LICENSE)：可以自由使用、修改和分发，但分发修改版时必须同样开放源代码并使用相同许可；本软件不提供任何担保。0.6.1 及以前的版本以 MIT 许可发布。驱动、Steam、Sunshine 和 Moonlight 由各自的许可条款管理。
