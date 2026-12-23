"""老師聲紋鎖定 API 伺服器（本機執行，給筆記 App 的 Chrome 呼叫）。

啟動：
  python -m uvicorn teacher_server:app --host 127.0.0.1 --port 8765

流程：
  1. POST /sessions                      建立錄音場次
  2. POST /sessions/{id}/audio?offset=N  持續上傳 16 kHz mono PCM16（offset 為第幾個取樣點）
  3. POST /sessions/{id}/lock            使用者按「這是老師」，用最近一段音訊建立聲紋
  4. POST /sessions/{id}/classify        逐句判斷是不是老師
  5. POST /sessions/{id}/finish          結束並把整場音訊存成 wav（供課後 Whisper 重轉寫）
"""
from __future__ import annotations

import os
import tempfile
import threading
import time
import uuid
import wave
from pathlib import Path

import numpy as np
from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

from common import SAMPLE_RATE
from teacher_core import Profile, TeacherEngine
from asr_stream import AsrStream, WhisperEngine

# 課堂暫存只寫系統暫存目錄。研究原始檔在 C:\intellect_data，這裡不讀也不刪。
SESSION_TMP_ROOT = Path(
    os.environ.get("IA_SESSION_TMP", str(Path(tempfile.gettempdir()) / "ia-session-wav"))
)
RESEARCH_ROOT = Path(r"C:\intellect_data")
MAX_SESSION_SECONDS = 4 * 3600

app = FastAPI(title="Intellect Archive teacher lock")
# 只給本機開發使用；上線前務必改成固定網域
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:8080", "http://127.0.0.1:8080"],
    allow_origin_regex=r"http://(localhost|127\.0\.0\.1):\d+",
    allow_methods=["*"],
    allow_headers=["*"],
)

engine: TeacherEngine | None = None
asr_engine: WhisperEngine | None = None
asr_error: str | None = None
_asr_loading = threading.Lock()


def get_asr_engine() -> WhisperEngine | None:
    """Whisper 載入失敗（沒裝套件、沒 GPU 記憶體…）時回傳 None，App 會退回 Chrome 辨識。"""
    global asr_engine, asr_error
    if asr_engine is not None:
        return asr_engine
    with _asr_loading:
        if asr_engine is None and asr_error is None:
            try:
                asr_engine = WhisperEngine()
            except Exception as e:  # noqa: BLE001
                asr_error = repr(e)
    return asr_engine


class Session:
    def __init__(self) -> None:
        self.id = uuid.uuid4().hex[:12]
        self.user_id = "anonymous"
        self.pcm = bytearray()          # int16 little endian
        self.profile: Profile | None = None
        self.asr: AsrStream | None = None
        self.created = time.time()
        self.lock = threading.Lock()

    @property
    def seconds(self) -> float:
        return len(self.pcm) / 2 / SAMPLE_RATE

    def audio(self, start: float, end: float) -> np.ndarray:
        s = max(0, int(start * SAMPLE_RATE))
        e = min(len(self.pcm) // 2, int(end * SAMPLE_RATE))
        if e <= s:
            return np.zeros(0, dtype=np.float32)
        raw = np.frombuffer(bytes(self.pcm[s * 2:e * 2]), dtype="<i2")
        return raw.astype(np.float32) / 32768.0


sessions: dict[str, Session] = {}


def get_engine() -> TeacherEngine:
    global engine
    if engine is None:
        engine = TeacherEngine()
    return engine


def get_session(sid: str) -> Session:
    s = sessions.get(sid)
    if s is None:
        raise HTTPException(404, "找不到錄音場次（伺服器可能重啟過）")
    return s


@app.on_event("startup")
def _warmup() -> None:
    get_engine()
    # Whisper 載入要幾秒到幾十秒，放背景，不擋住聲紋功能
    threading.Thread(target=get_asr_engine, daemon=True).start()


@app.get("/health")
def health() -> dict:
    return {
        "ok": True,
        "device": get_engine().embedder.device,
        "sessions": len(sessions),
        "asr": asr_engine is not None,
        "asr_model": asr_engine.model_name if asr_engine else None,
        "asr_loading": asr_engine is None and asr_error is None,
        "asr_error": asr_error,
    }


class AsrStartReq(BaseModel):
    course: str = ""
    terms: list[str] = []


@app.post("/sessions/{sid}/asr/start")
def asr_start(sid: str, req: AsrStartReq) -> dict:
    s = get_session(sid)
    eng = asr_engine
    if eng is None:
        raise HTTPException(503, asr_error or "Whisper 還在載入，請稍候")
    if s.asr is not None:
        s.asr.stop()

    def total() -> int:
        return len(s.pcm) // 2

    def audio(a: int, b: int) -> np.ndarray:
        with s.lock:
            raw = np.frombuffer(bytes(s.pcm[a * 2:b * 2]), dtype="<i2")
        return raw.astype(np.float32) / 32768.0

    s.asr = AsrStream(eng, total, audio, course=req.course, terms=req.terms)
    return {"ok": True, "model": eng.model_name, "device": eng.device}


@app.get("/sessions/{sid}/asr/poll")
def asr_poll(sid: str, after: int = 0) -> dict:
    s = get_session(sid)
    if s.asr is None:
        raise HTTPException(409, "尚未啟動辨識")
    return s.asr.snapshot(after)


@app.post("/sessions/{sid}/asr/flush")
def asr_flush(sid: str, after: int = 0) -> dict:
    s = get_session(sid)
    if s.asr is None:
        raise HTTPException(409, "尚未啟動辨識")
    s.asr.flush()
    return s.asr.snapshot(after)


class CreateSessionReq(BaseModel):
    user_id: str = ""


def _safe_user_dir(user_id: str) -> Path:
    cleaned = "".join(ch for ch in (user_id or "anonymous") if ch.isalnum() or ch in "-_")
    if not cleaned:
        cleaned = "anonymous"
    path = (SESSION_TMP_ROOT / cleaned).resolve()
    research = RESEARCH_ROOT.resolve()
    if path == research or research in path.parents:
        raise HTTPException(500, "拒絕把課堂暫存寫進研究資料目錄")
    return path


@app.post("/sessions")
def create_session(req: CreateSessionReq | None = None) -> dict:
    # 清掉太舊的場次，避免記憶體無限成長
    for sid in [k for k, v in sessions.items() if time.time() - v.created > MAX_SESSION_SECONDS]:
        sessions.pop(sid, None)
    s = Session()
    s.user_id = ((req.user_id if req else "") or "anonymous").strip() or "anonymous"
    sessions[s.id] = s
    return {"session_id": s.id, "sample_rate": SAMPLE_RATE}


@app.post("/sessions/{sid}/audio")
async def upload_audio(sid: str, offset: int, request: Request) -> dict:
    s = get_session(sid)
    body = await request.body()
    if len(body) % 2:
        body = body[:-1]
    with s.lock:
        have = len(s.pcm) // 2
        if offset > have:  # 中間掉了封包：補靜音，維持時間軸正確
            s.pcm.extend(b"\x00\x00" * (offset - have))
        elif offset < have:  # 重送：只收新的部分
            skip = (have - offset) * 2
            body = body[skip:]
        s.pcm.extend(body)
        if s.seconds > MAX_SESSION_SECONDS:
            raise HTTPException(413, "錄音太長")
        return {"seconds": s.seconds}


class LockReq(BaseModel):
    start: float
    end: float
    strictness: float | None = None


@app.post("/sessions/{sid}/lock")
def lock_teacher(sid: str, req: LockReq) -> dict:
    s = get_session(sid)
    end = min(req.end, s.seconds)
    audio = s.audio(max(0.0, end - (req.end - req.start)), end)
    prof = get_engine().build_profile(audio)
    if prof is None:
        return {"ok": False, "reason": "樣本裡聽到的說話聲不足（需要約 8 秒以上），請等老師多講一會再按一次"}
    if req.strictness:
        prof.set_strictness(req.strictness)
    s.profile = prof
    return {
        "ok": True, "speech_sec": prof.speech_sec, "windows": prof.windows,
        "self_similarity": prof.self_mean, "teacher_threshold": prof.hi,
        "other_threshold": prof.lo, "notes": prof.notes,
    }


class StrictReq(BaseModel):
    strictness: float


@app.post("/sessions/{sid}/strictness")
def set_strictness(sid: str, req: StrictReq) -> dict:
    s = get_session(sid)
    if s.profile is None:
        raise HTTPException(409, "尚未鎖定老師")
    s.profile.set_strictness(req.strictness)
    return {"teacher_threshold": s.profile.hi, "other_threshold": s.profile.lo}


class ClassifyReq(BaseModel):
    start: float
    end: float


@app.post("/sessions/{sid}/classify")
def classify(sid: str, req: ClassifyReq) -> dict:
    s = get_session(sid)
    if s.profile is None:
        raise HTTPException(409, "尚未鎖定老師")
    audio = s.audio(req.start, req.end)
    if len(audio) == 0:
        return {"label": "uncertain", "score": None, "reason": "這段時間還沒收到音訊"}
    return get_engine().classify(s.profile, audio)


@app.post("/sessions/{sid}/finish")
def finish(sid: str) -> dict:
    s = get_session(sid)
    if s.asr is not None:
        s.asr.stop()
    path = None
    if len(s.pcm) > SAMPLE_RATE * 2:
        user_dir = _safe_user_dir(s.user_id)
        user_dir.mkdir(parents=True, exist_ok=True)
        path = user_dir / f"{time.strftime('%Y%m%d_%H%M%S')}_{s.id}.wav"
        with wave.open(str(path), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SAMPLE_RATE)
            w.writeframes(bytes(s.pcm))
    sessions.pop(sid, None)
    return {"saved": str(path) if path else None, "seconds": len(s.pcm) / 2 / SAMPLE_RATE}


class LogoutCleanupReq(BaseModel):
    user_id: str = ""


@app.post("/sessions/logout-cleanup")
def logout_cleanup(req: LogoutCleanupReq) -> dict:
    user_id = (req.user_id or "").strip()
    if not user_id:
        raise HTTPException(400, "缺少 user_id")
    dropped = []
    for sid, session in list(sessions.items()):
        if session.user_id == user_id:
            if session.asr is not None:
                session.asr.stop()
            session.profile = None
            sessions.pop(sid, None)
            dropped.append(sid)
    removed = 0
    user_dir = _safe_user_dir(user_id)
    if user_dir.exists() and user_dir.is_dir():
        for wav in user_dir.glob("*.wav"):
            wav.unlink()
            removed += 1
        try:
            user_dir.rmdir()
        except OSError:
            pass
    return {"dropped_sessions": dropped, "removed_temp_wavs": removed}
