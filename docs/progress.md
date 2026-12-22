# DeskOcto 進度與交接

> 更新：2026-12-22（在 M4 Mac mini 上）
> 用途：換電腦或隔天繼續時，先讀這份。

## 現在的狀態

| 項目 | 內容 |
|---|---|
| 正在做 | 0.3.0：選單列系統資訊面板與負載動畫 |
| 分支 | `feature/system-monitor`（還沒合併回 `main`） |
| `main` | 停在已發佈的 v0.2.1 |
| 規格 | `docs/specs/system-monitor/`：`prd.md`、`requirements.md`、`tasks.md`，都已確認 |
| 進度 | 任務 1～8 完成；任務 9 的 M4 部分全部通過（含滑鼠操作），**只剩 Intel MBP 驗證**；任務 10 未開始 |

## 在 MBP 上接續

### 1. 拿到程式碼

已經有 DeskOcto 資料夾：

```bash
git status
git fetch
git switch feature/system-monitor
git pull
```

`git status` 如果列出還沒 commit 的修改，先處理好再切換分支。

還沒有的話：

```bash
git clone -b feature/system-monitor https://github.com/shaun-tsai826/DeskOcto
cd DeskOcto
```

### 2. 編譯與測試

```bash
./scripts/build.sh
swift test
```

- `build.sh` 最後要出現兩行「完成」。
- `swift test` 應該是 57 個測試全部通過。

### 3. 打開新版

先從選單列結束舊版，再執行：

```bash
open build/DeskOcto.app
```

### 4. 逐項確認（任務 9，需求 11.2）

MBP 才能測：

- [ ] Intel 版可以正常打開
- [ ] 電池百分比和選單列的電池圖示相同（5.1）
- [ ] 拔掉電源顯示「使用電池」，充電時顯示「充電中」，充飽或沒在充電時顯示「已接電源」（5.1）
- [ ] CPU、記憶體和「活動監視器」差不多；記憶體各項差距在 0.5 GB 以內（3.3）
- [ ] 儲存空間和 Finder 差不多（4.3）
- [ ] 圖示會伸縮，CPU 忙的時候變快（8.2）
- [ ] 左鍵開面板，右鍵和漢堡按鈕開設定選單（1.1、7.1、7.2）

已在 M4 Mac mini 上由使用者實際操作確認（2026-12-22），MBP 不必重測：

- [x] 按住 Control 再點圖示，出現設定選單（7.2）
- [x] 從漢堡選單選「新增網址…」，跳出的視窗沒有被面板擋住（7.4）
- [x] 更換寵物，圖示和面板顏色一起換（1.7、8.4）
- [x] 圖示伸縮時，旁邊的圖示不會移動（8.5）
- [x] 選單的「負載動畫」可以關閉和打開（9.2）
- [x] 系統設定打開「減少動態效果」後，圖示馬上停住；測完記得改回來（9.4）

要讓 CPU 忙 15 秒（會自動停止）：

```bash
for i in {1..$(sysctl -n hw.ncpu)}; do (perl -e 'alarm 15; 1 while 1' &) ; done
```

### 5. 請 Claude 接手

在 DeskOcto 資料夾開啟 Claude Code，貼上這段，並附上第 4 步的結果：

```text
請先讀 docs/progress.md 和 docs/specs/system-monitor/ 的三份規格，接續任務 9。
我在 Intel MBP 上的驗證結果是：（寫在這裡）
```

## 接下來要做的事

1. **任務 9**：把 MBP 結果寫進 `tasks.md`；有問題就先寫會失敗的測試再修正。全部通過後打勾。
2. **任務 10**：更新 `README.md`（玩法、檔案表），`scripts/build.sh` 的版本號改為 0.3.0，build 編號改為 4。
3. 合併回 `main`：由使用者確認後再做。
4. 發佈 Release：由使用者決定。版本號 commit 並 push 到 `main` 後，執行 `./scripts/release.sh`。

## 容易踩到的地方

- **`no such module 'Testing'`**：Command Line Tools 太舊，沒有 Swift Testing。不影響 App 執行，先記錄版本（`swift --version`），再決定要不要更新。
- **編譯錯誤只出現在 MBP**：可能是兩台的 Swift 版本不同。M4 用的是 Swift 6.4.4。
- **網路速度偶爾顯示「—」**：剛打開面板，或系統計數器約每 4 GB 歸零時會這樣，2 秒後恢復。
- **記憶體壓力是近似值**：Apple 沒有公布正式算法。
- **CPU 小圖剛開始很空**：每 2 秒多一條，2 分鐘後才會畫滿。
- **commit 身分**：repo 是公開的，commit 前用 `git config user.email` 確認是 GitHub 的 noreply 信箱。

## 已經決定、不用再討論的事

- 負載只看 CPU，不看記憶體；桌面上的小廢物不跟著變形。
- 系統資訊不存檔、不外傳。
- 面板採用像素風，顏色跟著寵物；圖示採用「明顯伸縮」。
- 系統的「減少動態效果」優先於 App 的「負載動畫」開關。

## 未來版本的想法（這一版不做）

- 降低 App 平常的 CPU 用量：v0.2.1 原本就約 6.8%（單一核心，M4），可能和桌面寵物的動畫有關，還沒查證。
