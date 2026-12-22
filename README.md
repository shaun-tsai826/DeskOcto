# DeskOcto 桌面像素章魚

一隻會在 macOS 桌面上漫遊、玩捉迷藏、兼當快捷啟動器的像素章魚。

## 編譯與執行

只需要 Command Line Tools，不需要 Xcode。

```bash
./scripts/build.sh
open build/DeskOcto.app
```

## 玩法

| 操作 | 反應 |
|---|---|
| 放著不管 | 走來走去、揮觸手、久了會睡覺 |
| 拖曳 | 身體拉長，放開後掉回地面並壓扁 |
| 點一下 | 冒出一圈 App／網址，選一個打開 |
| 牠躲在螢幕邊緣探頭時點牠 | 「被找到了！」然後跑出來 |
| 躲藏 | 上、下、左、右四邊；隨機露出眼睛或只露觸手；往上移動時用游的 |
| 選單列的小圖示 | 叫牠回來、叫牠去躲、更換寵物、切換大小、管理啟動項目、結束 |

啟動項目存在 `~/Library/Application Support/DeskOcto/launchers.json`。

## 檔案

| 檔案 | 內容 |
|---|---|
| `PetArt.swift` | 姿勢、像素畫布、共用畫法、寵物清單 |
| `Species.swift` | 章魚、水母、史萊姆、小魷魚、貓、狗（新增寵物就加在這裡） |
| `Settings.swift` | 寵物種類與大小的偏好設定 |
| `PetController.swift` | 狀態機、移動、捉迷藏、動畫 |
| `PetWindow.swift` | 透明浮動視窗、點擊與拖曳判斷 |
| `LauncherRing.swift` | 環形啟動選單 |
| `Launcher.swift` | 啟動項目的讀寫與開啟 |
| `StatusMenu.swift` | 選單列選單 |
| `Strings.swift` | 所有介面文字與錯誤訊息 |

開發用：

```bash
# 把每種寵物的各種姿勢排成一張圖
.build/release/DeskOcto --export-sprites out.png
# 讓牠很快就躲、躲幾秒就出來，方便檢查躲藏位置
build/DeskOcto.app/Contents/MacOS/DeskOcto --quick-hide
# 啟動 3 秒後自動點一下寵物，檢查環形選單
build/DeskOcto.app/Contents/MacOS/DeskOcto --demo-ring
```
