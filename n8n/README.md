# n8n 後端還原指南

Intellect Archive App 透過 n8n Webhook 連接 **Gemini AI** 與 **Google Sheets**。

## 方式 A：n8n Cloud（你有帳號時推薦）

1. 登入 [n8n Cloud](https://app.n8n.cloud/)
2. 右上角 **⋯ → Import from File**，依序匯入 `workflows/` 內全部 7 個 JSON
3. **Credentials** 新增：
   - **Google Gemini(PaLM) API** → 填入 [Google AI Studio](https://aistudio.google.com/apikey) 的 API Key
   - **Google Sheets OAuth2** → 連結你的 Google 帳號
4. 每個工作流中：
   - 點開 **Gemini** 節點 → 選擇 Gemini 憑證
   - 點開 **Google Sheets** 節點 → 選擇 Sheets 憑證，並把 `REPLACE_WITH_SPREADSHEET_ID` 改成你的試算表 ID
5. 每個工作流右上角 **Active** 開啟
6. 複製任一 Webhook 節點的 **Production URL** 前綴（例如 `https://xxx.app.n8n.cloud`）
7. 啟動 App 時帶入：

```powershell
flutter run -d chrome --dart-define=API_BASE_URL=https://你的實例.app.n8n.cloud
```

## 方式 B：本機 n8n（localhost:5678）

### 選項 B1：npx（需 Node.js）

```powershell
cd C:\intellect_archive_app
.\scripts\start-n8n.ps1
```

瀏覽器開 http://localhost:5678 ，完成初次設定後匯入工作流（同上）。

### 選項 B2：Docker

```powershell
cd C:\intellect_archive_app\n8n
docker compose up -d
```

## Google Sheets 試算表設定

1. 建立新試算表，第一個工作表重新命名為 **`chapters`**
2. 第一列標題（可匯入 `google-sheets-template.csv`）：

| chapter_id | course_name | segments_json | blocks_json | last_updated |
|------------|-------------|---------------|-------------|--------------|

3. 試算表 ID = 網址 `https://docs.google.com/spreadsheets/d/` **這段** `/edit`

## 工作流清單

| 檔案 | Webhook | 用途 |
|------|---------|------|
| ia-get-chapter-content.json | GET `/webhook/get-chapter-content?id=` | 讀取章節 |
| ia-save-chapter-content.json | POST `/webhook/save-chapter-content` | 儲存章節 |
| ia-ai-fix.json | POST `/webhook/ai-fix` | 自動排版 / 知識精煉 |
| ia-chat-with-chapter.json | POST `/webhook/chat-with-chapter` | 智慧問答 |
| ia-generate-summary.json | POST `/webhook/generate-summary` | 課堂摘要 |
| ia-process-image.json | POST `/webhook/process-image` | 投影片 OCR |
| ia-process-link.json | POST `/webhook/process-link` | 網址摘要 |

## 驗證

n8n 啟動且工作流 Active 後：

```powershell
curl http://localhost:5678/webhook/get-chapter-content?id=demo
```

回 404 或 JSON 皆表示 webhook 已註冊。

## 常見問題

- **429 配額**：Gemini 免費版約 20 次/分鐘，等 1–2 分鐘再試
- **問答空白**：到 n8n → Executions 看錯誤；確認 Respond 節點用 JSON 而非 stringify
- **手機連不上**：確認手機與電腦同一 Wi‑Fi，`api_service.dart` 中 `_mobileDevHost` 為電腦區網 IP（目前 `192.168.40.12`）
