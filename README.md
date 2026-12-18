# r41-addon

> 這是**公開** repo。

公會「羅斯福路四段一號」的遊戲內插件 **R41 公會助手**（魔獸世界：永恆，Interface 16001/16002）。

功能：需求互助、開團報名、公會資訊板、小地圖按鈕、開團前提醒、密語 inv 自動邀請、隊長自動發分裝規則、音效設定、`/r41 who` 查看線上誰裝了插件、小地圖圖示右下數字可設定（`/r41 數字`）、成員裝備（`/r41 裝備`）、團長查龍火護符（`/r41 查龍火`）、新版提醒。

## 檔案

- `R41/`：插件本體（`R41.toc`、`Core.lua`、`Gear.lua`、`UI.lua`），整個資料夾放到 `World of Warcraft\_forever_\Interface\AddOns\`
- `tests/core_test.lua`、`tests/gear_test.lua`：在遊戲外跑的 Lua 測試（`lua tests/core_test.lua R41`、`lua tests/gear_test.lua R41`）
- `安裝說明.txt`：給公會成員看的安裝與使用說明

## 版本

| commit | 說明 |
|---|---|
| 「R41 公會助手 v0.1.0」～「v0.4.0」 | 早期測試版 |
| 「R41 公會助手 v0.4.1-BETA」 | 0.4.1 BETA |
| 「R41 公會助手 v0.4.1-BETA-ping」 | Ping 標示按鈕測試版（沒放上網站，0.5 已拿掉） |
| 「R41 公會助手 v0.5.0-BETA」 | **目前 r41.site/addon 提供下載的版本**：拿掉 Ping、圖示數字可設定 |
| 「R41 公會助手 v0.6.0-BETA」 | 成員裝備、團長查龍火護符、新版提醒。**還沒在遊戲裡測過**，還沒放上網站 |

zip 打包檔不進版本控制（見 `.gitignore`），要發佈時從 `R41/` 資料夾重新打包。
