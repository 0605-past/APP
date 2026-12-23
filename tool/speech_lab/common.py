"""語音實驗共用工具：讀 RTTM、讀音訊、算說話者聲紋。"""
from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

import numpy as np
import soundfile as sf

SAMPLE_RATE = 16000


@dataclass(frozen=True)
class Seg:
    start: float
    end: float
    speaker: str

    @property
    def dur(self) -> float:
        return self.end - self.start


def read_rttm(path: str | Path) -> list[Seg]:
    segs: list[Seg] = []
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        p = line.split()
        if len(p) < 8 or p[0] != "SPEAKER":
            continue
        start, dur = float(p[3]), float(p[4])
        segs.append(Seg(start, start + dur, p[7]))
    return sorted(segs, key=lambda s: s.start)


def load_audio(path: str | Path, channel: int = 0) -> np.ndarray:
    """讀成 16 kHz 單聲道 float32。支援 wav / flac（多聲道只取指定聲道）。"""
    data, sr = sf.read(str(path), dtype="float32", always_2d=True)
    if sr != SAMPLE_RATE:
        raise ValueError(f"需要 {SAMPLE_RATE} Hz，實際 {sr} Hz，請先用 ffmpeg 轉檔")
    return np.ascontiguousarray(data[:, min(channel, data.shape[1] - 1)])


def overlap_ratio(seg: Seg, others: list[Seg]) -> float:
    """seg 有多少比例的時間被其他說話者同時說話覆蓋。"""
    covered: list[tuple[float, float]] = []
    for o in others:
        if o.speaker == seg.speaker or o.end <= seg.start or o.start >= seg.end:
            continue
        covered.append((max(seg.start, o.start), min(seg.end, o.end)))
    if not covered:
        return 0.0
    covered.sort()
    total, cur_s, cur_e = 0.0, covered[0][0], covered[0][1]
    for s, e in covered[1:]:
        if s > cur_e:
            total += cur_e - cur_s
            cur_s, cur_e = s, e
        else:
            cur_e = max(cur_e, e)
    total += cur_e - cur_s
    return total / seg.dur if seg.dur > 0 else 0.0


class SpeakerEmbedder:
    """SpeechBrain ECAPA-TDNN 聲紋模型（不需要 Hugging Face token）。"""

    def __init__(self, device: str | None = None):
        import torch
        from speechbrain.inference.speaker import EncoderClassifier
        from speechbrain.utils.fetching import LocalStrategy

        self.torch = torch
        self.device = device or ("cuda" if torch.cuda.is_available() else "cpu")
        self.model = EncoderClassifier.from_hparams(
            source="speechbrain/spkrec-ecapa-voxceleb",
            savedir=str(Path.home() / ".cache" / "ia_speech_lab" / "ecapa"),
            run_opts={"device": self.device},
            local_strategy=LocalStrategy.COPY,
        )

    def embed(self, wave: np.ndarray) -> np.ndarray:
        """wave: 16 kHz mono float32 → L2 normalized embedding。"""
        torch = self.torch
        with torch.no_grad():
            t = torch.from_numpy(wave).float().unsqueeze(0).to(self.device)
            e = self.model.encode_batch(t).squeeze().cpu().numpy()
        return e / (np.linalg.norm(e) + 1e-9)

    def embed_segment(self, audio: np.ndarray, start: float, end: float,
                      max_len: float = 6.0) -> np.ndarray | None:
        """取片段中央最多 max_len 秒算聲紋；太短回傳 None。"""
        dur = end - start
        if dur < 0.8:
            return None
        if dur > max_len:
            mid = (start + end) / 2
            start, end = mid - max_len / 2, mid + max_len / 2
        a = audio[int(start * SAMPLE_RATE):int(end * SAMPLE_RATE)]
        return self.embed(a)
