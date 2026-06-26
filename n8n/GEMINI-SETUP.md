# Gemini 憑證設定（AI Agent 用）

## 1. 在 n8n 建立憑證（只需做一次）

1. 開 http://localhost:5678
2. 左側 **Credentials** → **Add Credential**
3. 搜尋 **Google Gemini(PaLM) API** 或 **Google PaLM API**
4. 名稱填：**`Gemini Intellect Archive`**（必須一致，工作流已綁這個名稱）
5. API Key 貼上（已寫在 `config/local.env`，重灌後從那裡複製）
6. Save

## 2. 匯入工作流後連結憑證

匯入 `n8n/workflows/ia-*.json` 後，若 AI Agent 節點顯示紅色驚嘆號：

1. 點開 **Gemini 2.5 Flash** 子節點
2. Credential 選 **Gemini Intellect Archive**
3. Model 確認是 **`models/gemini-2.5-flash`** 或 **`models/gemini-2.5-flash-lite`**

## 3. 模型對照

| 工作流 | 模型 |
|--------|------|
| ai-fix, chat, summary | `gemini-2.5-flash` |
| process-link | `gemini-2.5-flash-lite`（較省配額） |
| process-image | `gemini-2.5-flash`（Vision，用環境變數 Key） |

要全部改成 Flash-lite：把各 JSON 裡 `models/gemini-2.5-flash` 改成 `models/gemini-2.5-flash-lite`。

## 4. AI Agent 基本流程

```
Webhook → Build Prompt (Code) → AI Agent → Format Response → Respond to Webhook
                                      ↑
                              Gemini 2.5 Flash（子節點）
```

**Respond to Webhook 設定：**
- Respond With: **JSON**
- Response Body: 用 Expression `={{ $json }}` 或 `={{ { answer: $json.answer, sources: [] } }}`
- **不要**用 `JSON.stringify()`

## 5. 重啟 n8n

改完 `config/local.env` 或憑證後，關掉 n8n 黑色視窗，再雙擊 **Start n8n.bat**。
