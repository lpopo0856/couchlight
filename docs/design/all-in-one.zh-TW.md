# Couchlight 一體化設計（草案）

狀態：草案，待審閱 · 2026-12-14

## 1. 目標

使用者只需要自己準備 Moonlight 用戶端。PC 這端的一切都由 Couchlight 完成：

- 安裝並設定 Sunshine、虛擬螢幕驅動（Virtual Display Driver，以下稱 VDD）、虛擬手把驅動（ViGEmBus）。
- 自動產生 Sunshine 管理帳密，使用者不用碰 Sunshine 的網頁。
- 在 Couchlight 裡完成 Moonlight 配對（輸入 PIN）。
- 需要時一鍵打開 Sunshine 管理頁並自動登入，也能顯示帳密讓使用者手動登入。

不在範圍內：Moonlight 用戶端、Steam 本身、Sunshine 的付費元件 Virtual HID Broker。

## 2. 授權原則（做法 A）

Couchlight 本身自 0.7.0 起採用 GPL-3.0-or-later（0.6.1 以前為 MIT），和 Sunshine、Moonlight 相同。

Couchlight 不夾帶任何第三方程式（例外：MSI 內附 MIT 授權的 PowerShell 7，見 THIRD_PARTY.md）。安裝時才從各專案的官方發佈頁下載，驗證後安裝。

| 元件 | 來源 | 授權 | Couchlight 的義務 |
|---|---|---|---|
| Sunshine | `SunshineStream/Sunshine` GitHub Releases | GPLv3 | 不轉發，所以沒有提供原始碼的義務。不修改 Sunshine，只改設定和呼叫官方介面 |
| VDD | `VirtualDrivers/Virtual-Display-Driver` Releases | MIT | 顯示授權與來源 |
| ViGEmBus | `nefarius/ViGEmBus` Releases（v1.22.0，已封存） | BSD-3 | 顯示授權與來源。品牌上不使用「ViGEm」當賣點 |
| WebView2 SDK | nuget.org `Microsoft.Web.WebView2` | Microsoft 授權 | 顯示授權與來源 |

安裝前的同意畫面要列出：每個元件的名稱、版本、來源網址、授權，以及「會安裝系統驅動、需要管理員權限」。

## 3. 元件與安裝方式

以下內容已對照 2026-12-14 的官方發佈檔，以及這台電腦上的實際安裝狀態。

| 元件 | 下載檔 | 靜默安裝 | 偵測「已安裝」 |
|---|---|---|---|
| Sunshine | `Sunshine-Windows-AMD64-installer.msi`（只取正式版，不取 pre-release） | `msiexec /i <msi> /qn /norestart` | 解除安裝清單有「Sunshine」，或 `SunshineService` 服務存在 |
| VDD | `VirtualDisplayDriver-x64.Driver.Only.zip`（有 SignPath 簽章） | `pnputil /add-driver MttVDD.inf /install`，再用 SetupAPI 建立 root 裝置（細節待驗證） | 有 friendly name 為「Virtual Display Driver」的裝置 |
| ViGEmBus | `ViGEmBus_1.22.0_x64_x86_arm64.exe`（MSI 型安裝程式） | 靜默參數待驗證（可能是 `/qn` 或 `/exenoui /qn`） | `ViGEmBus` 服務存在 |
| WebView2 SDK | `Microsoft.Web.WebView2` nupkg，只取 WinForms 和 Core 的 DLL 與 `WebView2Loader.dll` | 解壓到 Couchlight 安裝資料夾 | 檔案存在且版本相符 |

**版本鎖定**
- Couchlight 每個版本內建一份 `components.json`，記錄各元件的版本、下載網址和 SHA256。GitHub 發佈檔本身就附有 SHA256 摘要。
- 下載後先比對 SHA256，Windows 驅動再加驗 Authenticode 簽章。任一項不符就停止，不安裝。
- 「檢查元件更新」功能另外做（第 3 階段），不在安裝時自動升級。

**已裝過的電腦（例如這台）**
- 偵測到已安裝就沿用，不重裝，也不降版。介面標示「已安裝（沿用）」。
- VDD 的 `C:\VirtualDisplayDriver\vdd_settings.xml` 若已存在，只補上需要的解析度條目，不覆蓋使用者的其他設定。

## 4. 安裝流程

1. 開啟 Couchlight，若尚未完成設定，自動進入「一體化安裝」精靈。
2. **檢查**：Windows 11 x64、Steam、顯示卡編碼器、網路下載、各元件是否已安裝。
3. **同意畫面**：列出要安裝的元件、版本、授權、來源，以及需要管理員權限。
4. **下載並驗證**：一般權限執行，存到 `%LOCALAPPDATA%\Couchlight\downloads`。
5. **一次 UAC，完成所有需要管理員的工作**：
   - 安裝 Sunshine、VDD、ViGEmBus（缺哪個裝哪個）。
   - 寫入 `vdd_settings.xml` 的解析度條目。
   - 設定 Sunshine 帳密（第 5 節）。
   - 寫入 Couchlight 管理的 Sunshine 設定，加上 `origin_web_ui_allowed = pc`。
   - 重啟 Sunshine 服務。
6. **自動設定**：選虛擬螢幕（以 EDID 辨識）、虛擬喇叭（Steam Streaming Speakers）、解析度。預設與目前手動設定流程相同，使用者可以修改。
7. **配對**：畫面提示打開 Moonlight，在 Couchlight 輸入 PIN（第 7 節）。
8. 完成，啟動監控並開啟開機自動啟動。

失敗處理：每一步都記錄到紀錄檔。管理員步驟中途失敗時，已完成的部分保留，畫面顯示哪一步失敗、可以重試。

## 5. Sunshine 帳密

- **產生**：帳號固定為 `couchlight`，密碼 32 字元隨機（密碼學安全亂數）。
- **寫入**：在第 4 節的 UAC 步驟中執行官方指令 `sunshine.exe --creds couchlight <密碼>`。Sunshine 會寫入 `config\sunshine_state.json`（只存鹽值與雜湊），重啟服務後生效。
- **保存**：密碼用 DPAPI（目前使用者範圍）加密，存成 `%LOCALAPPDATA%\Couchlight\sunshine-cred.bin`。只有同一個 Windows 帳號能解密。
- **已有帳密的使用者**：偵測到 `sunshine_state.json` 已有帳號時，不自動覆蓋，提供兩個選項：
  1. 輸入原本的密碼。Couchlight 用 API 驗證成功後才保存。
  2. 重設為自動產生的密碼（要按 UAC）。
- **驗證**：每次使用前，先用 `GET /api/csrf-token` 搭配 Basic 驗證確認帳密有效。失效時，在介面提示「重新輸入」或「重設」。

## 6. 開啟 Sunshine 管理頁（自動登入）

已確認：Sunshine 管理頁使用 HTTP Basic 驗證，憑證是自簽的。

- Couchlight 內建一個 WebView2 視窗，只用來顯示 `https://localhost:47990/`。
- `BasicAuthenticationRequested` 事件：只對 `localhost:47990` 自動帶入帳密。
- `ServerCertificateErrorDetected` 事件：只接受指紋與 Sunshine `config\credentials\cacert.pem` 相符的憑證，其他一律拒絕。
- 導覽限制：視窗只允許 `https://localhost:47990`，其他網址改用系統預設瀏覽器開啟。
- WebView2 使用者資料放在 `%LOCALAPPDATA%\Couchlight\webview`。
- 若 WebView2 無法使用：改為顯示帳密並開啟系統瀏覽器，使用者手動登入。

不採用的做法：
- 把帳密放在網址裡：不安全，而且 Firefox 會再詢問。
- 本機代理自動加帳密：等於讓本機任何程式都能免密碼操作 Sunshine。

## 7. Moonlight 配對

已確認：Sunshine 的 `/api/pin` 對沒有 Origin／Referer 標頭的程式請求不檢查 CSRF，只要 Basic 帳密正確即可。

- 介面：使用者在 Moonlight 選這台電腦後，Moonlight 會顯示 4 位數 PIN。Couchlight 的「配對」欄位輸入 PIN 和裝置名稱（預設「客廳電視」），按「配對」。
- 新版 Sunshine 送出 PIN 時需要附上 `pairing_id`：先用 `GET /api/pin` 取得等待中的配對，只有一筆時自動選它，多筆時讓使用者選。
- 這台目前的 Sunshine（2026.914）的 API 格式，實作時要再確認，舊版不需要 `pairing_id` 的話要相容。
- 已配對裝置清單（`GET /api/clients/list`）與「取消配對」（`POST /api/clients/unpair`）也放在同一區。

## 8. 控制台介面

Sunshine 區新增以下項目：

```
Sunshine
  狀態              執行中
  開機自動啟動      開啟
  Couchlight 設定   已套用
  電視音訊          串流時全部轉到 Steam Streaming Speakers
  帳號密碼          couchlight / ••••••••   [顯示] [複製] [重設]
  已配對裝置        客廳電視（樹莓派）
  [啟動/停止] [開啟/關閉開機自動啟動] [配對新裝置…] [開啟管理頁]
```

- 「顯示」才會露出密碼，30 秒後自動遮回。「複製」複製到剪貼簿。
- 「重設」重新產生密碼並寫入 Sunshine，需要按 UAC，也會重啟 Sunshine。
- 新增「元件」區或對話框：列出 Sunshine、VDD、ViGEmBus、WebView2 的版本、來源和授權，並提供「重新安裝」。

## 9. 解除安裝

- Couchlight 解除安裝時，詢問是否一併移除它安裝的元件。預設只移除 Couchlight 自己的檔案與捷徑。
- 只移除當初由 Couchlight 安裝的元件（安裝時記錄在 `installed-components.json`）。原本就有的元件一律不動。
- Sunshine 設定還原：沿用現有的 `unapply`。

## 10. 安全考量

- 所有下載都必須通過 SHA256 比對，驅動還要通過簽章驗證，否則不安裝。
- Sunshine 管理頁限制為只有本機能開（`origin_web_ui_allowed = pc`）。
- 帳密只用 DPAPI 加密保存，不寫入紀錄檔，也不放在指令列以外的地方。
  - `--creds` 在提權的程序中執行。一般權限的程序讀不到提權程序的指令列，可以接受。
  - 之後可以改成直接寫入 `sunshine_state.json`，避免經過指令列，但那是內部格式，比較脆弱。
- WebView2 只信任 Sunshine 自己的憑證，只允許 localhost 網址。

## 11. 分階段實作

進度：第 1 階段於 0.4.0 完成；第 2 階段（內嵌管理頁）與配對請求自動跳出 PIN 視窗、工作列圖示、影像編碼選項於 0.5.0 完成；0.6 加入五種語言與地球語言選單；0.7.0 改用 MSI 安裝（每位使用者各自安裝、內附 PowerShell 7、`Couchlight.exe` 啟動器、升級與解除安裝），這是第 4 階段「安裝與解除安裝」的一部分。第 3 階段（代裝 Sunshine、VDD、ViGEmBus）在 0.8.0（尚未發佈）完成：清單寫在 `src/Components.ps1`（不是另外的 `components.json`）；VDD 用 SetupAPI 建立 `Root\MttVDD` 裝置並安裝驅動（`src/DeviceSetup.cs`，同 devcon install）；ViGEmBus 用 `/exenoui /qn /norestart`；首次啟動缺元件時自動開「必要程式」視窗；記錄由 Couchlight 安裝的項目，解除安裝 Couchlight 時只詢問移除這些。尚未做：`vdd_settings.xml` 只在不存在時放入預設檔，還不會補解析度條目；「檢查元件更新」。

1. **帳密與配對**（不需要下載任何東西，現在的安裝就能用）：產生／匯入帳密、DPAPI 保存、顯示／複製／重設、PIN 配對、已配對清單。
2. **內嵌管理頁**：下載 WebView2 SDK、自動登入、憑證鎖定。
3. **元件安裝**：`components.json`、下載與驗證、Sunshine MSI、VDD、ViGEmBus 靜默安裝、一次 UAC 的整合流程、同意畫面。
4. **一體化精靈與解除安裝**：首次啟動精靈、元件清單、解除安裝選項、檢查更新。

每個階段結束都發一個預覽版，並在這台電腦上實測。

## 12. 決定事項 / 待驗證

1. 已決定：帳號名稱固定為 `couchlight`。
2. 已決定：開發者這台電腦直接重設成自動產生的密碼。一般使用者仍提供「輸入原密碼／重設」兩個選項。
3. 已決定：Sunshine 只安裝正式版（不取 pre-release）。
4. 已實作，尚未在乾淨電腦上實測：VDD root 裝置建立（SetupAPI）、ViGEmBus 靜默參數 `/exenoui /qn /norestart`、Sunshine MSI 靜默安裝。這台電腦三個都已裝，所以只驗證了下載、雜湊、簽章與「已安裝就不動」。
5. ViGEmBus 已停止維護，未來可能需要替代方案。目前 Sunshine 的免費手把模擬仍依賴它。
