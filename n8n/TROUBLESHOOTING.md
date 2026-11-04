# n8n 常見錯誤排解

## v_4：不要再 Active app-data-store

App 已改用 Supabase 存課程／章節。請在 n8n **關閉** `IA - app-data-store` 以及任何  
`save-chapter-content` / `get-chapter-content` / `save-courses` / `get-courses` 工作流。  
雲端驗證改看 `scripts/demo-auth-cloud.md`。

---

## 409 There is a conflict with one of the webhooks

**原因：** 同一個 webhook 路徑被 **兩條工作流** 同時註冊。  
若仍看到章節儲存相關 409：把所有舊版 save/get-chapter／app-data-store **全部 Deactivate** 即可（App 不再依賴它們）。

---

## 404 Could not find workflow

**常見原因：**

1. 工作流尚未匯入，或匯入後未 **Active**
2. 剛刪除衝突工作流，n8n 尚未重啟
3. 用 `import-n8n-workflows.ps1` 匯入時 n8n 正在跑（建議先關 n8n 再匯入，或只用網頁 Import）

### 修復步驟

1. 關閉 n8n
2. 執行：

```powershell
cd C:\intellect_archive_app\scripts
.\import-n8n-workflows.ps1
```

3. 啟動 n8n：`.\scripts\start-n8n.ps1`
4. 在網頁把 7 條 **IA -** 工作流全部 **Active**

---

## v_3 應 Active 的 7 條工作流

1. IA - app-data-store（章節 + 課程目錄）
2. IA - ai-fix
3. IA - chat-with-chapter
4. IA - generate-summary
5. IA - process-image
6. IA - process-link
7. IA - review-quiz

**不要** 再 Active 舊的 save-chapter-content / get-chapter-content。

---

## (node) DeprecationWarning util._extend

來自 Node.js / n8n 內部，**可忽略**，不影響功能。

---

## 503 Gemini Service Unavailable

模型暫時過載，等 1–2 分鐘再試，或在 Gemini 節點改 `models/gemini-2.0-flash`。
