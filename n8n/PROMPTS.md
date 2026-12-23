# Intellect Archive — AI 提示詞完整說明

> 與 Flutter App 對齊：`lib/utils/transcript_formatter.dart`、`lib/models/chapter.dart`（`buildAiContext()`）、`lib/models/chat_source.dart`  
> 實際程式碼在 `n8n/workflows/ia-*.json` 的 **Build Prompt** 節點。

---

## 共用：章節上下文格式

App 呼叫 AI 時會組出如下結構（`Chapter.buildAiContext()`）：

```
【課堂逐字稿】
（語音辨識文字，可能含錯字）

【投影片 / 白板 — Addition.png】
（OCR 描述——筆記本不顯示，供 AI 問答用）

【參考連結 — https://...】
（網頁摘要）

【文字筆記】
（學生手動輸入，若有）
```

**專題定位**：即時課堂多模態筆記，不是 NotebookLM 複製品。詳見 `docs/project-positioning.md`。

---

## 1. ai-fix（自動排版 / 知識精煉）

**Webhook**：`POST /webhook/ai-fix`  
**App 觸發**：
- 工作室「自動排版」→ 送 `autoFormatInstruction()` + 帶行號逐字稿
- 「知識精煉」→ 送使用者指令 + 完整 `buildAiContext()`

### System Prompt 要點

| 項目 | 說明 |
|------|------|
| 角色 | Intellect Archive 專業文稿編輯助手 |
| 語言 | 繁體中文；英文術語可保留並加括號 |
| 忠實度 | 不捏造、不摘要成過短大綱（除非指令要求） |
| 格式 | 禁止 Markdown；依語意分段；要點用 1. 2. 3. |
| 輸出 | 只出正文，不要行號 [n]、不要開場白 |
| 失敗 | `無法處理：（原因）` |

### User 訊息結構

```
【編輯指令】
（App 的 instruction，或預設排版指令）

【課程】作業系統（若有）

【章節內容】
（transcript / context）
```

### 與 App `autoFormatInstruction()` 對齊的 7 條要求

1. 修正語音辨識錯字、同音錯字、口語贅詞  
2. 專有名詞；英文寫在全形括號內，如：互斥（Mutual Exclusion）  
3. 正確中文標點  
4. 依語意分段；多要點用編號且每點單獨一段  
5. 禁止 Markdown  
6. 不新增原文沒有的內容  
7. 只輸出修正後全文  

**溫度**：0.25（較穩定，少改寫）

---

## 2. chat-with-chapter（智慧問答 + 出處）

**Webhook**：`POST /webhook/chat-with-chapter`  
**回傳格式**：`{ "answer": "...", "sources": [...] }`

### 雙模式（自動切換）

| 條件 | 模式 | 行為 |
|------|------|------|
| 尚無逐字稿／投影片／連結 | `general` 預習問答 | 可用課程學科知識回答，不附出處 |
| 已有章節筆記內容 | `chapter` 依筆記回答 | 優先引用【章節內容】，附 SOURCES_JSON 出處 |

App 送出的欄位：`has_chapter_content`、`answer_mode`（`general` | `chapter`）、`terminology`（課程術語表）

### general 模式 System Prompt 要點

- 學生可先問再錄音做筆記（鼓勵預習）
- 依課程名稱與術語表解釋，不捏造「老師說了…」
- `SOURCES_JSON:{"sources":[]}`

### chapter 模式 System Prompt 要點

| 項目 | 說明 |
|------|------|
| 角色 | 課堂助教，協助大學生複習 |
| 資料來源 | 只能用【章節內容】；不足則誠實說明 |
| 投影片 | 問題提到「第 N 張」「Addition」時優先查 OCR 區塊 |
| 衝突 | 逐字稿 vs 投影片以投影片文字為準 |
| 語言 | 繁體中文；術語可中英並列 |

### 出處標示（SOURCES_JSON）

回答正文後另起一行（**Format Response** 節點會解析並剝離）：

```
SOURCES_JSON:{"sources":[{"type":"segment","label":"第3段","snippet":"逐字原文摘錄","segment_id":"上下文中的真實段落ID"},{"type":"image","label":"第1張投影片","snippet":"逐字原文摘錄","block_id":"上下文中的真實區塊ID"}]}
```

| 欄位 | 說明 |
|------|------|
| `type` | `segment` \| `image` \| `link` |
| `label` | 人類可讀，如「第 2 段」「第 1 張投影片」 |
| `snippet` | 該來源中連續出現的逐字原文，不可改寫 |
| `segment_id` | 必須抄自本次上下文的 `[segment_id=...]` |
| `block_id` | 必須抄自本次上下文的 `block_id=...` |

App 端只有在來源 ID 與摘錄一致，或摘錄能在本次上下文唯一重定位時，才顯示可跳轉出處。索引或標籤本身不能當成已驗證來源。來源定位通過不代表回答內容已被引用支持。

**溫度**：0.35

---

## 3. generate-summary（課堂摘要）

**Webhook**：`POST /webhook/generate-summary`  
**觸發**：工作室「課堂摘要」→ 送完整 `buildAiContext()`

### 輸出結構（Markdown，顯示於中間摘要分頁）

```markdown
## 本堂重點
- 3～8 條核心概念

## 投影片與圖片說明
- **檔名**：一句話 + 關鍵詞

## 參考連結重點
（若無則省略）

## 複習建議
- 1～2 句課後建議
```

**原則**：不捏造、不長篇複述逐字稿、術語可加英文括號。

**溫度**：0.4

---

## 4. process-image（投影片 OCR / Vision）

**Webhook**：`POST /webhook/process-image`  
**模型**：`gemini-2.5-flash`（HTTP Vision，非 Agent）  
**用途**：產出 `extracted_text` 寫入 block，供 `buildAiContext()` 隱藏使用

### 分析順序

1. **類型**：投影片 / 白板 / 截圖 / 課本 / 其他  
2. **標題**：大字標題逐字轉錄  
3. **可見文字**：條列、公式、程式碼；看不清標〔模糊〕  
4. **圖表示意**：軸、箭頭、流程意義  
5. **本張重點**：2～4 句總結  
6. **關鍵詞**：3～8 個術語  

**溫度**：0.2（Vision `generationConfig`）

---

## 5. process-link（參考連結摘要）

**Webhook**：`POST /webhook/process-link`  
**模型**：`gemini-2.5-flash`  
**流程**：Fetch 網頁 → 剝 HTML → 前 12000 字送 AI

### 輸出結構

1. **來源性質**：官方文件 / 教學 / 論文 / 新聞 / 其他  
2. **主題一句話**  
3. **重點條列**：3～8 點  
4. **關鍵詞**：3～6 個  
5. **注意**：登入頁、錯誤頁需說明  

**溫度**：0.25

---

## 匯入與啟用

1. 在 n8n 匯入 `n8n/workflows/` 下 7 個 JSON（或執行 `scripts/import-n8n-workflows.ps1`）  
2. 每個 AI 工作流的 Gemini 節點選你的憑證（名稱可能是 `Google Gemini(PaLM) Api account`）  
3. **全部設為 Active**  
4. `process-image` 需 `GEMINI_API_KEY` 環境變數（`Start n8n.bat` 會從 `config/local.env` 讀取）

## 測試

```powershell
# 讀章節（不需 AI）
curl "http://localhost:5678/webhook/get-chapter-content?id=test"

# 問答（需 Active + Gemini）
curl -X POST http://localhost:5678/webhook/chat-with-chapter `
  -H "Content-Type: application/json" `
  -d '{"user_question":"這堂課在講什麼？","context":"【課堂逐字稿】\n測試內容","course_name":"測試課"}'
```

## 配額提醒

Gemini 免費版約 20 次/分鐘。連續 OCR + 排版 + 問答易 429，請間隔 1～2 分鐘或換付費 Key。
