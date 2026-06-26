# 多媒體筆記整合

> 狀態：**Phase 1 進行中**（NoteBlock + 圖片 + 網址 + 整合 context）

## 已完成（Phase 1 App 端）

- [x] `NoteBlock` 模型（text / image / link / audio / video）
- [x] `Chapter.blocks` + `buildAiContext()` 整合摘要 / 問答 / 精煉
- [x] 工具列「＋」：新增圖片、貼網址
- [x] 區塊卡片 UI（狀態：分析中 / 已就緒 / 失敗 + 重試）
- [x] 本地快取含圖片 base64
- [x] API stub：`process-image`、`process-link`

## 待完成

- [ ] n8n 工作流 `POST /webhook/process-image`（Gemini Vision OCR）
- [ ] n8n 工作流 `POST /webhook/process-link`（網頁摘要）
- [ ] Phase 2：物件儲存 + 雲端同步 blocks
- [ ] Phase 3：音訊 / 影片
- [ ] Phase 4：`build-chapter-context` webhook

## 目標

支援在章節筆記中混合：文字、圖片、影片、網址、音訊，並在後續做整合摘要 / 問答 / 精煉。

## n8n 工作流（需建立）

### process-image
```
POST /webhook/process-image
Body: { chapter_id, block_id, image_base64, name, course_name }
Respond: { "extracted_text": "..." }
```

### process-link
```
POST /webhook/process-link
Body: { chapter_id, block_id, url, course_name }
Respond: { "extracted_text": "..." }
```

## 核心模型（規劃）

```dart
NoteBlock {
  id, type,        // text | image | audio | video | link
  content,         // 文字 / URL / 檔名
  extractedText,   // OCR、轉錄、網頁摘要（給 AI 用）
  storageUrl,      // 大檔案雲端 URL
  createdAt,
  order,
}
```

- 現有 `SpeechSegment` → 可逐步併入 `NoteBlock(type: text)`
- 現有 `NoteImage` → 可升級為 `NoteBlock(type: image)`

## 儲存

- **Google Sheets**：只存 `blocks_json` 索引（文字 + URL + extractedText）
- **物件儲存**（Firebase / R2 / S3）：圖片、音訊、影片本體
- 不要將 base64 大檔放 Sheets

## n8n 工作流（規劃）

| Webhook | 用途 |
|---------|------|
| `process-image` | Gemini Vision / OCR → extractedText |
| `process-audio` | Whisper 轉文字 |
| `process-link` | 抓網頁標題 + 正文摘要 |
| `process-video` | YouTube 字幕或抽音軌轉錄 |
| `build-chapter-context` | 依 order 組合所有 block → 統一 context |

摘要 / 問答 / 精煉改送 `chapter_id`，由 n8n 組 context，而非只送編輯器純文字。

## 建議分階段

1. **Phase 1**：`NoteBlock` + 文字 / 圖片 / 網址 + OCR
2. **Phase 2**：物件儲存 + 雲端同步
3. **Phase 3**：音訊 / 影片 + 轉錄
4. **Phase 4**：`build-chapter-context` + 向量索引

## UI（規劃）

工具列「＋」選單：輸入文字、新增圖片、貼網址、上傳音訊/影片。  
每項以卡片顯示，處理中顯示 OCR / 轉錄狀態。
