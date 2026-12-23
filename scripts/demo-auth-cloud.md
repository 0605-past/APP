# 口試 Demo：帳號隔離與雲端驗證

## 前置

1. 已依 [supabase/README.md](../supabase/README.md) 建專案並執行 `schema.sql`
2. Email Confirm 建議關閉（方便當場註冊）
3. `config/local.env` 填好 `SUPABASE_URL` / `SUPABASE_ANON_KEY`
4. 啟動 n8n（僅 AI）＋ App：`.\scripts\run-app.ps1`

## 腳本（約 5 分鐘）

### A. 帳號 A — 寫入雲端

1. 開啟 http://localhost:8080
2. **註冊** `demo-a@example.com` / 密碼 `demo1234`
3. 建立一門課「口試示範課」，新增章節並錄音幾句、插入一張投影片
4. 按雲端同步／離開編輯器，確認頂部顯示已同步
5. **重新整理**頁面 → 登入狀態與課程仍在（證明非僅記憶體）

### B. 另一瀏覽器／無痕 — 仍是 A

1. 無痕視窗開同一網址
2. 用帳號 A 登入 → 看到同一門課與筆記／圖（證明 **Supabase 雲端**，不是本機 port 快取）

### C. 帳號 B — 隔離

1. 登出（或另一無痕）
2. **註冊** `demo-b@example.com` / `demo1234`
3. 首頁應為空，**看不到** A 的「口試示範課」
4. （可選）在 B 建另一門課，確認 A 登入後也看不到 B 的課

### D. 說明重點（口試一句話）

> 登入用 Email／密碼；課程與章節在 Supabase PostgreSQL，投影片在 Storage，RLS 依 `auth.uid()` 隔離；n8n 只做 AI，不再當多人資料庫。
