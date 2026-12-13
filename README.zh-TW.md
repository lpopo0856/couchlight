# Couchlight

[English](README.md) · [简体中文](README.zh-CN.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [設定細節](docs/SETUP.md) · [測試清單](docs/TESTING.md) · [MIT 授權](LICENSE)

**電腦照常用，遊戲在電視上玩。** 這個 Windows 小工具配合 Sunshine、Moonlight 和虛擬螢幕，把 Steam 大螢幕模式和遊戲送到電視，桌面留在原本的螢幕上；串流時由 Sunshine 把電腦的聲音送到電視。

目前為 **v0.6.1 預覽版**。需要 Windows 11 x64、Steam、Sunshine，以及 PowerShell 7.4 以上（免費，缺少時會協助安裝）。樹莓派只是其中一種 Moonlight 客戶端。

## 開始使用

1. 安裝 [Sunshine](https://github.com/SunshineStream/Sunshine)，用 [Moonlight](https://moonlight-stream.org/) 完成配對，確認一般串流正常。
2. 安裝**一台**支援 EDID 的虛擬螢幕，例如已簽署的 [Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver)，然後重新啟動 Sunshine。
3. 下載並解壓縮到會長期保留的資料夾，例如 `文件\Couchlight`。
4. 雙擊 **`Couchlight.cmd`**。如果沒有 PowerShell 7，它會詢問是否用 winget 安裝。
5. 按 **設定…**，確認自動選好的虛擬螢幕和解析度，按 **儲存**。程式會詢問是否寫入 Sunshine（會先備份原設定，需要管理員權限），以及是否在登入時自動啟動。
6. 按 **建立桌面捷徑**，之後從桌面打開控制台。

用 Moonlight 連線並開啟 Steam 大螢幕模式。控制台會顯示目前狀態、用白話說明遇到的問題，卡住時可以按 **救援還原**。

## 控制台

| 區塊 | 顯示 | 按鈕 |
|---|---|---|
| Couchlight | 監控、開機自動啟動、串流、虛擬螢幕、問題 | 啟動 / 停止、開機自動啟動、設定…、救援還原 |
| Sunshine | Sunshine、開機自動啟動、設定是否已套用、電視音訊、管理帳號、已配對裝置 | 啟動 / 停止、開機自動啟動、配對裝置…、帳號密碼…、開啟管理頁 |

Couchlight 執行時，右下角時鐘旁的通知區會有它的圖示。雙擊開啟控制台；按右鍵可以配對、開啟 Sunshine 管理頁、切換語言或停止。

**配對：** 在 Moonlight 選這台電腦，Couchlight 會自動跳出 PIN 視窗，輸入 Moonlight 顯示的 PIN 按「配對」即可，不需要進入 Sunshine 網頁。Sunshine 的管理密碼由 Couchlight 管理（帳號 `couchlight`，隨機產生，只有你的 Windows 帳號能解密）；「帳號密碼…」可以顯示和複製，隨時都能自己登入。

**語言：** English、繁體中文、简体中文、日本語、한국어。預設跟隨 Windows 顯示語言；按控制台右上角的地球按鈕（或工作列圖示選單裡的地球項目）可以改成其他語言。

## 功能

- 讀取 Sunshine 的螢幕清單，自動建議虛擬螢幕和對應的 Sunshine 設定。
- 使用 Sunshine 的延伸螢幕模式，實體螢幕保持開啟、可以照常使用。
- 自動找出所有 Steam 遊戲庫，把大螢幕模式和遊戲視窗移到虛擬螢幕。預設排除 Wallpaper Engine、SteamVR 等非遊戲程式，也可以自行新增。
- 可選擇在遊戲啟動時切換焦點（讓手把有反應）。
- 把 Sunshine 的 `audio_sink` 設成你選的虛擬喇叭：串流時 Sunshine 把電腦的聲音全部轉到電視，斷線後切回。
- 串流中 Sunshine 意外停止時，15 秒後還原本機螢幕排列。
- 設定、還原資料和 Sunshine 原設定的備份都放在 `%LOCALAPPDATA%\Couchlight`。

不安裝驅動、不取代 Sunshine、不建立第二個 Windows 工作階段。只在本機和 Sunshine 溝通（`https://localhost:47990`）。唯一的下載是內建管理頁需要的 Microsoft WebView2 SDK，經你同意後從 nuget.org 下載一次。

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
