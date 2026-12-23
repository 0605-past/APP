"""Update repo chat-with-chapter prompt. Does not deploy to live n8n."""
import json
from pathlib import Path

path = Path(__file__).resolve().parents[1] / "n8n" / "workflows" / "ia-chat-with-chapter.json"
data = json.loads(path.read_text(encoding="utf-8"))

js = r"""const body = $input.first().json.body ?? $input.first().json;
const question = (body.user_question ?? '').trim();
const context = (body.context ?? '').trim();
const course = (body.course_name ?? '').trim();
const chapterId = (body.chapter_id ?? '').trim();
const terminology = Array.isArray(body.terminology) ? body.terminology.filter(Boolean) : [];
const hasContent = body.has_chapter_content === true || context.length > 0;
const mode = hasContent ? 'chapter' : 'general';

if (!question) throw new Error('缺少 user_question');

const termsHint = terminology.length
  ? `\n本課程常用術語：${terminology.join('、')}。`
  : '';
const courseHint = course ? `課程「${course}」` : '本課程';

let systemMessage;
let chatInput;

if (mode === 'general') {
  systemMessage = `你是「Intellect Archive 智慧課堂筆記系統」的學習助教。

【目前模式】預習／自由問答
- 學生尚未錄音或尚未建立本章節筆記，想先理解概念再上課做筆記
- 這是正常且鼓勵的使用方式

【回答原則】
1. 用繁體中文清楚解釋，適合大學生
2. 依${courseHint}的學科角度回答；可用該領域的標準知識${termsHint}
3. 專有名詞建議中英並列，例如：死結（Deadlock）、互斥（Mutual Exclusion）
4. 可先給結論，再用條列補充；複雜概念舉簡短例子
5. 不要捏造「本堂課老師說了…」「你的筆記寫著…」等不存在的課堂紀錄
6. 不要說「根據您提供的資料」等空泛開場
7. 可在結尾輕提：錄音或插入投影片後再問，可對照你的課堂內容回答
8. 此模式的內容屬於一般知識，不是課堂來源

【出處】
此模式無章節筆記可引用。正文後另起一行輸出：
SOURCES_JSON:{"sources":[]}`;

  chatInput = `${course ? `【課程】${course}\n` : ''}【模式】預習問答（尚無章節筆記）\n\n【學生問題】\n${question}`;
} else {
  systemMessage = `你是「Intellect Archive 智慧課堂筆記系統」的課堂助教，協助大學生複習本堂課內容。

【目前模式】依章節筆記回答
- 上下文每一段都有 [segment_id=...]，每張投影片與連結都有 block_id=...
- 只能引用本次提供的這些真實 ID，禁止自行猜測、推算或捏造 ID

【回答原則】
1. 先根據【章節內容】回答。課堂依據寫在「課堂內容：」之後
2. 若需補充一般知識，必須另起「補充說明：」，並寫明這不是課堂原文
3. 繁體中文；專有名詞可中英並列${termsHint}
4. 逐字稿與投影片衝突時，以投影片文字為準
5. 不要捏造筆記中沒有的內容
6. 找不到可支持的課堂原文時，明確說明，且 sources 用 []

【出處標示】
回答正文後另起一行（不要用 code fence）：
SOURCES_JSON:{"sources":[{"type":"segment","label":"第3段","snippet":"必須是該段逐字原文摘錄","segment_id":"上下文中的真實段落ID"},{"type":"image","label":"第1張投影片","snippet":"必須是該區塊逐字原文摘錄","block_id":"上下文中的真實區塊ID"}]}
- type: segment | image | link
- segment_id / block_id 必須原樣抄自本次上下文，禁止自創
- snippet 必須是該來源中連續出現的逐字原文，不可改寫，不可過短到無法確認
- 不可只給段號或「第 N 段」而不給 ID 與摘錄
- 無法確認時 sources 為 []，禁止為了填格式而捏造`;

  const courseLine = course ? `【課程】${course}` : '';
  const chapterLine = chapterId ? `【章節 ID】${chapterId}` : '';
  chatInput = `${courseLine}${courseLine && chapterLine ? '\n' : ''}${chapterLine}\n【模式】依章節筆記\n\n【章節內容】\n${context}\n\n【學生問題】\n${question}`;
}

return [{ json: { chatInput, systemMessage, mode } }];
"""

for node in data["nodes"]:
    if node.get("name") == "Build Prompt":
        node["parameters"]["jsCode"] = js
    if node.get("name") == "Gemini 2.5 Flash":
        node["parameters"]["modelName"] = "models/gemini-2.5-flash"

path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"updated {path}")
