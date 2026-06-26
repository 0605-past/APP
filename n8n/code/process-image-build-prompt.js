// Paste into n8n -> IA - process-image -> Build Prompt
// Or run: scripts\reimport-process-image.ps1

const body = $input.first().json.body ?? $input.first().json;
const b64 = body.image_base64 ?? '';
const name = (body.name ?? '圖片').trim();
const course = (body.course_name ?? '').trim();

if (!b64) throw new Error('missing image_base64');

function loadGeminiKey() {
  try {
    const k = $env.GEMINI_API_KEY;
    if (k) return String(k).trim();
  } catch (e) {}
  const fs = require('fs');
  const root = String($env.IA_PROJECT_ROOT || 'C:/intellect_archive_app').replace(/\\/g, '/');
  const candidates = [root + '/config/local.env', 'config/local.env'];
  for (const envPath of candidates) {
    if (!fs.existsSync(envPath)) continue;
    const text = fs.readFileSync(envPath, 'utf8');
    for (const line of text.split(/\r?\n/)) {
      const t = line.trim();
      if (!t || t[0] === '#') continue;
      const i = t.indexOf('=');
      if (i < 1) continue;
      if (t.slice(0, i).trim().toUpperCase() === 'GEMINI_API_KEY') {
        return t.slice(i + 1).trim();
      }
    }
  }
  return '';
}

const geminiApiKey = loadGeminiKey();
if (!geminiApiKey) {
  throw new Error('GEMINI_API_KEY missing. Restart n8n via scripts/Start n8n.bat');
}

const prompt = `你是「Intellect Archive」課堂筆記系統的投影片／白板視覺分析助手。分析圖片「${name}」${course ? `（課程：${course}）` : ''}，產出繁體中文 OCR 描述供問答使用。`;

return [{
  json: {
    geminiApiKey,
    requestUrl: 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent',
    requestBody: {
      contents: [{ parts: [
        { text: prompt },
        { inline_data: { mime_type: 'image/jpeg', data: b64 } },
      ]}],
      generationConfig: { temperature: 0.2 },
    },
  },
}];
