# Supabase 設定（帳號＋雲端）

## 1. 建立專案

1. 到 https://supabase.com 註冊並建立專案  
2. **Project Settings → API** 複製：
   - Project URL → `SUPABASE_URL`
   - `anon` `public` key → `SUPABASE_ANON_KEY`

## 2. 執行資料庫／Storage 結構

1. 開啟 **SQL Editor**  
2. 貼上並執行 [`schema.sql`](schema.sql)  
3. 確認 Tables：`profiles`、`courses`、`chapter_contents`  
4. 確認 Storage bucket：`chapter-images`（private）

## 3. Auth 設定（口試務必關驗證信）

1. **Authentication → Sign In / Providers**  
2. 找到 **Confirm email** / **User Signups** → **關掉**並 Save  

> 免費內建 SMTP **只會寄信給專案組織成員的 Email**，且每小時約 2 封。  
> 第二個測試帳號（非成員信箱）通常**收不到驗證碼**，不是 App 壞掉。  
> 口試請關 Confirm email，註冊後直接登入。

## 4. 跑 App

```powershell
flutter run -d chrome --web-port=8080 `
  --dart-define=API_BASE_URL=http://localhost:5678 `
  --dart-define=SUPABASE_URL=https://xxxx.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=你的anon金鑰
```

或編輯 `.vscode/launch.json`／`scripts/run-app.ps1` 填入上述 define。

也可複製 `config/local.env.example` 的 Supabase 欄位到 `config/local.env`（僅作備忘；Flutter 仍靠 `--dart-define`）。

## 5. 驗收

1. 註冊帳號 A → 建課、錄音、插圖 → 重新整理仍在  
2. 登出 → 註冊／登入帳號 B → **看不到** A 的課程  
3. 無痕視窗用帳號 A 登入 → 資料仍在（證明雲端而非本機 port 快取）
