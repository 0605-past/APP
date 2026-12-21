# 第三批證據對照表

本表對照第五、六章使用的數據、實驗、程式版本與原始檔。沒有新做實驗。路徑若無特別註明，根目錄為協調端存放區 `docs/`。

## 1. 版本

| 項目 | 版本或日期 | 用途 | 證據 |
|---|---|---|---|
| 現行論文 Word | `資訊工程系-實務專題_v7.docx` | 第三、四章與舊第五、六章的對照底稿 | 桌面 v7，本次未改 |
| 正式語音實驗程式 | Git `ecdf885` | 18 次計分版本；術語校正中文門檻 0.74 | 各次 `speech-runs/run-XX-note.md`；`git show ecdf885:lib/utils/stt_term_correction.dart` |
| 目前工作樹術語校正 | 未提交修改 | 中文 2～3 字門檻 0.55 | 現行 `lib/utils/stt_term_correction.dart`；不是正式語音實驗版本 |
| 事件感知邊界修正後重跑 | 2026-12-21 09:26 台北時間 | 41 案決策矩陣 | `batch3-eval/event-aware-v3-case-matrix.md` |
| 實驗凍結清單 | 2026-12-21 | 環境與雜湊，不是結果 | `experiment-version-manifest.txt` |
| 其後現行功能 | 提交 `78836e5` 的鏡頭拍攝 | 第五章實作範圍 | 程式已加入；無對應量化實驗 |
| 離線結果檔 | 2026-12-10 | 成對分類、舊術語校正、錨點、來源 | 儲存庫 `tool/eval/results.md` |
| 離線重跑 | 2026-12-20 | 工作目錄重跑；術語校正與舊檔不同 | `batch3-eval/results-rerun-20261220.md` |
| 術語校正已提交程式重跑 | 2026-12-20 | 中文 4 字以上完全校正率 50.0% | `batch3-eval/term-correction-head-rerun-20261220.md` |
| 術語校正工作樹重跑 | 2026-12-20 | 中文 2～3 字 53.3%，誤改率 1.8% | `batch3-eval/term-correction-worktree-rerun-20261220.md` |

## 2. 第五、六章數據

| 正文位置 | 數字或事實 | 來源 | 限制 |
|---|---|---|---|
| 表6-1 | T01～T12 歷史通過紀錄 | v7 Word 第六章、v5 操作紀錄 | 不是現行 Whisper 驗證 |
| 表6-2 | F1 0.923，誤合併 2 組 | `tool/eval/results.md`；12 月 20 日重跑相同 | 模擬成對分類 |
| 6.4.2 | 寫入層 5/13，保留率 63.2%，修正成功率 0/2 | `batch3-eval/commit-write-path-results.md` | 修改前寫入層，不是 Chrome 提交實測 |
| 6.4.3 | 同一 10 案修改前 5/10、修改後 10/10 | `batch3-eval/event-aware-v3-case-matrix.md` | 不得與 41/41 交叉計算改善幅度 |
| 6.4.3 | 決策案例 41/41 通過 | 同上，原始輸出 `event-aware-v3-raw-output.md` | 指定文字案例，不是麥克風 |
| 6.4.3 | C01～C09 通過 | 同上 | 回呼測試，不是麥克風 |
| 表6-3 | 18 次基本 CER 與 OpenCC CER | `speech-runs/summary.md`、`basic-cer.md`、各次 note | 參考稿是指定朗讀稿 |
| 表6-4 | Whisper OpenCC 加權 0.0849、平均 0.0871；Chrome 0.5140、0.5183 | `summary.md` | 端到端筆記文字 |
| 表6-4 | Whisper 基本加權 0.1056、平均 0.1067；Chrome 0.5117、0.5172 | `basic-cer.md` | 同上 |
| 表6-5 | 學科加權 CER | 由各次 S/D/I 與參考字元重算 | 每科每引擎只有 3 次 |
| 6.3 | 預設麥克風紀錄 | `phase4-environment-startup.md` | 各次正式紀錄沒有再寫入實際裝置名稱 |
| 6.5.4 | Chrome 試錄 Duplicate keys | `phase4-chrome-trial.md` | 不納入 18 次 |
| 6.5.4 | 試錄重做無紅屏，仍有錯字 | `phase4-chrome-trial-retry.md` | 不納入 18 次 |
| 表6-6 | 術語校正三份結果 | `tool/eval/results.md`；`term-correction-head-rerun-20261220.md`；`term-correction-worktree-rerun-20261220.md` | 舊檔、已提交程式、未提交工作樹分開保留 |
| 6.5.4 | Chrome 停滯次數 2、3、6、7、10、11、14、18 | 各次 `run-XX-note.md` | 第 16 次無 stall，但仍缺最後一句 |
| 表6-7 | 字元比例完全正確率 65.9%～94.8% | `results.md`；12 月 20 日重跑相同 | 只代表備援層 |
| 表6-8 | 不存在來源各 30 筆皆過濾 | `results.md` 實驗四 | 模擬來源；不是語意支持 |
| 6.8 | RQ3 人工標註未做 | `qa-semantic-labeling-sheet-v2.md` | 人工欄空白 |
| 6.10 | 聲紋 30 句未執行 | `voiceprint-single-speaker-30.md` | 只有腳本與空白表 |

## 3. 正式 18 次逐次索引

| 次數 | 稿 | 引擎 | 紀錄 |
|---|---|---|---|
| 1 | A | Whisper | `speech-runs/run-01-note.md` |
| 2 | A | Chrome | `speech-runs/run-02-note.md` |
| 3 | B | Chrome | `speech-runs/run-03-note.md` |
| 4 | B | Whisper | `speech-runs/run-04-note.md` |
| 5 | C | Whisper | `speech-runs/run-05-note.md` |
| 6 | C | Chrome | `speech-runs/run-06-note.md` |
| 7 | A | Chrome | `speech-runs/run-07-note.md` |
| 8 | A | Whisper | `speech-runs/run-08-note.md` |
| 9 | B | Whisper | `speech-runs/run-09-note.md` |
| 10 | B | Chrome | `speech-runs/run-10-note.md` |
| 11 | C | Chrome | `speech-runs/run-11-note.md` |
| 12 | C | Whisper | `speech-runs/run-12-note.md` |
| 13 | A | Whisper | `speech-runs/run-13-note.md` |
| 14 | B | Chrome | `speech-runs/run-14-note.md` |
| 15 | C | Whisper | `speech-runs/run-15-note.md` |
| 16 | A | Chrome | `speech-runs/run-16-note.md` |
| 17 | B | Whisper | `speech-runs/run-17-note.md` |
| 18 | C | Chrome | `speech-runs/run-18-note.md` |

朗讀稿原文見 `batch3-eval/speech-experiment-user-guide.md`。原始音檔與 JSON 在 `speech-runs/raw/` 與 `speech-runs/records/`。

## 4. 正文沒有採用為正式結論的材料

| 材料 | 原因 |
|---|---|
| `summary.md` 的完全漏句率與部分遺漏率 | 整句匹配會把有替換字的句子記成未命中 |
| 課堂日誌時間 | 是預覽與寫入時間，不是聲學時間 |
| 12 月 17 日與 12 月 20 日非正式觀察 | 沒有指定參考稿計分 |
| 舊第六章把 F1 0.923 寫成語音段落去重成績 | 該數字只屬於成對分類 |
| 舊第四章「近似重複即捨棄」 | 已被事件感知寫入取代，見一致性修訂稿 |

## 5. 未完成且不得補造的項目

- 真實課堂錄音與人工參考逐字稿
- 聲紋誤保留與誤排除
- Gemini 實際排版的標記保留率
- RQ3 引用語意支持標註
- 使用者學習成效實驗
- 鏡頭拍攝的辨識或 OCR 正確率
