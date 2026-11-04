# 專題定位與功能邊界

> 文件用途：開發依據（非口試報告）。  
> 核心原則：**不做 NotebookLM 台灣版**，做 **即時課堂多模態筆記系統**。

---

## 1. 專題定位（一句話）

**面向修課情境的「即時語音筆記 + 投影片時間軸 + 可溯源 AI 問答」整合系統**，以 Flutter 前端與 n8n 可自建工作流為架構，解決 NotebookLM 等工具**無法在上课當下**同步處理「老師正在講」與「投影片內容」的問題。

---

## 2. 我們要解決的問題（NotebookLM 沒有主打）

| 痛點 | 說明 |
|------|------|
| 課中即時 | 上課時邊聽邊記，不能等下課才上傳 PDF |
| 語音 + 投影片同步 | 老師講到第 N 段時插入的投影片，要留在**那個語音位置** |
| 課程結構 | 依「課程 → 章節」管理一學期內容，不是單一 Notebook |
| 資料自主 | n8n + API 可自建，資料路徑可說明、可替換 |
| 問答可溯源 | AI 回答需標示引用逐字稿或哪張投影片（口試可展示） |

---

## 3. 與 NotebookLM 的邊界（口試／開發都要遵守）

### 我們**不做**（避免被視為複製）

- 以「上傳 PDF / 網路搜尋來源」為核心的 Notebook 研究流程
- 左側「Fast Research 搜尋網路 → 勾選來源 → 生成 Notebook」
- 功能大拼盤：測驗、心智圖、簡報、學習卡全部做一輪
- 行銷文案寫「類 NotebookLM」

### 我們**做**（可宣稱差異）

- **Live Lecture Mode**：錄音中即時逐字稿 + 可插圖
- **Timeline Blocks**：`SpeechSegment` + `NoteBlock(insertAfterSegmentCount)`
- **Hidden OCR Context**：筆記只看圖，AI 用 `extractedText`（`buildAiContext()`）
- **Chapter Summary Page**：完整摘要 + 投影片說明（中間分頁，非挤在右側）
- **Course / Chapter**：學期課程管理
- **n8n Pipeline**：process-image、chat-with-chapter、generate-summary 等可替換節點

---

## 4. 功能清單

### A. 核心功能（Must — 畢業 demo 必須有）

| ID | 功能 | 獨創性說明 | 狀態 |
|----|------|------------|------|
| A1 | 即時中文語音逐字稿 | Web STT 分段、去重、自動重啟 | ✅ 已有 |
| A2 | 錄音中插入投影片 | 插入位置 = 當下已 commit 段數 | ✅ 已有 |
| A3 | 筆記本穿插圖片（縮圖、點擊放大） | OCR 描述不顯示在筆記 | ✅ 已有 |
| A4 | 多模態 AI 上下文 | `Chapter.buildAiContext()` | ✅ 已有 |
| A5 | 章節摘要頁 | 摘要 + 圖片與 OCR 說明 | ✅ 已有 |
| A6 | 課程 / 章節管理 | 學期結構 | ✅ 已有 |
| A7 | **AI 問答附出處** | 回答標示引用的段次 / 圖片名稱 | ⬜ 待做 |
| A8 | **章節匯出** | Markdown：逐字稿 + 圖片索引 + 摘要 | ✅ 已有 |
| A9 | **自動排版** | 標點、分段，寫回筆記並保留投影片錨點 | ✅ 已有 |

### B. 延伸功能（Should — 有時間再做）

| ID | 功能 | 獨創性說明 | 狀態 |
|----|------|------------|------|
| B1 | 課堂時間軸檢視 | 依時間/段序顯示語音 + 圖片 | ⬜ |
| B2 | 雲端同步章節 | Supabase Auth + Postgres + Storage | ✅ 已有 |
| B3 | 課堂摘要（一鍵） | 右側觸發 → 中間摘要頁 | ✅ 已有 |
| B4 | 依投影片提問（強化） | 問題含「第幾張圖」時優先 OCR | ⬜ |

### C. 明確不做（Won't — 留給 NotebookLM）

| 功能 | 原因 |
|------|------|
| 網路 Fast Research 搜尋來源 | 與 NotebookLM 高度雷同 |
| 心智圖 / 測驗 / 學習卡 / 簡報大綱（全做） | 功能拼盤，無法證明課堂場景 |
| 複製 NotebookLM 三欄 UI 文案與流程 | 口試風險 |

右側工作室 **只保留 2 項**：

1. **課堂摘要**（generate-summary）
2. **智慧問答**（chat-with-chapter，含出處）

其餘卡片隱藏或標「未來工作」。

---

## 5. 技術貢獻（寫程式時要「做得出來、說得清楚」）

1. **NoteBlock 時間軸模型**：語音段與多媒體錨點 `insertAfterSegmentCount`
2. **Web 語音服務**：Chrome STT 限制下的 commit / dedupe 策略
3. **buildAiContext**：逐字稿 + 隱藏 OCR 的統一上下文
4. **n8n 工作流**：可替換 Gemini、可觀測 Executions
5. **溯源問答**（待做）：結構化回應 `{ answer, sources[] }`

---

## 6. 開發優先順序（直接開工）

```
Phase 1 — 收斂 UI / 功能邊界
  [1] 工作室只留「課堂摘要」「智慧問答」
  [2] 移除 / 隱藏「轉換為來源」等 NotebookLM 式占位
  [3] 左側維持「課程管理」，不做網路來源搜尋

Phase 2 — 獨創性核心（口試 killer feature）
  [4] AI 問答附出處（App + n8n Respond JSON）
  [5] 章節匯出 Markdown

Phase 3 — 穩定與 demo
  [6] 錄音 + 插圖 + 問「第 N 張投影片」端到端
  [7] 429 配額 / 錯誤提示、n8n 重試（可選）
```

---

## 7. Demo 腳本（5 分鐘口試預演）

1. 開啟「作業系統 → 1-1」
2. 開始錄音，說 2～3 句話
3. 錄音中插入投影片截圖 → 顯示在該語音位置
4. 停止錄音 → 筆記本穿插顯示，無 OCR 文字
5. 問 AI：「Addition 那張投影片在講什麼？」→ **回答 + 出處**
6. 點「摘要」→ 完整摘要 + 圖片說明
7. 匯出章節 Markdown

---

## 9. n8n：`chat-with-chapter` Respond 設定（重要）

AI Agent 有 output 但 App 問答失敗，多半是 **Respond to Webhook** 設錯。

### 正確設定

| 欄位 | 值 |
|------|-----|
| Respond With | **JSON** |
| Response Body | 見下方（不要用 JSON.stringify） |

**Response Body 表達式：**

```javascript
={{ { "answer": $json.output, "sources": $json.sources ?? [] } }}
```

### 常見錯誤

```javascript
// ❌ Respond With = JSON 時不要 stringify，會報 Invalid JSON
={{ JSON.stringify({ answer: $json.output, sources: [] }) }}
```

### sources（可選）

```json
{ "type": "segment", "label": "第 3 段", "snippet": "…逐字稿摘錄…" }
{ "type": "image", "label": "Addition 投影片", "snippet": "…OCR 摘錄…" }
```

沒有 sources 時問答仍正常，只是不顯示出處 chips。

### 429 配額

Gemini 免費版約 20 次/分鐘。OCR + 排版 + 問答連續呼叫易 429，等 1–2 分鐘再試，或換付費 Key / 模型。


- ✅ **Intellect Archive — 智慧課堂筆記與多模態問答系統**
- ✅ **Live Lecture Multimodal Note System**
- ❌ NotebookLM 克隆 / 低配 NotebookLM / Open-NotebookLM 改版
