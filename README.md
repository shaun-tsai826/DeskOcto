# DeskOcto 桌面像素章魚

一隻會在 macOS 桌面上漫遊、玩捉迷藏、兼當快捷啟動器的像素章魚。

## 編譯與執行

只需要 Command Line Tools，不需要 Xcode。

```bash
./scripts/build.sh
open build/DeskOcto.app
```

同時會產生分享用的 `build/DeskOcto.zip`，內含 App 和授權檔。

## 發佈新版

先修改 `scripts/build.sh` 裡的版本號，提交並推送到 GitHub，再執行：

```bash
./scripts/release.sh
```

會自動編譯、打包，列出說明內容，確認後才發佈到 GitHub Release。加上 `--dry-run` 只試跑不發佈，加上 `--notes 檔案` 可以自己寫這一版的內容。

## 玩法

| 操作 | 反應 |
|---|---|
| 放著不管 | 走來走去、揮觸手、久了會睡覺 |
| 拖曳 | 身體拉長，放開後掉回地面並壓扁 |
| 點一下 | 冒出一圈 App／網址，選一個打開 |
| 牠躲在螢幕邊緣探頭時點牠 | 「被找到了！」然後跑出來 |
| 躲藏 | 上、下、左、右四邊；隨機露出眼睛或只露觸手；往上移動時用游的 |
| 左鍵點選單列的小圖示 | 打開系統資訊面板：CPU、GPU、記憶體、儲存空間、電池、溫度、網路，每 2 秒更新，顏色跟著寵物 |
| 右鍵點小圖示，或按面板上的漢堡按鈕 | 設定選單：叫牠回來、叫牠去躲、更換寵物、切換大小、管理啟動項目、結束 |
| 選單列的小圖示會伸縮 | CPU 越忙，伸縮越快；可在設定選單關閉「負載動畫」 |
| 設定選單的「圖示樣式」 | 小圖示可選彩色或白色 8bit；白色版在淺色選單列上會自動變成黑色 |
| 設定選單的「登入時自動啟動」 | 登入 Mac 後自動打開 DeskOcto；請先把 App 放進「應用程式」資料夾 |
| 隨機說話 | 預設每 5～10 分鐘冒出一句周星馳台詞，大約每說 5 句穿插一次下一個行程；最近說過的台詞不會重複 |
| 設定選單的「說話頻率」 | 偶爾（20～40 分鐘）、普通（5～10 分鐘）、常常（2～4 分鐘）、唐僧（30～60 秒） |
| 設定選單的「嘲諷模式」 | 說話時八成改成看你現在的狀態嗆你，兩成仍是電影台詞；會看：在用哪個 App、用了多久、切換多頻繁、發呆多久、是不是深夜或週末、CPU 和下一個行程；預設關閉 |
| 行程提醒 | 行程開始前 10 分鐘提醒（躲著會先跑出來）；每天第一次開啟或喚醒時報今天行程 |

啟動項目存在 `~/Library/Application Support/DeskOcto/launchers.json`，台詞存在同一個資料夾的 `quotes.json`（字串陣列，可自行增刪）。

嘲諷詞庫是同一個資料夾的 `roasts.json`，依情境分類，可自行增刪；句子裡的 `{App}`、`{多久}`、`{次數}`、`{發呆}`、`{幾點}`、`{CPU}`、`{行程}` 會換成當下的狀態。更新 App 時，新的內建句子會自動補進去，不會動到你改過或刪掉的句子。嘲諷模式只看 App 名稱，不讀視窗標題、內容或按鍵；使用狀態不存檔、不外傳，也不需要額外權限。

系統資訊只在當下顯示，不存檔、不外傳。記憶體壓力是近似值，可能和「活動監視器」不同。

「溫度」顯示 CPU 和左右風扇的溫度。CPU 是晶片內部的溫度（M 系列是所有核心感測器的平均），忙碌時到 80°C 以上很常見。風扇本身沒有溫度計，顯示的是左右風扇旁散熱片的溫度。目前只支援有左右兩顆風扇、且提供 `Th1H` 和 `Th2H` 感測器的 Intel Mac，其他機型只顯示讀得到的項目，都讀不到就顯示「此機型不支援」。

小圖示沒有伸縮時，請檢查「系統設定 → 輔助使用 → 動態效果」：開啟「減少動態效果」時，圖示會停住不動。

行事曆是透過 Mac 內建「行事曆」讀取：在「系統設定 → Internet 帳號」加入 Google 帳號，Google 行事曆就會出現在裡面。

## 檔案

| 檔案 | 內容 |
|---|---|
| `PetArt.swift` | 姿勢、像素畫布、共用畫法、寵物清單 |
| `Species.swift` | 章魚、水母、史萊姆、小魷魚、貓、狗、巧克力蛙（新增寵物就加在這裡） |
| `Settings.swift` | 寵物種類與大小的偏好設定 |
| `PetController.swift` | 狀態機、移動、捉迷藏、動畫 |
| `PetWindow.swift` | 透明浮動視窗、點擊與拖曳判斷 |
| `LauncherRing.swift` | 環形啟動選單 |
| `Launcher.swift` | 啟動項目的讀寫與開啟 |
| `StatusMenu.swift` | 選單列圖示的左右鍵與設定選單 |
| `StatsPanel.swift` | 系統資訊面板的畫面 |
| `StatSection.swift` | 面板每一區的文字與像素圖示 |
| `PanelAccent.swift` | 從寵物調色盤算出面板的顏色 |
| `SystemMonitor.swift` | 每 2 秒取樣一次；面板關著時只讀 CPU |
| `SystemReader.swift` | 向 macOS 讀取系統資訊 |
| `SMC.swift` | 讀取硬體感測器（CPU、GPU 和風扇溫度） |
| `LoginItem.swift` | 登入時自動啟動 |
| `SystemStats.swift` | 系統資訊的資料結構、計算與單位 |
| `LoadAnimator.swift` | 選單列圖示隨 CPU 伸縮的動畫 |
| `MonoIcon.swift` | 白色 8bit 圖示的圖案（新增寵物時在這裡加一份） |
| `Chatter.swift` | 什麼時候說話、說什麼 |
| `Quotes.swift` | 台詞檔與預設台詞 |
| `Roasts.swift` | 嘲諷的情境判斷與預設詞庫 |
| `RoastPack2.swift` | 0.8.0 新增的嘲諷句子 |
| `UsageTracker.swift` | 目前用哪個 App、用了多久、發呆多久 |
| `LineFile.swift` | 台詞檔的讀寫 |
| `CalendarService.swift` | 讀取 Mac 行事曆 |
| `SpeechBubble.swift` | 頭上的對話框 |
| `Strings.swift` | 所有介面文字與錯誤訊息 |
| `Resources/AppIcon.icns` | App icon；圖案畫在 `scripts/icon/main.swift`，改完執行 `./scripts/make-icon.sh` 重新產生 |

開發用：

```bash
# 執行自動化測試（測試在 Tests/DeskOctoTests/）
swift test
# 把每種寵物的各種姿勢排成一張圖
build/DeskOcto.app/Contents/MacOS/DeskOcto --export-sprites out.png
# 讓牠很快就躲、躲幾秒就出來，方便檢查躲藏位置
build/DeskOcto.app/Contents/MacOS/DeskOcto --quick-hide
# 每 8～15 秒說一次話
open build/DeskOcto.app --args --chatty
# 啟動 3 秒後自動點一下寵物，檢查環形選單
build/DeskOcto.app/Contents/MacOS/DeskOcto --demo-ring
```

## 授權

程式碼採用 [MIT 授權條款](LICENSE)。

內建的電影台詞不在 MIT 授權範圍內，權利屬於原著作權人。
