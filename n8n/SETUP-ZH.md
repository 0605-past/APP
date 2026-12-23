# n8n 工作流設定教學（對照 App 程式碼）

**v_4：** 課程／章節雲端改走 **Supabase**。n8n 只保留下方 AI Webhook。
請 **Deactivate** `IA - app-data-store`（見 `workflows/RETIRED-app-data-store.md`）。

| 工作流檔案 | 方法 | 路徑 | App 用途 |
|-----------|------|------|----------|
| ia-ai-format.json | POST | `/webhook/ai-format` | 自動排版 / 知識精煉 |
| ia-chat-with-chapter.json | POST | `/webhook/chat-with-chapter` | 智慧問答 |
| ia-generate-summary.json | POST | `/webhook/generate-summary` | 課堂摘要 |
| ia-process-image.json | POST | `/webhook/process-image` | 投影片 OCR |
| ia-process-link.json | POST | `/webhook/process-link` | 網址摘要 |
| ia-review-quiz.json | POST | `/webhook/review-quiz` | 複習測驗 |

---

## 第一步：設定 Gemini API Key

1. 到 https://aistudio.google.com/apikey 申請 Key
2. 複製 `config/local.env.example` → `config/local.env`
3. 填入：
   ```
   GEMINI_API_KEY=你的key
   ```
4. **關掉** n8n 黑色視窗，再重新雙擊 `Start n8n.bat`

---

## 第二步：匯入工作流（不要用空白 Webhook 手動建）

你畫面裡那個空的 Webhook 工作流可以刪掉。

### 方法 A：n8n 網頁匯入（推薦）

1. 開 http://localhost:5678
2. 左側 **Overview** 或工作流列表
3. 右上角 **⋯** → **Import from File**
4. 到 `C:\intellect_archive_app\n8n\workflows\`
5. **一次選一個** 匯入 v_3 的 7 個 JSON（見下方清單；**不要**匯入舊的 save/get-chapter 兩個檔）
6. 每個工作流打開後，右上角 **Inactive → Active**（變綠色）

### 方法 B：PowerShell 匯入

```powershell
cd C:\intellect_archive_app\scripts
.\import-n8n-workflows.ps1
```

再到網頁把 7 個工作流全部 Active。

---

## 第三步：驗證 Webhook 有註冊

瀏覽器開（應回 JSON，404 也算成功）：

```
http://localhost:5678/webhook/get-chapter-content?id=test
```

若顯示 **404 / not found** → 工作流正常（新章節本來就沒資料）  
若顯示 **Cannot GET** 或連不上 → 工作流沒 Active

---

## 第四步：跑 App

```powershell
C:\src\flutter\bin\flutter.bat run -d chrome --web-port=8080 --dart-define=API_BASE_URL=http://localhost:5678
```

> 請固定 `--web-port=8080`。若每次 port 不同（如 `60533`），筆記本機快取會讀不到。

`Failed to fetch` 若還出現：
1. 確認 n8n 黑色視窗還在跑
2. 確認 7 個工作流都是 **Active**
3. 關掉 App 重跑（CORS 在重啟 n8n 後才生效）

---

## 章節資料存在哪？

課程／章節持久化已改 **Supabase**（見專案根目錄 `supabase/`）。n8n Static Data 不再作為多人雲端。

---

## 各工作流 Request / Response 格式

### GET get-chapter-content
- Query: `?id=章節ID`
- 200: `{ chapter_id, course_name, segments[], blocks[], last_updated }`
- 404: 新章節（App 會當空白筆記）

### POST save-chapter-content
```json
{
  "chapter_id": "...",
  "course_name": "...",
  "segments": [...],
  "blocks": [...],
  "last_updated": "2026-06-25T..."
}
```

### POST ai-fix
```json
{ "instruction": "...", "transcript": "..." }
```
回傳: `{ "fixed_transcript": "..." }`

### POST chat-with-chapter
```json
{
  "chapter_id": "...",
  "user_question": "...",
  "context": "【課堂逐字稿】...",
  "course_name": "...",
  "include_sources": true
}
```
回傳: `{ "answer": "...", "sources": [] }`

### POST generate-summary
```json
{ "chapter_id": "...", "context": "...", "tool": "summary" }
```
回傳: `{ "output": "..." }`

### POST process-image
```json
{
  "chapter_id": "...",
  "block_id": "...",
  "image_base64": "...",
  "name": "投影片.png",
  "course_name": "..."
}
```
回傳: `{ "extracted_text": "..." }`

### POST process-link
```json
{ "chapter_id": "...", "block_id": "...", "url": "https://...", "course_name": "..." }
```
回傳: `{ "extracted_text": "..." }`
