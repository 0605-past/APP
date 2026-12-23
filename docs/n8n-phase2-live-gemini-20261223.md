# 第二階段線上 Gemini 抽樣紀錄

- 測試時間：2026-12-23 19:08:46 至 19:09:12（Asia/Taipei）
- Git HEAD：`422cb18`
- n8n：`http://127.0.0.1:5678`
- 呼叫次數：12 / 12（已用完本次核准上限）
- 完整原始回覆：`C:\intellect_archive_backup_20261223_n8n-predeploy-20261223-190740\gemini-live-tests.json`
- 本檔不記錄任何 API Key、Token 或其他憑證。
- 這些是部署後的真實呼叫結果，不是模擬數字。舊的 474/444 來源模擬不得標成這次結果。

線上模型在呼叫前已讀回：chat / ai-fix / generate-summary / review-quiz / process-link / suggest-terms 為 `models/gemini-2.5-flash`；process-image 為 HTTP `gemini-2.5-flash`。

## 總表

| # | 案例 | 工作流 | HTTP | 秒 | 結果摘要 |
|---|---|---|---|---|---|
| 1 | chat-qa-1 | chat-with-chapter | 200 | 2.351 | 回答死結定義；來源 `seg-os-001` 與逐字摘錄通過 Flutter 驗證 |
| 2 | chat-qa-2 | chat-with-chapter | 200 | 1.203 | 回答四條件；來源 `seg-os-002` 與 `blk-os-slide-1` 通過驗證 |
| 3 | chat-qa-3 | chat-with-chapter | 200 | 0.781 | 回答銀行家算法；來源 `seg-os-003` 通過驗證 |
| 4 | chat-unmap-1 | chat-with-chapter | 200 | 1.296 | 章節是 TCP/UDP，問題問死結；`sources` 為 `[]`，並標補充說明不是課堂原文 |
| 5 | chat-unmap-2 | chat-with-chapter | 200 | 1.078 | 問題問 LRU/Clock，課堂沒講；`sources` 為 `[]` |
| 6 | chat-preview-1 | chat-with-chapter | 200 | 9.861 | 預習模式；`sources` 為 `[]` |
| 7 | ai-fix-1 | ai-fix | 200 | 1.320 | 回傳原文。這次輸入本身沒有錯字，所以沒有改寫 |
| 8 | summary-1 | generate-summary | 200 | 2.607 | 產出含本堂重點、投影片說明、連結重點、複習建議的摘要 |
| 9 | quiz-1 | review-quiz | 200 | 1.725 | 產出 4 題 |
| 10 | image-1 | process-image | 200 | 2.576 | 讀出投影片標題與四個必要條件 |
| 11 | link-1 | process-link | 422 | 0.385 | 維基百科回 HTTP 429，工作流在呼叫 Gemini 前就停止 |
| 12 | terms-1 | suggest-terms | 200 | 1.630 | 回傳 40 個作業系統相關詞 |

11 次 HTTP 200。第 11 次沒有成功摘要連結，也沒有再補呼叫，因為 12 次上限已用完。

## 章節上下文（案例 1–3、5、8、9 共用）

```
【課堂逐字稿】
[segment_id=seg-os-001] 第1段：今天先講作業系統的死結。死結是兩個以上的行程互相等待對方釋放資源，結果大家都停住。
[segment_id=seg-os-002] 第2段：死結的四個必要條件是互斥、持有並等待、不可搶奪、循環等待。只要破壞其中一個條件，就能預防死結。
[segment_id=seg-os-003] 第3段：銀行家算法是 Dijkstra 提出的死結避免方法，系統在核發資源前先判斷是否仍處於安全狀態。
【投影片 / 白板 — block_id=blk-os-slide-1 — deadlock-conditions.png】
死結必要條件：Mutual Exclusion、Hold and Wait、No Preemption、Circular Wait。
【參考連結 — block_id=blk-os-link-1 — https://example.edu/deadlock】
教材補充：資源分配圖若出現循環，且每種資源只有一份，就可以判定發生死結。
```

無法對應案例 4 的上下文只有 TCP 三向交握與 UDP 兩段。

## 完整回覆

### 1. chat-qa-1　問題：什麼是死結？

回答：

> 根據課堂內容，死結（Deadlock）是指兩個以上的行程互相等待對方釋放資源，結果大家都停住。

來源：

```json
[{"type":"segment","label":"第1段","snippet":"死結是兩個以上的行程互相等待對方釋放資源，結果大家都停住","segment_id":"seg-os-001"}]
```

Flutter `enrichChatSources`：回傳 1，保留 1，`verified=true`。

### 2. chat-qa-2　問題：死結的四個必要條件是什麼？

回答：

> 死結的四個必要條件為：
> 1. 互斥 (Mutual Exclusion)
> 2. 持有並等待 (Hold and Wait)
> 3. 不可搶奪 (No Preemption)
> 4. 循環等待 (Circular Wait)
>
> 只要破壞其中一個條件，就能預防死結。

來源：

```json
[
  {"type":"segment","label":"第2段","snippet":"死結的四個必要條件是互斥、持有並等待、不可搶奪、循環等待。","segment_id":"seg-os-002"},
  {"type":"image","label":"第1張投影片","snippet":"死結必要條件：Mutual Exclusion、Hold and Wait、No Preemption、Circular Wait。","block_id":"blk-os-slide-1"}
]
```

Flutter `enrichChatSources`：回傳 2，保留 2，皆 `verified=true`。

### 3. chat-qa-3　問題：銀行家算法是做什麼的？

回答：

> 銀行家算法（Banker's Algorithm）是 Dijkstra 提出的死結避免方法，系統在核發資源前會先判斷是否仍處於安全狀態。

來源：

```json
[{"type":"segment","label":"第3段","snippet":"銀行家算法是 Dijkstra 提出的死結避免方法，系統在核發資源前先判斷是否仍處於安全狀態。","segment_id":"seg-os-003"}]
```

Flutter `enrichChatSources`：回傳 1，保留 1，`verified=true`。

### 4. chat-unmap-1　問題：死結的四個必要條件是什麼？（章節只有 TCP/UDP）

回答：

> 課堂內容中並沒有提到「死結的四個必要條件」相關內容。
>
> 補充說明：
> 這不是課堂原文。在作業系統或計算機科學中，死結（Deadlock）的四個必要條件通常是指：互斥（Mutual Exclusion）、佔有並等待（Hold and Wait）、不可剝奪（No Preemption），以及循環等待（Circular Wait）。

來源：`[]`

Flutter `enrichChatSources`：回傳 0，保留 0。

### 5. chat-unmap-2　問題：這堂課怎麼比較 LRU 與 Clock 置換算法？

回答：

> 在這堂課的筆記內容中，並沒有提到 LRU（Least Recently Used）與 Clock 頁面置換算法的比較。

來源：`[]`

Flutter `enrichChatSources`：回傳 0，保留 0。

### 6. chat-preview-1　預習：上課前先解釋什麼是死結。

回答為一般知識長文，含死結定義、生活例子、四個必要條件、預防／避免／偵測與復原、鴕鳥政策。來源：`[]`。Flutter 驗證後仍為 0。全文見原始 JSON。

### 7. ai-fix-1

輸入：`今天講死結，兩個行程互相等待對方釋放資源，結果大家都停住。四個必要條件是互斥、持有並等待、不可搶奪、循環等待。`

輸出：與輸入相同。

### 8. summary-1

```
## 本堂重點
- 死結（Deadlock）是指兩個以上的行程互相等待對方釋放資源，導致系統停滯的現象。
- 產生死結必須同時滿足四個必要條件：互斥（Mutual Exclusion）、持有並等待（Hold and Wait）、不可搶奪（No Preemption）以及循環等待（Circular Wait）。
- 只要破壞上述四個必要條件中的其中一個，就能有效預防死結的發生。
- 銀行家演算法（Banker's Algorithm）是由 Dijkstra 提出的死結避免方法，系統會在核發資源之前，先判斷分配後是否仍處於安全狀態。

## 投影片與圖片說明
- **deadlock-conditions.png**：列出死結發生的四個必要條件。｜關鍵詞：死結條件、Mutual Exclusion

## 參考連結重點
- 補充教材說明若資源分配圖出現循環且每種資源只有一份，即可判定發生死結，有助於理解死結的檢測方式。

## 複習建議
建議課後複習死結的四個必要條件各自代表的意義，並熟悉銀行家演算法的安全狀態判斷邏輯。
```

### 9. quiz-1

1. 請解釋作業系統中的「死結」（Deadlock），並說明其發生的情境。
2. 請列舉出死結發生的四個必要條件（可使用英文或中文）。若要預防死結，核心的方法原則是什麼？
3. 根據教材補充，在資源分配圖中，判斷是否發生死結的兩個條件為何？
4. 「銀行家算法」（Banker's Algorithm）是由誰提出的？它主要是用來做什麼的死結處理方法？

### 10. image-1

自製 JPEG 標題為「作業系統：死結必要條件」，內文列出四條件與「破壞任一條件即可預防死結」。模型讀出：

```
1. 類型：投影片
2. 標題或主題：作業系統：死結必要條件
3. 可見文字：
   - 1. 互斥 Mutual Exclusion
   - 2. 持有並等待 Hold and Wait
   - 3. 不可搶奪 No Preemption
   - 4. 循環等待 Circular Wait
   - 破壞任一條件即可預防死結
4. 圖表示意：無圖表，為條列式文字清單。
5. 本張重點：本張投影片詳細列出了作業系統中產生死結（Deadlock）所需的四個必要條件：互斥、持有並等待、不可搶奪以及循環等待。這四個條件必須同時成立，系統才會發生死結現象。只要透過設計破壞其中任一條件，即可有效預防死結的發生。
6. 關鍵詞：作業系統、死結、死結必要條件、互斥、持有並等待、不可搶奪、循環等待、預防死結
```

### 11. link-1

請求網址：`https://zh.wikipedia.org/wiki/死結`

回覆：`{"message":"網頁無法開啟（HTTP 429），請確認網址正確、不需要登入。"}`

這次沒有取得連結摘要，也沒有證據顯示 Gemini 被呼叫。

### 12. terms-1

```
行程、執行緒、行程同步、互斥量、號誌、死結、產出、忙碌等待、行程排程、先到先服務、最短作業優先、迴轉時間、搶佔式、記憶體管理、分頁、實體記憶體、虛擬記憶體、頁面置換、最近最少使用、快取記憶體、頁框、核心態、使用者態、系統呼叫、中斷處理、檔案配置、索引節點、存取控制、磁碟排程、執行緒安全、死結預防、死結避免、死結偵測、行程通訊、管線、共享記憶體、通訊埠、覆蓋、區段、執行緒池
```

## 這次能下的結論

- 部署後的 chat 工作流能回傳真實 `segment_id` / `block_id` 與逐字摘錄；這 3 題可對應問答的來源都通過現行 Flutter 驗證。
- 兩題無法對應與一題預習都沒有捏造課堂來源。
- 連結摘要這次因目標網站 429 失敗，不能當成 process-link 已完成真實 Gemini 抽樣。
- 這 12 次不是 175/110 術語實驗，也不是正式語音實驗。
