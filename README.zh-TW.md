[English](README.md) | **正體中文**

# Easy2USB

把一台 Windows 電腦上的 USB 裝置，透過家裡的網路給其他電腦或 Hyper-V 虛擬機使用。
圖形介面，按鈕點一點就能完成安裝、分享和連接，不用打指令。
介面有**正體中文**和**英文**，預設跟隨 Windows 顯示語言，也可以在設定選單「語言 / Language」自行切換。

底層使用兩個開源專案（安裝時自動下載）：

- 伺服器端：[usbipd-win](https://github.com/dorssel/usbipd-win)
- 使用者端：[usbip-win2](https://github.com/vadimgrn/usbip-win2)

## 畫面示意

v1.0 介面設計示意圖：

**伺服器端**：USB 插著的那台

![伺服器端](docs/images/server-zh-TW.png)

**使用者端**：要用 USB 的電腦或虛擬機

![使用者端](docs/images/client-zh-TW.png)

## 功能

- 一鍵安裝伺服器端／使用者端，自動設定服務和防火牆
- 裝置狀態一目了然：未分享、已分享、使用中（並顯示是哪台電腦在用）
- 支援 Hyper-V 虛擬機（Default Switch／內部交換器）
- 使用者端可以記住裝置、一鍵重新連接，也能在登入 Windows 時自動連接
- 內建線上更新：從 GitHub Releases 下載，驗證 SHA256，失敗自動還原
- 正體中文／英文介面，跟隨系統或自行選擇

## 需求

- Windows 10 1903 以上（64 位元）、Windows 11
- 系統管理員權限
- 安裝時需要網路

## 下載與使用

1. 到 [Releases](../../releases/latest) 下載最新的 `Easy2USB-vX.Y.Z.zip`，**整個資料夾解壓縮**出來
2. **USB 插著的那台**：雙擊 `Easy2USB-Server.bat` → 按「安裝」→ 在清單裡按「分享」
3. **要用 USB 的那台**：雙擊 `Easy2USB-Client.bat` → 按「安裝」→ 輸入伺服器的電腦名稱或 IP → 按「連線」→ 按「連接」

### Hyper-V：多個 USB 分給多台虛擬機

1. 主機用伺服器端分享所有要用的 USB，勾選「允許誰連進來 → Hyper-V 虛擬機」
2. 每台虛擬機各自安裝使用者端，連接自己要用的那一個
3. 勾選「登入 Windows 時自動連接」，虛擬機開機就會自動接上

虛擬機用 Default Switch 時，建議輸入主機的**電腦名稱**，因為主機在那個網段的 IP 每次重開機都可能改變。

## 網路與安全

**本工具設計給家裡的內網使用。** 外面的網路連不進來，有兩層把關：

1. **路由器**：家用分享器預設會擋掉外網主動連入的連線。除非你自己在路由器設定把 TCP 3240 轉進來（port forwarding）或設成 DMZ，否則外網碰不到這台電腦。
2. **Windows 防火牆**：Easy2USB 只對「同網段」和「Hyper-V 內部網路」開放 TCP 3240，其他來源一律擋掉。

需要知道的幾件事：

- **USB/IP 沒有密碼也沒有加密。** 同一個內網裡的任何人，都能看到並連接你分享的裝置。在自己家沒問題；宿舍、公司、網咖這類多人共用的網路，請不要分享。
- **不要把 3240 port 轉到外網。** 需要從外面使用時，請先連 VPN 回家。
- 安裝時如果選擇把網路改成「私人」，Windows 的檔案分享、網路探索也會跟著對同網段開放，請只在自己家的網路這樣改。
- 使用者端會安裝核心層的虛擬 USB 驅動，請只連你自己信任的伺服器。
- 更新以系統管理員權限執行。維護者請務必替 GitHub 帳號開啟兩步驟驗證（2FA）。
- 請把 Easy2USB 資料夾放在只有你能修改的地方（例如自己的使用者資料夾），因為「自動連接」會以最高權限執行裡面的腳本。

## 常見問題

| 狀況 | 處理方式 |
| --- | --- |
| 使用者端顯示「連不到」 | 伺服器端服務要在執行；網路類型要是「私人」；虛擬機要勾選 Hyper-V；有第三方防火牆的話要允許 TCP 3240 |
| 分享失敗 | 裝置被主機的程式佔用 → 關掉那個程式，或用「⋯ → 強制分享」 |
| 連接失敗 | 剛安裝完使用者端的話，先重新開機 |
| BUSID 變了 | USB 換了插孔。請固定插同一個孔 |
| 音效卡、Webcam 斷斷續續 | 即時串流裝置對網路延遲很敏感，建議走有線網路 |

## 專案結構

```
Easy2USB-Server.bat       伺服器端啟動程式（自動要求系統管理員權限）
Easy2USB-Client.bat       使用者端啟動程式
VERSION                   目前版本，線上更新用它比對
scripts/
  Server-GUI.ps1          伺服器端介面
  Client-GUI.ps1          使用者端介面
  Install-Server.ps1      安裝 usbipd-win、服務、防火牆
  Install-Client.ps1      安裝 usbip-win2
  Client-AutoConnect.ps1  登入時自動連接（排程工作呼叫）
  Common.ps1              共用函式
  GuiCommon.ps1           介面元件、配色、更新提示
  Updater.ps1             線上更新（含 GitHub 專案設定）
  Lang.ps1                正體中文／英文介面文字與語言設定
  Apply-Update.ps1        關閉主程式後覆蓋檔案、失敗自動還原
```

## 發佈新版本（維護者）

1. 修改 `VERSION`（例如 `1.1.0`），在 `CHANGELOG.md` 寫下變更，推上 `main`
2. 在 GitHub 網頁「Draft a new release」，新建和版本相同的 tag（例如 `v1.1.0`），按發佈
3. GitHub Actions 會自動打包 `Easy2USB-v1.1.0.zip` 與 `.sha256`，附加到 Release
4. 舊版使用者下次打開程式，就會看到「有新版本」按鈕

tag 必須和 `VERSION` 一致，否則打包會失敗。

## 授權

Easy2USB 本身採用 [MIT License](LICENSE)。
usbipd-win 與 usbip-win2 不包含在本專案中，是安裝時從它們的官方來源下載，各自依照其授權條款使用。
