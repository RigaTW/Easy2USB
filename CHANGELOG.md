# 更新紀錄 / Changelog

## v1.1.0

- 新增英文介面；預設跟隨 Windows 顯示語言，可在設定選單「語言 / Language」切換（跟隨系統／正體中文／English）
- Added an English UI. It follows the Windows display language by default; switch under Settings → 語言 / Language (Follow system / 正體中文 / English)
- 安裝視窗、錯誤訊息、更新提示也一併雙語化 / Installer windows, error messages and update prompts are bilingual too

## v1.0.0

第一個公開版本。

- 伺服器端與使用者端圖形介面
- 一鍵安裝 usbipd-win／usbip-win2，自動設定服務與防火牆
- 裝置狀態標示（未分享／已分享／使用中，並顯示使用中的電腦）
- 支援 Hyper-V 虛擬機連入
- 使用者端可記住裝置、一鍵重新連接、登入時自動連接
- 外部指令加上逾時，網路慢時介面不會凍住
- 修正裝置名稱中文亂碼
- 從 GitHub Releases 線上更新（SHA256 驗證、失敗自動還原）
