# n8n 第二階段部署準備（尚未執行）

- 準備時間：2026-12-23 19:04（Asia/Taipei）
- 狀態：**尚未部署**。等待確認後才改實際工作流。
- 備份位置：`C:\intellect_archive_backup_20261223_20261223-185414\n8n-live\`
- 本檔不記錄任何 API Key、Token 或其他憑證。

## 預計變更

| 工作流 | 目前線上（2026-12-23 查核） | 儲存庫準備值 | 差異 |
|---|---|---|---|
| IA - chat-with-chapter `7ZOHmAEMhcwuYEl5` | `models/gemini-2.5-flash-lite`；提示詞要求 segment_index | `models/gemini-2.5-flash`；提示詞改要求真實 segment_id / block_id 與逐字摘錄 | 模型與 Build Prompt |
| IA - ai-fix `1xTN9O8jfvEBctG4` | 節點未寫 modelName，該版預設 Flash | 匯出檔已寫 `models/gemini-2.5-flash` | 把模型寫死，避免預設漂移 |
| IA - generate-summary `1EbUNKSbSCeXIoFt` | 同上 | 同上 | 同上 |
| IA - review-quiz `6F34IVcnOPRgGaSi` | 同上 | 同上 | 同上 |
| IA - process-image `4KLBTNh6kWmiW53X` | HTTP `gemini-2.5-flash` | 維持 Flash | 無模型變更 |
| IA - process-link `TwjRx8B0xQrmvkH3` | `models/gemini-2.5-flash` | 維持 Flash | 無模型變更 |
| IA - suggest-terms `IaSuggestTerms0001` | `models/gemini-2.5-flash` | 維持 Flash | 無模型變更 |

停用中的舊工作流維持停用：`IA - app-data-store`、`IA - get-chapter-content`、`IA - save-chapter-content`。

## 部署步驟（確認後才做）

1. 再匯出一次目前線上七條工作流，覆蓋前先另存時間戳備份。
2. 只更新上表需要改的節點，不改憑證內容。
3. 啟用狀態維持原樣。
4. 用 API 讀回 `modelName` 與 Build Prompt，確認沒有 Flash-Lite。
5. 若失敗，用備份 JSON 重新匯入對應工作流。

## 回復方式

1. 從 `C:\intellect_archive_backup_20261223_20261223-185414\n8n-live\` 取回部署前匯出檔。
2. 以 n8n API 重新匯入該工作流。
3. 再讀回模型名稱，確認已回到部署前狀態。

## 付費測試

部署後若要抽樣真實問答，會先列出預計呼叫次數，等你確認後才呼叫 Gemini。
