## Flutter Editor Screen 解耦重構報告

### 📊 重構概覽
這份報告記錄了對 `editor_screen.dart` 的全面解耦重構，遵循 **MVVM 架構** 和 **單一職責原則**。

### 🎯 解決的 4 個核心痛點

#### 1. ✅ 網路請求與 API 連線的耦合
**之前的問題：**
- 硬編碼 URL `http://localhost:5678` 重複 5 次
- UI 程式碼充滿 `http.post()`、`http.get()` 呼叫
- 無法輕易切換環境（開發/測試/正式）

**解決方案：**
- 建立 **`ApiService`** 層集中管理所有 API 呼叫
- 所有 endpoint 定義在一個地方，便於維護
- UI 只需呼叫 `apiService.saveChapterContent()` 等高級方法

**受益：** 
- 部署到不同環境時，只需修改 `ApiService` 中的一個常數
- 易於單元測試（模擬 API Service）

---

#### 2. ✅ 原始資料結構的耦合（Type Safety）
**之前的問題：**
- 使用 `List<Map<String, dynamic>>` 存儲語音片段
- 字串 Key 容易打錯：`segment["content"]` vs `segment["contents"`
- 編譯器無法捕捉拼寫錯誤

**解決方案：**
- 建立強型態 Model 類別：
  - **`SpeechSegment`** - 語音片段
  - **`ChatMessage`** - 聊天訊息
  - **`Chapter`** - 課堂章節
- 提供 JSON 序列化/反序列化方法

**受益：**
- IDE 自動補完：`segment.content` 有完整的提示
- 編譯時檢查型態安全性
- 後端改欄位名稱時，編譯器會報錯提醒

---

#### 3. ✅ 業務邏輯與狀態控管的耦合
**之前的問題：**
- 資料轉換邏輯混雜在 UI 中（`fixedText.split('\n')` 等）
- 狀態轉換邏輯寫在 setState 回調中
- 無法重複利用業務邏輯

**解決方案：**
- 建立 **`EditorViewModel`** (extends `ChangeNotifier`)
  - 集中管理所有業務邏輯
  - 提供 `loadChapter()`、`applyAiCorrection()`、`askQuestion()` 等方法
  - 內部狀態自動通知 UI 更新

**受益：**
- UI 只負責渲染，ViewModel 負責業務邏輯
- 業務邏輯可被其他 UI（如測試代碼）重複使用
- 易於測試業務邏輯（無需 Widget 測試框架）

---

#### 4. ✅ 介面元件的耦合（Massive View Methods）
**之前的問題：**
- 私有方法 `_buildRefinementZone()`、`_buildChatBubble()` 等無法重複利用
- 單個檔案超過 600 行，難以維護
- 修改一個小 UI 會影響整個文件的編譯效能

**解決方案：**
- 提取獨立的 Widget 元件：
  - **`ChatBubble`** - 聊天氣泡（可重複使用）
  - **`NotebookLine`** - 筆記本行（可重複使用）
  - **`RefinementZone`** - 精煉區域（完整組件）
  - **`TranscriptZone`** - 文稿區域（完整組件）
  - **`RecordingHeader`** - 錄音頭部（完整組件）

**受益：**
- `ChatBubble` 可用於其他頁面的對話界面
- `NotebookLine` 可用於其他筆記或編輯頁面
- 各元件獨立測試和維護
- 主 Screen 檔案大幅縮小

---

### 📁 新建檔案結構

```
lib/
├── models/
│   ├── chat_message.dart       # 聊天訊息 Model
│   ├── chapter.dart            # 課堂章節 Model
│   └── speech_segment.dart     # 語音片段 Model
├── services/
│   ├── api_service.dart        # API 統一管理
│   └── speech_recording_service.dart  # (已存在)
├── viewmodels/
│   └── editor_viewmodel.dart   # 編輯器 ViewModel
├── widgets/
│   ├── chat_bubble.dart        # 聊天氣泡
│   ├── notebook_line.dart      # 筆記本行
│   ├── recording_header.dart   # 錄音頭部
│   ├── refinement_zone.dart    # 精煉區域
│   └── transcript_zone.dart    # 文稿區域
└── screens/
    └── editor_screen.dart      # 重構後的主屏幕
```

---

### 🔄 數據流示意圖

```
┌─────────────────────────────────────────────────────────┐
│           editor_screen.dart (UI Layer)                 │
│  ─ RecordingHeader                                      │
│  ─ RefinementZone (contains ChatBubble)                 │
│  ─ TranscriptZone (contains NotebookLine)               │
└────────────┬────────────────────────────────────────────┘
             │ 監聽並通知 UI
             ▼
┌─────────────────────────────────────────────────────────┐
│     EditorViewModel (Business Logic Layer)              │
│  ─ loadChapter()                                        │
│  ─ addSpeechSegment()                                   │
│  ─ applyAiCorrection()                                  │
│  ─ askQuestion()                                        │
│  ─ saveChapter()                                        │
└────────────┬────────────────────────────────────────────┘
             │ 呼叫
             ▼
┌─────────────────────────────────────────────────────────┐
│  ApiService (Network & Data Layer)                      │
│  ─ getChapterContent()                                  │
│  ─ saveChapterContent()                                 │
│  ─ applyAiCorrection()                                  │
│  ─ askChapterQuestion()                                 │
│  ─ processVectorEmbedding()                             │
└────────────┬────────────────────────────────────────────┘
             │ HTTP 請求
             ▼
         Backend API
       (n8n Webhooks)
```

---

### ✨ 重構後的優勢

| 方面 | 之前 | 之後 |
|------|------|------|
| **檔案數量** | 1 個臃腫檔案 | 多個小檔案（單一職責） |
| **API URL 管理** | 硬編碼在 5 個地方 | 集中在 `ApiService` |
| **型態安全** | `segment["content"]` (易錯) | `segment.content` (IDE 提示) |
| **業務邏輯重複利用** | 無法重複使用 | ViewModel 可被測試或其他 UI 使用 |
| **UI 元件重複利用** | 私有方法無法外用 | 獨立 Widget 可在其他頁面使用 |
| **編譯/維護效能** | 修改小功能影響整個檔案 | 修改單一 Widget 只影響該檔案 |
| **單元測試** | 困難（需要 Widget 測試） | 容易（ViewModel 可直接測試） |

---

### 🚀 使用範例

#### 在其他頁面重複使用 ChatBubble：
```dart
ChatBubble(
  content: "這是一個重複使用的對話氣泡",
  isUser: true,
)
```

#### 在其他地方使用 EditorViewModel：
```dart
final viewModel = EditorViewModel(apiService: ApiService());
await viewModel.loadChapter("chapter_123", "Python 基礎");
await viewModel.askQuestion("什麼是類別？");
```

#### 切換 API 環境（只需改一個地方）：
```dart
// ApiService.dart - 只改這裡即可！
static const String _baseUrl = 'http://qa-server.com:5678';  // 改為 QA 環境
```

---

### ✅ 驗收清單

- ✅ 所有編譯錯誤已清除
- ✅ 原有功能完全保留（無 Breaking Changes）
- ✅ 所有網路請求已集中管理
- ✅ Model 層提供型態安全
- ✅ ViewModel 層處理所有業務邏輯
- ✅ UI 元件已模組化和可重複利用
- ✅ 代碼架構符合 MVVM 和單一職責原則

---

### 📝 後續改進建議

1. **單元測試** - 為 `EditorViewModel` 和 `ApiService` 編寫單元測試
2. **Dependency Injection** - 使用 `get_it` package 管理依賴
3. **狀態管理升級** - 如需更複雜的狀態管理，可升級為 Riverpod 或 BLoC
4. **環境配置** - 使用 `flutter_dotenv` 管理不同環境的 API 地址
5. **錯誤處理** - 在 ViewModel 中添加更詳細的錯誤處理和恢復邏輯

---

**重構完成日期：** 2026-06-12
**遵循架構：** MVVM + Clean Architecture
**相容性：** 無破壞性改動（完全向後相容）
