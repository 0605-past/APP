# 第四階段：錨點、事件、MIME、匯入清單與錄音暫存

- 測試時間：2026-12-23 19:30 前後（Asia/Taipei）
- `flutter test`：110 項通過
- 本檔不記錄密碼、API Key、Token 或其他憑證
- 研究用 WAV 沒有刪除，也沒有搬動 `C:\intellect_data`
- 線上 n8n 這次沒有重新部署。`ia-process-image.json` 已改原始檔，要等授權後才匯入
- Webhook 共享密鑰這次沒有加。前端沒有放入 n8n 管理金鑰
- 論文與 PPT 沒有改

## 錨點

定位順序：

1. `[[IMG_n]]` 標記完整且順序正確，且前後文沒有明顯對調
2. 標記缺失或對調時，用錨點前後原文的唯一片段重定位
3. 仍找不到時，才用字元比例備援

同一錨點的多張圖共用一個標記，重映射後仍停在同一位置。

舊的 6.7 比例數字不能當成這次結果。模型標記保留率沒有呼叫 Gemini，所以沒有新統計。

## 事件關閉紀錄

刪段後的事件鍵改存 `closed_events_v1_$userId`，重新載入章節後仍有效。登出只清目前帳號。

41 筆決策測試這次有重跑並通過。這是單元測試，不是正式課堂錄音實驗。

## MIME

Flutter 依檔頭傳送 `mime_type`。工作流原始檔改為優先使用該欄位，否則再看檔頭。線上 process-image 仍是舊的 `image/jpeg`，直到重新部署。

## 匯入腳本與 README

匯入清單改為七條現行 AI 工作流，並加入 `suggest-terms`。不再匯入已退役的 `app-data-store`。README 的排版路徑改為 `/webhook/ai-fix`。

## CORS

`scripts/start-n8n.ps1` 的 `N8N_CORS_ORIGIN` 改為 `http://127.0.0.1:8080,http://localhost:8080`。目前正在跑的 n8n 要重啟後才會套用。

## WAV

新的課堂暫存改寫到系統暫存目錄下的帳號資料夾。登出只清該帳號暫存。`C:\intellect_data` 的研究檔不刪。目前正在跑的聲紋伺服器要重啟後才會改路徑。
