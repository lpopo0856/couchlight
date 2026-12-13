# Couchlight

[English](README.md) · [設定細節](docs/SETUP.md) · [測試清單](docs/TESTING.md) · [MIT 授權](LICENSE)

**電腦照常用，遊戲在電視上玩。** 這個 Windows 小工具配合 Sunshine、Moonlight 和虛擬螢幕，把 Steam 大螢幕模式和遊戲送到電視，桌面留在原本的螢幕上；串流時由 Sunshine 把電腦的聲音送到電視。

目前為 **v0.5.0 預覽版**。需要 Windows 11 x64、Steam、Sunshine，以及 PowerShell 7.4 以上（免費，缺少時會協助安裝）。樹莓派只是其中一種 Moonlight 客戶端。

## 開始使用

1. 安裝 [Sunshine](https://github.com/SunshineStream/Sunshine)，用 [Moonlight](https://moonlight-stream.org/) 完成配對，確認一般串流正常。
2. 安裝**一台**支援 EDID 的虛擬螢幕，例如已簽署的 [Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver)，然後重新啟動 Sunshine。
3. 下載並解壓縮到會長期保留的資料夾，例如 `文件\Couchlight`。
4. 雙擊 **`Couchlight.cmd`**。如果沒有 PowerShell 7，它會詢問是否用 winget 安裝。
5. 按 **設定…**，確認自動選好的虛擬螢幕和解析度，按 **儲存**。程式會詢問是否寫入 Sunshine（會先備份原設定，需要管理員權限），以及是否在登入時自動啟動。
6. 按 **建立桌面捷徑**，之後從桌面打開控制台。

用 Moonlight 連線並開啟 Steam 大螢幕模式。控制台會顯示目前狀態、用白話說明遇到的問題，卡住時可以按 **救援還原**。

## 控制台

| 顯示 | 按鈕 |
|---|---|
| 監控程式、Sunshine、Sunshine 設定是否已套用 | 啟動 / 停止監控 |
| 串流狀態、虛擬螢幕 | 設定…、套用到 Sunshine |
| 把聲音送到電視的虛擬喇叭 | 開機自動啟動 開 / 關 |
| 監控遇到的問題 | 救援還原（停止、還原螢幕排列） |
| 最近紀錄 | 建立桌面捷徑、紀錄檔、說明 |

介面語言跟隨 Windows 顯示語言（繁體中文或英文）。

## 功能

- 讀取 Sunshine 的螢幕清單，自動建議虛擬螢幕和對應的 Sunshine 設定。
- 使用 Sunshine 的延伸螢幕模式，實體螢幕保持開啟、可以照常使用。
- 自動找出所有 Steam 遊戲庫，把大螢幕模式和遊戲視窗移到虛擬螢幕。預設排除 Wallpaper Engine、SteamVR 等非遊戲程式，也可以自行新增。
- 可選擇在遊戲啟動時切換焦點（讓手把有反應）。
- 把 Sunshine 的 `audio_sink` 設成你選的虛擬喇叭：串流時 Sunshine 把電腦的聲音全部轉到電視，斷線後切回。
- 串流中 Sunshine 意外停止時，15 秒後還原本機螢幕排列。
- 設定、還原資料和 Sunshine 原設定的備份都放在 `%LOCALAPPDATA%\Couchlight`。

不安裝驅動、不取代 Sunshine、不建立第二個 Windows 工作階段，也不會連線到網路。

## 命令列

介面裡的功能也可以用 PowerShell 7 執行：

```powershell
pwsh -NoProfile -File .\Couchlight.ps1 inspect      # 列出螢幕、音訊裝置和 Steam
pwsh -NoProfile -File .\Couchlight.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus
pwsh -NoProfile -File .\Couchlight.ps1 apply        # 寫入 Sunshine（先備份）
pwsh -NoProfile -File .\Couchlight.ps1 start        # 在背景啟動監控
pwsh -NoProfile -File .\Couchlight.ps1 install      # 登入時自動啟動
pwsh -NoProfile -File .\Couchlight.ps1 status
```

如果下載 ZIP 後直接執行腳本，Windows 可能以「未經數位簽署」拒絕執行。請在專案資料夾執行一次 `Get-ChildItem -Recurse | Unblock-File`，或改用 `.cmd` 啟動檔，它已處理這個問題。所有命令見[設定細節](docs/SETUP.md)。

## 限制

- 同一台 Sunshine 主機的所有 Moonlight 用戶端共用這份設定，Sunshine 的紀錄無法分辨用戶端。
- 電視和 PC 共用 Windows 前景焦點，點到桌面視窗可能讓遊戲暫停。建議使用無邊框視窗；部分獨佔全螢幕遊戲可能不受控制。
- 串流時電腦的聲音會全部送到電視，電腦喇叭在斷線前不會出聲。逐一程式的音訊分流已在 0.3.0 移除。
- 在樹莓派 5 + Windows 11 實機開發。其他硬體需要[你的測試回報](docs/TESTING.md)。

本專案使用 [MIT 授權](LICENSE)。驅動、Steam、Sunshine 和 Moonlight 由各自的授權條款管理。
