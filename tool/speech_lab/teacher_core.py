"""老師聲紋鎖定引擎（不含網路層，方便離線評估）。

流程：
  build_profile(音訊區間)  → 用 VAD 取出說話片段，算聲紋視窗，去離群值後取中心向量，
                              並用「留一法」估計老師自己的相似度分布來決定門檻
  classify(profile, 區間)  → 取出片段中的說話聲，算聲紋，與老師中心向量比對，
                              回傳 teacher / uncertain / other
"""
from __future__ import annotations

import threading
from dataclasses import dataclass, field

import numpy as np

from common import SAMPLE_RATE, SpeakerEmbedder

WIN = 3.0
HOP = 1.0
MIN_ENROLL_SPEECH = 8.0      # 建立聲紋至少需要的說話秒數
MIN_CLASSIFY_SPEECH = 0.8    # 判斷一句話至少需要的說話秒數
MAX_CLASSIFY_SPEECH = 8.0    # 判斷一句話最多取多少秒說話聲
HI_MIN, LO_MIN = 0.25, 0.18  # 門檻下限，避免聲紋樣本太乾淨時門檻失真
# 門檻 = 比例 × 老師自身相似度。以 AISHELL-4 兩場掃描後取折衷：
# 比例愈低收得愈多（M 場適合 0.40 以下），愈高愈嚴（有相似聲音的 L 場需要 0.60 以上）。
HI_RATIO = 0.60
LO_RATIO_OF_HI = 0.80        # 「其他」門檻 = 老師門檻 × 此值；中間為「不確定」


@dataclass
class Profile:
    centroid: np.ndarray
    self_mean: float
    hi: float
    lo: float
    speech_sec: float
    windows: int
    notes: list[str] = field(default_factory=list)

    def set_strictness(self, hi_ratio: float) -> None:
        """hi_ratio 愈大愈嚴格（收得少、誤收少）。"""
        self.hi = max(HI_MIN, hi_ratio * self.self_mean)
        self.lo = max(LO_MIN, LO_RATIO_OF_HI * self.hi)


def _norm(x: np.ndarray) -> np.ndarray:
    return x / (np.linalg.norm(x, axis=-1, keepdims=True) + 1e-9)


class TeacherEngine:
    def __init__(self, device: str | None = None):
        from silero_vad import load_silero_vad

        self.embedder = SpeakerEmbedder(device)
        self.vad = load_silero_vad()
        self._lock = threading.Lock()  # 模型推論一次只跑一個

    # ---- 基礎 ----
    def speech_regions(self, audio: np.ndarray, threshold: float = 0.2):
        import torch
        from silero_vad import get_speech_timestamps

        if len(audio) < SAMPLE_RATE * 0.3:
            return []
        ts = get_speech_timestamps(
            torch.from_numpy(audio), self.vad, sampling_rate=SAMPLE_RATE,
            threshold=threshold, min_speech_duration_ms=250,
            min_silence_duration_ms=300, return_seconds=True,
        )
        return [(t["start"], t["end"]) for t in ts]

    @staticmethod
    def _rms_normalize(a: np.ndarray, target: float = 0.05) -> np.ndarray:
        rms = float(np.sqrt(np.mean(a ** 2))) if len(a) else 0.0
        if rms < 1e-5:
            return a
        return np.clip(a * min(target / rms, 30.0), -1.0, 1.0)

    def _embed_windows(self, audio: np.ndarray, regions) -> np.ndarray:
        import torch

        wins = []
        for s, e in regions:
            if e - s < 1.0:
                continue
            if e - s <= WIN:
                wins.append((s, e))
                continue
            t = s
            while t + WIN <= e + 1e-6:
                wins.append((t, t + WIN))
                t += HOP
            if wins[-1][1] < e - 0.4:
                wins.append((e - WIN, e))
        if not wins:
            return np.zeros((0, 192), dtype=np.float32)
        out = []
        full = [w for w in wins if abs((w[1] - w[0]) - WIN) < 1e-3]
        odd = [w for w in wins if abs((w[1] - w[0]) - WIN) >= 1e-3]
        n = int(WIN * SAMPLE_RATE)
        with torch.no_grad():
            for b in range(0, len(full), 32):
                chunk = full[b:b + 32]
                x = np.stack([self._rms_normalize(
                    audio[int(s * SAMPLE_RATE):int(s * SAMPLE_RATE) + n]) for s, _ in chunk])
                t = torch.from_numpy(x).to(self.embedder.device)
                out.append(self.embedder.model.encode_batch(t).squeeze(1).cpu().numpy())
        for s, e in odd:
            out.append(self.embedder.embed(self._rms_normalize(
                audio[int(s * SAMPLE_RATE):int(e * SAMPLE_RATE)]))[None, :])
        return _norm(np.concatenate(out, axis=0))

    # ---- 建立老師聲紋 ----
    def build_profile(self, audio: np.ndarray) -> Profile | None:
        with self._lock:
            regions = self.speech_regions(audio)
            speech = sum(e - s for s, e in regions)
            if speech < MIN_ENROLL_SPEECH:
                return None
            X = self._embed_windows(audio, regions)
        if len(X) < 4:
            return None
        notes: list[str] = []
        keep = np.ones(len(X), bool)
        # 去離群值：樣本區間可能混到別人，只留最像「多數人」的視窗
        for _ in range(2):
            c = _norm(X[keep].mean(0, keepdims=True))[0]
            sims = X @ c
            cut = float(np.quantile(sims[keep], 0.3))
            new_keep = sims >= cut
            if new_keep.sum() < 4:
                break
            keep = new_keep
        if keep.sum() < len(X):
            notes.append(f"已排除 {len(X) - int(keep.sum())} 個疑似其他人的視窗")
        Xk = X[keep]
        centroid = _norm(Xk.mean(0, keepdims=True))[0]
        # 留一法：每個視窗與「其餘視窗的中心」比對，估計老師自己的相似度
        total = Xk.sum(0)
        loo = []
        for v in Xk:
            c = _norm((total - v)[None, :])[0]
            loo.append(float(v @ c))
        m = float(np.mean(loo))
        profile = Profile(centroid, m, 0.0, 0.0, speech, int(keep.sum()), notes)
        profile.set_strictness(HI_RATIO)
        return profile

    # ---- 逐句判斷 ----
    def classify(self, profile: Profile, audio: np.ndarray) -> dict:
        with self._lock:
            regions = self.speech_regions(audio)
            picked, total = [], 0.0
            for s, e in sorted(regions, key=lambda r: r[0] - r[1]):  # 長的優先
                take = min(e - s, MAX_CLASSIFY_SPEECH - total)
                if take <= 0.2:
                    break
                picked.append(audio[int(s * SAMPLE_RATE):int((s + take) * SAMPLE_RATE)])
                total += take
                if total >= MAX_CLASSIFY_SPEECH:
                    break
            if total < MIN_CLASSIFY_SPEECH:
                return dict(label="uncertain", score=None, speech_sec=total,
                            reason="說話內容太短，無法判斷")
            wave = self._rms_normalize(np.concatenate(picked))
            e = self.embedder.embed(wave)
        score = float(e @ profile.centroid)
        label = "teacher" if score >= profile.hi else "other" if score < profile.lo else "uncertain"
        return dict(label=label, score=score, speech_sec=total, reason=None)
