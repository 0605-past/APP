# intellect_archive_app

**版本：v_4（帳號登入 + Supabase 雲端）**

**Intellect Archive — 智慧課堂筆記與多模態問答系統**

面向修課情境的即時語音筆記 + 投影片時間軸 + 可溯源 AI 問答。  
前端 Flutter；**帳戶／課程／章節／圖檔 → Supabase**；**AI → n8n + Gemini**。

## 重灌後快速還原

```powershell
cd C:\intellect_archive_app
.\scripts\setup-windows.ps1
```

### 雲端與登入（必要）

1. 依 [supabase/README.md](supabase/README.md) 建立專案、執行 `schema.sql`
2. 複製 `config/local.env.example` → `config/local.env`，填入：
   - `SUPABASE_URL`
   - `SUPABASE_ANON_KEY`
   - `N8N_BASE_URL`（本機預設 `http://localhost:5678`）
3. 口試隔離驗證見 [scripts/demo-auth-cloud.md](scripts/demo-auth-cloud.md)

### 每日開發（你原本的方式）

1. 雙擊桌面 **「Start n8n.bat」**（或 `scripts\Start n8n.bat`）
2. 等幾秒，瀏覽器會自動開 http://localhost:5678
3. VS Code 選 **Intellect Archive (Chrome · 僅 App)** → 把 `launch.json` 裡的 Supabase define 改成你的值 → 按 **F5**

> 第一次執行會透過 `npx` 下載 n8n，可能需 1～2 分鐘。

### 每日開發（PowerShell）

```powershell
# 終端 1：n8n 後端（僅 AI）
.\scripts\start-n8n.ps1

# 終端 2：Flutter App（Chrome，會讀 config/local.env）
.\scripts\run-app.ps1
```

### n8n Cloud

若使用 n8n Cloud 帳號，見 [n8n/README.md](n8n/README.md) 匯入 **AI 工作流**後：

```powershell
flutter run -d chrome --web-port=8080 `
  --dart-define=API_BASE_URL=https://你的實例.app.n8n.cloud `
  --dart-define=SUPABASE_URL=https://xxxx.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=你的anon金鑰
```

## 架構摘要

| 層 | 職責 |
|----|------|
| Flutter | 登入、課中筆記 UI、本機快取 |
| Supabase Auth | Email／密碼 |
| Supabase Postgres | 課程目錄、章節內容（RLS：`user_id`） |
| Supabase Storage | 投影片（`chapter-images`） |
| n8n + Gemini | AI 排版、問答、摘要、OCR、測驗 |

> 已不再使用 n8n Static Data / `app-data-store` 當多人雲端真相。

## 專案結構

```
lib/
├── models/
├── services/     # AuthService, CloudDataService, ApiService(AI), CourseStore...
├── screens/      # AuthGate, LoginPage, HomePage, EditorScreen...
└── widgets/

supabase/         # schema.sql + 設定說明
n8n/workflows/    # AI 工作流（勿再依賴 app-data-store）
docs/
scripts/demo-auth-cloud.md
```

## 需求

| 工具 | 用途 |
|------|------|
| Flutter 3.x | 前端 |
| Node.js | 本機 n8n |
| Supabase 專案 | Auth + DB + Storage |
| Gemini API Key | n8n AI 節點 |

## 文件

- [Supabase 設定](supabase/README.md)
- [雙帳號 Demo](scripts/demo-auth-cloud.md)
- [專題定位](docs/project-positioning.md)
- [n8n 還原](n8n/README.md)

## 授權

私人專題專案。
