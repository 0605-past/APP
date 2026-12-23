# n8n 第二階段部署紀錄

- 準備時間：2026-12-23 19:04（Asia/Taipei）
- 部署時間：2026-12-23 19:08（Asia/Taipei）
- 狀態：**已部署並讀回確認**
- 部署前備份：`C:\intellect_archive_backup_20261223_n8n-predeploy-20261223-190740\`
- 更早的查核備份仍保留：`C:\intellect_archive_backup_20261223_20261223-185414\n8n-live\`
- 本檔不記錄任何 API Key、Token 或其他憑證。

## 實際變更

| 工作流 | 部署前 | 部署後 | 這次是否改線上 |
|---|---|---|---|
| IA - chat-with-chapter `7ZOHmAEMhcwuYEl5` | `models/gemini-2.5-flash-lite`；提示詞要求 `segment_index` | `models/gemini-2.5-flash`；提示詞改要求真實 `segment_id` / `block_id` 與逐字摘錄 | 是 |
| IA - ai-fix `1xTN9O8jfvEBctG4` | 節點未寫 `modelName` | 寫死 `models/gemini-2.5-flash` | 是 |
| IA - generate-summary `1EbUNKSbSCeXIoFt` | 節點未寫 `modelName` | 寫死 `models/gemini-2.5-flash` | 是 |
| IA - review-quiz `6F34IVcnOPRgGaSi` | 節點未寫 `modelName` | 寫死 `models/gemini-2.5-flash` | 是 |
| IA - process-image `4KLBTNh6kWmiW53X` | HTTP `gemini-2.5-flash` | 維持 Flash | 否，只核對 |
| IA - process-link `TwjRx8B0xQrmvkH3` | `models/gemini-2.5-flash` | 維持 Flash | 否，只核對 |
| IA - suggest-terms `IaSuggestTerms0001` | `models/gemini-2.5-flash` | 維持 Flash | 否，只核對 |

停用中的舊工作流維持停用：`IA - app-data-store`、`IA - get-chapter-content`、`IA - save-chapter-content`。

部署方式：讀取線上工作流，只改需要改的節點，保留原憑證與啟用狀態。沒有整份覆蓋匯入。

## 讀回結果

2026-12-23 19:08 之後再次用 API 讀回：

- 七條啟用中的 IA 工作流都沒有 `gemini-2.5-flash-lite`
- chat 提示詞含 `segment_id`，不含 `segment_index`
- 七條工作流都維持啟用

## 回復方式

1. 從 `C:\intellect_archive_backup_20261223_n8n-predeploy-20261223-190740\n8n-live-rollback\` 取回部署前工作流。
2. 以 n8n API 把對應工作流寫回。
3. 再讀回模型名稱與 chat 提示詞，確認已回到部署前狀態。

公開備份 JSON 已遮罩憑證欄位。回復用檔在同一備份目錄的 `n8n-live-rollback\`。

## 付費測試

部署後已執行 12 次 webhook 呼叫，結果見 `docs/n8n-phase2-live-gemini-20261223.md`。
