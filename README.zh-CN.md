# Couchlight

[English](README.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [设置细节（英文）](docs/SETUP.md) · [测试清单（英文）](docs/TESTING.md) · [MIT 许可](LICENSE)

**电脑照常用，游戏在电视上玩。** 这个 Windows 小工具配合 Sunshine、Moonlight 和虚拟显示器，把 Steam 大屏幕模式和游戏送到电视，桌面留在原来的显示器上；串流时由 Sunshine 把电脑的声音送到电视。

当前为 **v0.6.1 预览版**。需要 Windows 11 x64、Steam、Sunshine，以及 PowerShell 7.4 以上（免费，缺少时会协助安装）。树莓派只是其中一种 Moonlight 客户端。

## 开始使用

1. 安装 [Sunshine](https://github.com/SunshineStream/Sunshine)，确认 [Moonlight](https://moonlight-stream.org/) 普通串流正常。
2. 安装**一个**支持 EDID 的虚拟显示器，例如已签名的 [Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver)，然后重启 Sunshine。
3. 下载并解压到会长期保留的文件夹，例如 `文档\Couchlight`。
4. 双击 **`Couchlight.cmd`**。如果没有 PowerShell 7，它会询问是否用 winget 安装。
5. 点击 **设置…**，确认自动选好的虚拟显示器和分辨率，点击 **保存**。程序会询问是否写入 Sunshine（会先备份原设置，需要管理员权限），以及是否在登录时自动启动。
6. 点击 **创建桌面快捷方式**，之后从桌面打开控制面板。

用 Moonlight 连接并打开 Steam 大屏幕模式。控制面板会显示当前状态、用通俗的话说明遇到的问题，卡住时可以点击 **救援恢复**。

## 控制面板

| 区域 | 显示 | 按钮 |
|---|---|---|
| Couchlight | 监控、开机自动启动、串流、虚拟显示器、问题 | 启动 / 停止、开机自动启动、设置…、救援恢复 |
| Sunshine | Sunshine、开机自动启动、设置是否已应用、电视音频、管理账号、已配对设备 | 启动 / 停止、开机自动启动、配对设备…、账号密码…、打开管理页 |

Couchlight 运行时，右下角时钟旁的通知区域会显示它的图标。双击打开控制面板；右键可以配对、打开 Sunshine 管理页、切换语言或停止。

**配对：** 在 Moonlight 中选择这台电脑，Couchlight 会自动弹出 PIN 码窗口，输入 Moonlight 显示的 PIN 码并点击“配对”即可，无需进入 Sunshine 网页。Sunshine 的管理密码由 Couchlight 管理（账号 `couchlight`，随机生成，只有你的 Windows 账户能解密）；“账号密码…”可以显示和复制，随时都能自己登录。

**语言：** English、繁體中文、简体中文、日本語、한국어。默认跟随 Windows 显示语言；点击控制面板右上角的地球按钮（或任务栏图标菜单中的地球项）可以换成其他语言。

## 功能

- 读取 Sunshine 的显示器列表，自动推荐虚拟显示器和对应的 Sunshine 设置。
- 使用 Sunshine 的扩展显示模式，物理显示器保持开启、可以照常使用。
- 自动找出所有 Steam 游戏库，把大屏幕模式和游戏窗口移到虚拟显示器。默认排除 Wallpaper Engine、SteamVR 等非游戏程序，也可以自行添加。
- 可选择在游戏启动时切换焦点（让手柄有响应）。
- 把 Sunshine 的 `audio_sink` 设为你选择的虚拟扬声器：串流时 Sunshine 把电脑的声音全部转到电视，断开后切回。
- 串流中 Sunshine 意外停止时，15 秒后恢复本机显示器布局。
- 设置、恢复数据和 Sunshine 原设置的备份都放在 `%LOCALAPPDATA%\Couchlight`。

不安装驱动、不替代 Sunshine、不创建第二个 Windows 会话。只在本机与 Sunshine 通信（`https://localhost:47990`）。唯一的下载是内置管理页需要的 Microsoft WebView2 SDK，经你同意后从 nuget.org 下载一次。

## 命令行

界面中的功能也可以用 PowerShell 7 执行：

```powershell
pwsh -NoProfile -File .\Couchlight.ps1 inspect      # 列出显示器、音频设备和 Steam
pwsh -NoProfile -File .\Couchlight.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus
pwsh -NoProfile -File .\Couchlight.ps1 apply        # 写入 Sunshine（先备份）
pwsh -NoProfile -File .\Couchlight.ps1 start        # 在后台启动监控
pwsh -NoProfile -File .\Couchlight.ps1 install      # 登录时自动启动
pwsh -NoProfile -File .\Couchlight.ps1 status
```

如果下载 ZIP 后直接运行脚本，Windows 可能以“未经数字签名”拒绝运行。请在项目文件夹中运行一次 `Get-ChildItem -Recurse | Unblock-File`，或改用 `.cmd` 启动文件，它已处理这个问题。所有命令见[设置细节](docs/SETUP.md)。

## 限制

- 同一台 Sunshine 主机的所有 Moonlight 客户端共用这份设置，Sunshine 的日志无法区分客户端。
- 电视和电脑共用 Windows 前台焦点，点击桌面窗口可能让游戏暂停。建议使用无边框窗口；部分独占全屏游戏可能不受控制。
- 串流时电脑的声音会全部送到电视，断开前电脑扬声器不会发声。按程序分流音频的功能已在 0.3.0 移除。
- 在树莓派 5 + Windows 11 实机开发。其他硬件需要[你的测试反馈](docs/TESTING.md)。

本项目使用 [MIT 许可](LICENSE)。驱动、Steam、Sunshine 和 Moonlight 由各自的许可条款管理。
