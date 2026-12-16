# Couchlight

[English](README.md) · [简体中文](README.zh-CN.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [設定細節](docs/SETUP.md) · [測試清單](docs/TESTING.md) · [GPL-3.0 授權](LICENSE)

**電腦照常用，遊戲在電視上玩。** 這個 Windows 小工具配合 Sunshine、Moonlight 和虛擬螢幕，把 Steam 大螢幕模式和遊戲送到電視，桌面留在原本的螢幕上；串流時由 Sunshine 把電腦的聲音送到電視。

目前為 **v0.8.0 預覽版**。需要 Windows 11 x64、Steam、Sunshine；PowerShell 7 已內附。樹莓派只是其中一種 Moonlight 客戶端。

## 開始使用

1. 從[最新版本](https://github.com/lpopo0856/couchlight/releases)下載 **`.msi`** 並開啟。只安裝給你的 Windows 帳號（不需要管理員權限），已內附 PowerShell 7。安裝檔還沒有程式碼簽章，Windows 可能顯示「Windows 已保護您的電腦」：按 **其他資訊** → **仍要執行**。
2. 保持勾選 **Launch Couchlight**，按 **Finish**。之後可以從開始功能表、桌面捷徑或時鐘旁的圖示開啟 Couchlight。
3. Couchlight 會檢查需要搭配的三個免費程式：[Sunshine](https://github.com/SunshineStream/Sunshine)（串流伺服器）、[Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver)（給遊戲用的虛擬螢幕）和 [ViGEmBus](https://github.com/nefarius/ViGEmBus)（虛擬手把）。缺少的會列在 **必要程式** 視窗，清楚寫出要下載什麼：固定版本的 GitHub 官方發行檔，下載後核對 SHA-256 與發行者簽章。按 **下載並安裝**，同意一次系統管理員權限即可。已經裝好的不會更動。由 Couchlight 安裝的 Sunshine 會直接設好由 Couchlight 管理的管理員密碼，不需要打開 Sunshine 網頁。如果要求重新開機，請重新啟動 Windows。
4. 按 **設定…**，確認自動選好的虛擬螢幕和解析度，按 **儲存**。程式會詢問是否寫入 Sunshine（會先備份原設定，需要管理員權限），以及是否在登入時自動啟動。
5. 如果你在用 Couchlight 之前就用過 Sunshine：按 **帳號密碼…**，選 **用目前的密碼**（輸入你原本的 Sunshine 帳號密碼）或 **重設為新的隨機密碼**。
6. 配對：在電視的 Moonlight 選這台電腦，Couchlight 的 PIN 視窗會自動出現，輸入 PIN 按 **配對**。
7. 更新時直接安裝新版 MSI；移除請到 **設定 → 應用程式**。如果三個程式中有由 Couchlight 安裝的，解除安裝時會詢問是否一併移除；你自己安裝的程式不會被移除，也不會被問到。你的設定保留在 `%LOCALAPPDATA%\Couchlight`。

用 Moonlight 連線並開啟 Steam 大螢幕模式。控制台會顯示目前狀態、用白話說明遇到的問題，卡住時可以按 **救援還原**。

## 控制台

| 區塊 | 顯示 | 按鈕 |
|---|---|---|
| Couchlight | 監控、開機自動啟動、串流、虛擬螢幕、問題 | 啟動 / 停止、開機自動啟動、設定…、救援還原 |
| Sunshine | Sunshine、開機自動啟動、設定是否已套用、電視音訊、管理帳號、已配對裝置 | 啟動 / 停止、開機自動啟動、配對裝置…、帳號密碼…、開啟管理頁 |

Couchlight 執行時，右下角時鐘旁的通知區會有它的圖示。雙擊開啟控制台；按右鍵可以配對、開啟 Sunshine 管理頁、切換語言或停止。

**配對：** 在 Moonlight 選這台電腦，Couchlight 會自動跳出 PIN 視窗，輸入 Moonlight 顯示的 PIN 按「配對」即可，不需要進入 Sunshine 網頁。視窗會顯示請求來自哪裡（你的區網、VPN 或網際網路）和剩餘的有效時間；不認得的裝置按「拒絕」。在已配對清單裡按「暫停」，可以讓某台裝置暫時不能連線，而不必解除配對。Sunshine 的管理密碼由 Couchlight 管理（帳號 `couchlight`，隨機產生，只有你的 Windows 帳號能解密）；「帳號密碼…」可以顯示和複製，隨時都能自己登入。

**語言：** English、繁體中文、简体中文、日本語、한국어。預設跟隨 Windows 顯示語言；按控制台右上角的地球按鈕（或工作列圖示選單裡的地球項目）可以改成其他語言。

## 功能

- 讀取 Sunshine 的螢幕清單，自動建議虛擬螢幕和對應的 Sunshine 設定。
- 使用 Sunshine 的延伸螢幕模式，實體螢幕保持開啟、可以照常使用。
- 自動找出所有 Steam 遊戲庫，把大螢幕模式和遊戲視窗移到虛擬螢幕。預設排除 Wallpaper Engine、SteamVR 等非遊戲程式，也可以自行新增。
- 可選擇在遊戲啟動時切換焦點（讓手把有反應）。
- 把 Sunshine 的 `audio_sink` 設成你選的虛擬喇叭：串流時 Sunshine 把電腦的聲音全部轉到電視，斷線後切回。
- 串流中 Sunshine 意外停止時，15 秒後還原本機螢幕排列。
- 設定、還原資料和 Sunshine 原設定的備份都放在 `%LOCALAPPDATA%\Couchlight`。

不取代 Sunshine、不建立第二個 Windows 工作階段；只有在你按 **下載並安裝** 時才會安裝 Sunshine、虛擬螢幕驅動或 ViGEmBus。只在本機和 Sunshine 溝通（`https://localhost:47990`）。所有下載都要經過你同意：上述程式的 GitHub 官方發行檔，以及內建管理頁需要、從 nuget.org 下載的 Microsoft WebView2 SDK。

## 命令列

介面裡的功能也可以用 PowerShell 7 執行：

```powershell
pwsh -NoProfile -File .\Couchlight.ps1 inspect      # 列出螢幕、音訊裝置和 Steam
pwsh -NoProfile -File .\Couchlight.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus
pwsh -NoProfile -File .\Couchlight.ps1 apply        # 寫入 Sunshine（先備份）
pwsh -NoProfile -File .\Couchlight.ps1 start        # 在背景啟動監控
pwsh -NoProfile -File .\Couchlight.ps1 install      # 登入時自動啟動
pwsh -NoProfile -File .\Couchlight.ps1 status
pwsh -NoProfile -File .\Couchlight.ps1 components          # Sunshine / VDD / ViGEmBus 是否已安裝
pwsh -NoProfile -File .\Couchlight.ps1 components-install  # 下載、驗證並安裝缺少的程式
```

安裝版位於 `%LOCALAPPDATA%\Programs\Couchlight`，內附自己的 PowerShell：在該資料夾執行 `.\pwsh\pwsh.exe -NoProfile -File .\Couchlight.ps1 <命令>`。發佈頁上的 ZIP 是給想從資料夾直接執行的人：解壓縮後雙擊 `Couchlight.cmd`（需要 PowerShell 7.4 以上）。如果 Windows 以「未經數位簽署」拒絕執行，請在該資料夾執行一次 `Get-ChildItem -Recurse | Unblock-File`。所有命令見[設定細節](docs/SETUP.md)。

## 限制

- 同一台 Sunshine 主機的所有 Moonlight 用戶端共用這份設定，Sunshine 的紀錄無法分辨用戶端。
- 電視和 PC 共用 Windows 前景焦點，點到桌面視窗可能讓遊戲暫停。建議使用無邊框視窗；部分獨佔全螢幕遊戲可能不受控制。
- 串流時電腦的聲音會全部送到電視，電腦喇叭在斷線前不會出聲。逐一程式的音訊分流已在 0.3.0 移除。
- 在樹莓派 5 + Windows 11 實機開發。其他硬體需要[你的測試回報](docs/TESTING.md)。

## 專案

[參與貢獻](CONTRIBUTING.md) · [安全性](SECURITY.md) · [第三方元件](THIRD_PARTY.md) · [更新紀錄](CHANGELOG.md)（英文）

獨立社群專案，與各廠商無關。

本專案自 0.7.0 起採用 [GNU 通用公眾授權條款第 3 版或更新版本（GPL-3.0-or-later）](LICENSE)：可以自由使用、修改和散布，但散布修改版時必須同樣開放原始碼並使用相同授權；本軟體不提供任何擔保。0.6.1 以前的版本以 MIT 授權發佈。驅動、Steam、Sunshine 和 Moonlight 由各自的授權條款管理。
