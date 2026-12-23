"""本機即時語音辨識（Whisper）：吃 PCM 串流，依停頓切句，回傳逐句文字。

取代 Chrome Web Speech API（會中途卡住、漏字、錯字多）。
- 每 0.5 秒看一次尚未處理的音訊，用 Silero VAD 找說話區段
- 說話停頓 ≥ 0.8 秒、或單句超過 15 秒 → 定稿（beam search，品質優先）
- 句子還沒結束 → 每約 0.8 秒產生一次「預覽」（greedy，速度優先）
- 課程專有名詞放進 initial_prompt，提升術語準確度
"""
from __future__ import annotations

import os
import re
import threading
import time
from typing import Callable

import numpy as np
import torch

from common import SAMPLE_RATE

MODEL_NAME = os.environ.get("IA_WHISPER_MODEL", "large-v3-turbo")

PAUSE_SEC = 0.8            # 停頓多久算一句結束
MAX_SEGMENT_SEC = 15.0     # 單句最長，超過就找內部空隙強制切
PARTIAL_EVERY_SEC = 0.8    # 預覽更新頻率
TICK_SEC = 0.5
PAD_SEC = 0.25             # 句子前後多留一點，避免吃字

_HALLUCINATIONS = [
    "字幕由", "請不吝點贊", "訂閱", "謝謝觀看", "感謝觀看", "謝謝大家", "Amara.org",
    "中文字幕", "字幕志願者", "明鏡", "點贊", "打賞", "謝謝收看", "請訂閱",
    "作詞・作曲・編曲", "作詞作曲編曲", "請多多指教", "請多多",
]
_PROMPT_TAILS = (
    "以下是繁體中文的大學課堂內容",
    "大學課堂內容",
    "這場課堂內容",
    "這堂課堂內容",
)
_PUNCT_ONLY = re.compile(r"^[\s。．，、！？!?；;：:…·.\-—_~～（）()]+$")
_THANKS_ONLY = re.compile(
    r"^(?:謝謝大家|感謝大家|謝謝收看|謝謝觀看|感謝觀看|多謝|謝謝|感謝)"
    r"(?:[。．.!！…\s]*(?:謝謝大家|感謝大家|謝謝收看|謝謝觀看|感謝觀看|多謝|謝謝|感謝))*"
    r"[。．.!！…\s]*$"
)
_KANA_ONLY = re.compile(r"^[\u3040-\u30ffー。．.!！\s]+$")
_CJK = r"\u3400-\u9fff"
_PUNCT_MAP = {",": "，", "?": "？", "!": "！", ":": "：", ";": "；", ".": "。"}


class WhisperEngine:
    """Whisper 模型 + VAD + 簡繁轉換；整個伺服器共用一份（GPU 一次只跑一個請求）。"""

    def __init__(self, model_name: str = MODEL_NAME) -> None:
        from faster_whisper import WhisperModel
        from opencc import OpenCC
        from silero_vad import load_silero_vad

        self.model_name = model_name
        self.device = "cuda" if torch.cuda.is_available() else "cpu"
        compute = "float16" if self.device == "cuda" else "int8"
        self.model = WhisperModel(model_name, device=self.device, compute_type=compute)
        self.cc = OpenCC("s2twp")
        self.vad = load_silero_vad()
        self.gpu_lock = threading.Lock()
        self.vad_lock = threading.Lock()

    # ── VAD ──
    def speech_spans(self, audio: np.ndarray) -> list[tuple[int, int]]:
        from silero_vad import get_speech_timestamps

        if len(audio) < SAMPLE_RATE // 4:
            return []
        with self.vad_lock:
            ts = get_speech_timestamps(
                torch.from_numpy(audio), self.vad, threshold=0.3,
                sampling_rate=SAMPLE_RATE, min_silence_duration_ms=300,
                min_speech_duration_ms=200,
            )
        return [(int(t["start"]), int(t["end"])) for t in ts]

    # ── ASR ──
    def transcribe(self, audio: np.ndarray, prompt: str, final: bool) -> str:
        if len(audio) < SAMPLE_RATE // 5:
            return ""
        with self.gpu_lock:
            segs, _ = self.model.transcribe(
                audio, language="zh", task="transcribe",
                beam_size=5 if final else 1, best_of=1,
                temperature=(0.0, 0.2) if final else 0.0,
                condition_on_previous_text=False,
                initial_prompt=prompt or None,
                vad_filter=False, without_timestamps=True,
                no_speech_threshold=0.6, compression_ratio_threshold=2.4,
            )
            parts = []
            for s in segs:
                if s.no_speech_prob > 0.7 and s.avg_logprob < -0.8:
                    continue
                parts.append(s.text)
        return self.clean("".join(parts))

    def clean(self, text: str) -> str:
        return clean_transcript(self.cc.convert(text.strip()))


def _collapse_repeats(text: str) -> str:
    prev = None
    gap = r"[\s。．，、！？!?；;：:…·.]*"
    while prev != text:
        prev = text
        text = re.sub(rf"(.{{2,40}}?)(?:{gap}\1){{2,}}", r"\1", text)
        text = re.sub(rf"(.{{4,40}}?){gap}\1", r"\1", text)
        text = re.sub(r"(謝謝)(?:[。．.!！\s]*謝謝)+", r"謝謝", text)
    # 幻覺重複被截斷時，尾巴常是同一句的前半段
    for n in range(min(40, len(text) - 2), 5, -1):
        unit = text[:n]
        rest = text[n:]
        if not rest:
            continue
        while rest.startswith(unit):
            rest = rest[len(unit):]
        if rest and unit.startswith(rest):
            return unit
    return text


def _norm_echo(text: str) -> str:
    return re.sub(r"[\s。．，、！？!?；;：:…·.]+", "", text)


def clean_transcript(text: str) -> str:
    """Drop Whisper junk: 謝謝幻覺、純標點、亂碼、重複句。"""
    if not text:
        return ""
    text = text.replace("\ufffd", "").replace("\uFFFD", "")
    text = "".join(ch for ch in text if ch == "\n" or ch >= " ")
    for bad in (
        "謝謝觀看", "感謝觀看", "謝謝大家", "感謝大家", "謝謝收看", "請訂閱", "字幕由",
        "以下是繁體中文的大學課堂內容", "大學課堂內容", "這場課堂內容", "這堂課堂內容",
        "作詞・作曲・編曲", "作詞作曲編曲", "請多多指教",
    ):
        text = text.replace(bad, "")
    text = _collapse_repeats(text.strip())
    text = _fullwidth_punct(text)
    text = _repair_unmatched_parens(text)
    text = re.sub(r"[。．]{2,}", "。", text)
    text = re.sub(r"[，,]{2,}", "，", text)
    text = text.strip(" ，,（(")
    thanks = r"(?:謝謝大家|感謝大家|謝謝收看|謝謝觀看|感謝觀看|多謝|謝謝|感謝)(?![\u3400-\u9fffA-Za-z0-9])"
    text = re.sub(rf"^(?:{thanks}[。．.!！…\s，,]*)+", "", text)
    text = re.sub(rf"(?:[。．.!！…\s，,]+{thanks})+[。．.!！…\s]*$", "", text)
    text = text.strip(" ，,")
    if not text or _PUNCT_ONLY.match(text):
        return ""
    if _THANKS_ONLY.match(text):
        return ""
    if _KANA_ONLY.match(text):
        return ""
    if re.fullmatch(r"[作詞作曲編曲・\s]+", text):
        return ""
    if re.fullmatch(r"請多多[。．.!！…\s]*", text):
        return ""
    for bad in _HALLUCINATIONS:
        if bad in text and len(text) < 24:
            return ""
    letters = re.sub(r"\s+", "", text)
    if letters and sum(1 for ch in letters if "\u3400" <= ch <= "\u9fff" or ch.isalnum()) < max(1, len(letters) // 3):
        return ""
    return text.strip()


def strip_prompt_leak(text: str, course: str = "") -> str:
    text = (text or "").strip()
    if not text:
        return ""
    course = (course or "").strip()
    if course:
        text = text.replace(f"（{course}）", "")
        text = text.replace(f"({course})", "")
        text = text.replace(f"（{course}", "")
        text = text.replace(f"({course}", "")
        # 短回應後面常黏上課程名，例如「對，巨量資料分析。」
        text = re.sub(
            rf"^(.{{1,4}})[，,、\s]+{re.escape(course)}[。．.!！…\s]*$",
            r"\1。",
            text,
        )
        if re.fullmatch(rf"{re.escape(course)}[。．.!！…\s]*", text):
            return ""
    for tail in _PROMPT_TAILS:
        text = text.replace(tail, "")
    return clean_transcript(text)


def suppress_echo(previous: str, current: str) -> str:
    """Drop a new final that only repeats the previous committed sentence."""
    current = clean_transcript(current)
    if not current:
        return ""
    prev = (previous or "").strip()
    if not prev:
        return current
    prev_n = _norm_echo(prev)
    cur_n = _norm_echo(current)
    if not cur_n:
        return ""
    if prev_n == cur_n and cur_n:
        return ""
    if len(cur_n) >= 6 and prev_n.endswith(cur_n):
        return ""
    return current


def _repair_unmatched_parens(text: str) -> str:
    """Whisper 幻覺常留下不成對的括號，改成逗號以免看起來像亂碼。"""
    extra = (text.count("（") + text.count("(")) - (text.count("）") + text.count(")"))
    if extra <= 0:
        return text
    chars = list(text)
    for i in range(len(chars) - 1, -1, -1):
        if extra <= 0:
            break
        if chars[i] in "（(":
            chars[i] = "，"
            extra -= 1
    return "".join(chars)


def _fullwidth_punct(text: str) -> str:
    """Whisper 輸出的 , ? ! : ; 是半形；與中文相鄰時換成全形（英文句子裡的保留）。"""

    def repl(m: re.Match) -> str:
        return _PUNCT_MAP[m.group(0)]

    text = re.sub(rf"(?<=[{_CJK}])[,?!:;.]", repl, text)           # 前面是中文
    text = re.sub(rf"[,?!:;.](?=\s*[{_CJK}])", repl, text)          # 後面是中文
    return re.sub(rf"([，？！：；。])\s+(?=[{_CJK}])", r"\1", text)  # 全形標點後不留空白


class AsrStream:
    """一個錄音場次的即時辨識。"""

    def __init__(
        self,
        engine: WhisperEngine,
        total_samples: Callable[[], int],
        get_audio: Callable[[int, int], np.ndarray],
        course: str = "",
        terms: list[str] | None = None,
    ) -> None:
        self.engine = engine
        self._total = total_samples
        self._audio = get_audio
        self.course = course.strip()
        self.terms = [t.strip() for t in (terms or []) if t.strip()][:40]
        self.finals: list[dict] = []
        self.partial: dict | None = None
        self.commit_pos = 0
        self._last_partial_total = 0
        self._last_final = ""
        self._stop = threading.Event()
        self._lock = threading.Lock()
        self.last_error: str | None = None
        self._thread = threading.Thread(target=self._run, daemon=True)
        self._thread.start()

    def stop(self) -> None:
        self._stop.set()

    def _prompt(self) -> str:
        head = "以下是繁體中文的大學課堂內容"
        if self.course:
            head += f"（{self.course}）"
        head += "。"
        if self.terms:
            head += "相關詞彙：" + "、".join(self.terms) + "。"
        return head

    def _run(self) -> None:
        while not self._stop.is_set():
            try:
                with self._lock:
                    self._tick(force=False)
                self.last_error = None
            except Exception as e:  # noqa: BLE001  伺服器不能因為一次辨識失敗就死掉
                self.last_error = repr(e)
            self._stop.wait(TICK_SEC)

    def flush(self) -> None:
        """錄音結束：把還沒定稿的音訊全部辨識完。"""
        with self._lock:
            for _ in range(20):
                before = self.commit_pos
                self._tick(force=True)
                if self.commit_pos == before or self._total() - self.commit_pos < SAMPLE_RATE // 5:
                    break
            self.partial = None

    def snapshot(self, after: int) -> dict:
        return {
            "segments": [f for f in self.finals if f["i"] >= after],
            "partial": self.partial,
            "seconds": self._total() / SAMPLE_RATE,
            "committed_seconds": self.commit_pos / SAMPLE_RATE,
            "error": self.last_error,
        }

    # ── 核心 ──
    def _tick(self, force: bool) -> None:
        total = self._total()
        pend = total - self.commit_pos
        if pend < int(0.4 * SAMPLE_RATE):
            return
        audio = self._audio(self.commit_pos, total)
        spans = self.engine.speech_spans(audio)
        if not spans:
            # 純靜音：丟掉，只留最後 0.5 秒（避免吃掉剛開口的字）
            if pend > 2 * SAMPLE_RATE or force:
                self.commit_pos = total - SAMPLE_RATE // 2 if not force else total
            self.partial = None
            return

        first = spans[0][0]
        last_end = spans[-1][1]
        trailing = len(audio) - last_end
        duration = last_end - first
        pad = int(PAD_SEC * SAMPLE_RATE)

        too_long = duration >= int(MAX_SEGMENT_SEC * SAMPLE_RATE)
        paused = trailing >= int(PAUSE_SEC * SAMPLE_RATE)
        if force or paused or too_long:
            if paused or force:
                cut = min(len(audio), last_end + pad)
            else:
                cut = self._best_cut(spans, first, len(audio))
            seg = audio[max(0, first - pad):cut]
            text = suppress_echo(
                self._last_final,
                strip_prompt_leak(
                    self.engine.transcribe(seg, self._prompt(), final=True),
                    self.course,
                ),
            )
            # 先清預覽再放定稿，避免輪詢端在兩者之間看到「定稿＋同一句的舊預覽」
            self.partial = None
            if text:
                self.finals.append({
                    "i": len(self.finals),
                    "start": (self.commit_pos + first) / SAMPLE_RATE,
                    "end": (self.commit_pos + cut) / SAMPLE_RATE,
                    "text": text,
                })
                self._last_final = text
            self.commit_pos += cut
            self._last_partial_total = 0
            self.partial = None
            return

        # 句子還在進行：定期更新預覽
        if duration >= int(0.6 * SAMPLE_RATE) and total - self._last_partial_total >= int(PARTIAL_EVERY_SEC * SAMPLE_RATE):
            seg = audio[max(0, first - pad):]
            text = suppress_echo(
                self._last_final,
                strip_prompt_leak(
                    self.engine.transcribe(seg, self._prompt(), final=False),
                    self.course,
                ),
            )
            self._last_partial_total = total
            self.partial = {"text": text, "start": (self.commit_pos + first) / SAMPLE_RATE} if text else None

    @staticmethod
    def _best_cut(spans: list[tuple[int, int]], first: int, length: int) -> int:
        """單句太長時，挑一個內部空隙（越後面、越長越好）切開；找不到就切在目前結尾。"""
        best = None
        best_gap = 0
        for (a_start, a_end), (b_start, _b_end) in zip(spans, spans[1:]):
            gap = b_start - a_end
            if a_end - first < 5 * SAMPLE_RATE:
                continue
            if gap >= best_gap:
                best_gap = gap
                best = a_end + gap // 2
        return best if best is not None else length
