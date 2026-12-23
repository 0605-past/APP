# n8n 後端還原指南（僅 AI）

Intellect Archive App 透過 n8n Webhook 連接 **Gemini AI**。  
**帳戶、課程、章節、圖片已改走 Supabase**，請勿再把 n8n Static Data / `app-data-store` 當雲端真相。

## 方式 A：n8n Cloud

1. 登入 [n8n Cloud](https://app.n8n.cloud/)
2. **Import from File**，匯入下方 **AI 工作流**（不必匯入 `ia-app-data-store.json`）
3. **Credentials** 新增 **Google Gemini(PaLM) API**
4. 各工作流選好 Gemini 憑證後 **Active**
5. 啟動 App 時帶入 n8n URL **與** Supabase define（見根目錄 README）

## 方式 B：本機 n8n（localhost:5678）

```powershell
cd C:\intellect_archive_app
.\scripts\start-n8n.ps1
```

瀏覽器開 http://localhost:5678 ，匯入 AI 工作流並 Active。

Webhook 的 Allowed Origins 應為 `http://127.0.0.1:8080,http://localhost:8080`。`scripts/start-n8n.ps1` 仍會設定 `N8N_CORS_ORIGIN`，但 n8n 2.39.6 的 Webhook CORS 以節點 `allowedOrigins` 為準。

## 工作流清單（v_4）

| 檔案 | Webhook | 用途 | 狀態 |
|------|---------|------|------|
| ia-ai-fix.json | POST `/webhook/ai-fix` | 自動排版 / 知識精煉 | ✅ 使用中 |
| ia-chat-with-chapter.json | POST `/webhook/chat-with-chapter` | 智慧問答 | ✅ 使用中 |
| ia-generate-summary.json | POST `/webhook/generate-summary` | 課堂摘要 | ✅ 使用中 |
| ia-process-image.json | POST `/webhook/process-image` | 投影片 OCR | ✅ 使用中 |
| ia-process-link.json | POST `/webhook/process-link` | 網址摘要 | ✅ 使用中 |
| ia-review-quiz.json | POST `/webhook/review-quiz` | 複習測驗 | ✅ 使用中 |
| ia-suggest-terms.json | POST `/webhook/suggest-terms` | 課程術語建議 | ✅ 使用中 |
| ia-app-data-store.json | get/save courses & chapter | 舊版 Static Data | ❌ **已退役** |

> 若工作流列表裡還有 `IA - app-data-store`，請 **Deactivate**，避免與舊 Demo 混淆。

## 驗證 AI

```powershell
# 應能連到 webhook（回錯誤 JSON 也表示路徑存在）
curl -X POST http://localhost:5678/webhook/ai-fix -H "Content-Type: application/json" -d "{}"
```

課程／章節請在 App 登入後於 Supabase 驗證，見 `scripts/demo-auth-cloud.md`。

## 常見問題

- **429 配額**：Gemini 免費版約 20 次/分鐘，等 1–2 分鐘再試
- **問答空白**：到 n8n → Executions 看錯誤；確認 Respond 節點用 JSON
- **手機連不上**：確認同一 Wi‑Fi，`api_service.dart` 中 `_mobileDevHost` 為電腦區網 IP
