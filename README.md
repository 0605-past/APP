# intellect_archive_app

**版本：v_3**

**Intellect Archive — 智慧課堂筆記與多模態問答系統**

面向修課情境的即時語音筆記 + 投影片時間軸 + 可溯源 AI 問答。  
前端 Flutter，後端 n8n + Gemini + Google Sheets。

## 重灌後快速還原

```powershell
cd C:\intellect_archive_app
.\scripts\setup-windows.ps1
```

### 每日開發（你原本的方式）

1. 雙擊桌面 **「Start n8n.bat」**（或 `scripts\Start n8n.bat`）
2. 等幾秒，瀏覽器會自動開 http://localhost:5678
3. VS Code 選 **Intellect Archive (Chrome · 僅 App)** → 按 **F5**

> 第一次執行會透過 `npx` 下載 n8n，可能需 1～2 分鐘。

### 每日開發（VS Code 一鍵）

1. 用 VS Code 開啟資料夾 `C:\intellect_archive_app`
2. 安裝擴充：**Dart**、**Flutter**（開啟時會提示）
3. 左側 **Run and Debug**（`Ctrl+Shift+D`）選擇：
   - **Intellect Archive (Chrome · 本機 n8n)** — 自動啟動 n8n + App
   - **Intellect Archive (Chrome · 僅 App)** — n8n 已在跑時用這個
   - **Intellect Archive (Chrome · n8n Cloud)** — 改 `launch.json` 裡的 Cloud URL
4. 按 **F5** 開始偵錯

> Flutter SDK 路徑已設在 `.vscode/settings.json` → `C:\src\flutter`

### 每日開發（PowerShell）

```powershell
# 終端 1：n8n 後端
.\scripts\start-n8n.ps1

# 終端 2：Flutter App（Chrome）
.\scripts\run-app.ps1
```

### n8n Cloud

若使用 n8n Cloud 帳號，見 [n8n/README.md](n8n/README.md) 匯入工作流後：

```powershell
flutter run -d chrome --dart-define=API_BASE_URL=https://你的實例.app.n8n.cloud
```

## 專案結構

```
lib/
├── models/       # Chapter, NoteBlock, SpeechSegment...
├── services/     # ApiService, CourseStore...
├── viewmodels/   # EditorViewModel
├── screens/      # HomePage, EditorScreen...
└── widgets/      # 筆記本、工作室 UI

n8n/workflows/    # 可匯入的 7 個工作流 JSON
docs/             # 專題定位與功能邊界
```

## 需求

| 工具 | 用途 |
|------|------|
| Flutter 3.x | 前端（腳本會裝到 `C:\src\flutter`） |
| Node.js | 本機 n8n |
| n8n 帳號 | Cloud 或本機 |
| Gemini API Key | AI 節點 |
| Google Sheets | 章節雲端同步（選用） |

## 文件

- [專題定位](docs/project-positioning.md)
- [n8n 還原](n8n/README.md)
- [重構報告](REFACTORING_REPORT.md)

## 授權

私人專題專案。
