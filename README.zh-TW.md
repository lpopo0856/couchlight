# LivingRoom Bridge

[English](README.md) · [設定細節](docs/SETUP.md) · [測試清單](docs/TESTING.md) · [MIT 授權](LICENSE)

**關掉電腦螢幕，在客廳用手把玩 Steam。** 這個 Windows 小工具配合 Sunshine、Moonlight 和虛擬顯示器，把 Steam 大螢幕模式與支援的遊戲視窗移到電視端。可選擇讓 PC 上的影片和遊戲使用不同音訊輸出。

目前為 **v0.1.0 預覽版**。需要 Windows 11 x64、PowerShell 7.4 以上和 Steam。樹莓派只是其中一種 Moonlight 客戶端。

## 第一次設定

1. 先安裝 [Sunshine](https://github.com/SunshineStream/Sunshine)，用 [Moonlight](https://moonlight-stream.org/) 完成配對並測試普通串流。
2. 從原廠取得已簽署的 [VDD](https://github.com/VirtualDrivers/Virtual-Display-Driver) 或其他支援 EDID 的虛擬螢幕。建立一台，讓 Windows 在平常使用時中斷連接這台顯示器，保留驅動。重新啟動 Sunshine。
3. 將專案解壓至固定、可信任的資料夾，使用一般使用者開啟 PowerShell 7。先列出裝置，再執行設定精靈。

```powershell
pwsh -NoProfile -File .\Bridge.ps1 inspect
pwsh -NoProfile -File .\Bridge.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus
```

4. 選擇虛擬顯示器，確認後輸入 `YES`。設定檔會放在 `%LOCALAPPDATA%\LivingRoomBridge`。工具不會直接寫入 Sunshine。
5. 備份原本的 `sunshine.conf`，把產生的 `sunshine-snippet.txt` 逐項合併，同名設定只留一份。重新啟動 Sunshine。Moonlight 啟用遊戲最佳化，並選擇相同解析度與幀率。
6. 尚未開始串流前執行下列命令，保持視窗開啟，再用 Moonlight 連線 Steam Big Picture。

```powershell
pwsh -NoProfile -File .\Bridge.ps1 run
```

驗證正常後，另開終端機執行 `pwsh -File .\Bridge.ps1 install`，下次 Windows 登入時就會啟動。請保留專案位置。

## 選用音訊分流

結束串流後先執行 `stop`，在 setup 命令後加上 `-Audio`，選 Steam Streaming Speakers 等虛擬播放裝置，更新 Sunshine 設定。Moonlight 要啟用「在主機播放音訊」，搭配明確指定的 audio_sink。啟動監控前確認 Windows 預設是自己的喇叭或耳機。建議測試遊戲音效和瀏覽器能否各自播放。

音訊分流使用未公開的 Windows 介面，預設關閉。遊戲若先關閉，可能需要在未串流時重新開啟一次，才可完成音訊還原。不要刪除 routes.json。

## 停止與還原

```powershell
pwsh -File .\Bridge.ps1 status
pwsh -File .\Bridge.ps1 stop
pwsh -File .\Bridge.ps1 restore
pwsh -File .\Bridge.ps1 uninstall
```

請先斷線。uninstall 會移除本工具的登入捷徑，保留個人設定檔。另行還原 Sunshine 和 Moonlight 原本選項。虛擬顯示器的啟用和還原由 Sunshine 管理。

## 限制

- Windows 仍共用前景焦點，點到 PC 視窗後，電視端遊戲可能暫停。建議使用無邊框視窗。
- 同一 Sunshine 主機的所有串流用戶都會套用。程式不靠裝置名稱驗證身分。
- 自動定位會處理設定的 Steam 遊戲庫內有視窗的程式，部分啟動器或獨佔全螢幕遊戲可能例外。
- 專用版曾於 Windows 和樹莓派 5 實機測試。通用版已做離線與隔離流程測試，尚未驗證所有硬體組合。

本專案使用 [MIT 授權](LICENSE)。驅動、Steam、Sunshine 和 Moonlight 由各自的授權條款管理。
