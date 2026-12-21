"""把課堂日誌整理成 record.json。不錄音、不上傳、不呼叫模型。

用法：
  C:\\intellect_data\\venv\\Scripts\\python.exe tool/eval/speech_experiment_ingest.py ^
    --lecture path/to/lecture.json --script A --engine whisper --run 1 --out record.json

若朗讀與原稿不同，先聽音訊，再加：
  --spoken-differs --reference-corrected "實際朗讀文字"
只寫 spokenNote 而不修正參考稿時，本工具拒絕計分。
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

from opencc import OpenCC

SCRIPTS = {
    "A": "今天我們先看作業系統裡的死結。死結有四個必要條件，分別是互斥、持有並等待、不可搶占，以及循環等待。互斥是指資源一次只能給一個行程使用。持有並等待是指行程拿著一些資源，同時還在等其他資源。不可搶占是指資源只能由持有它的行程自己釋放。循環等待是指存在一條行程互相等待的環。預防死結可以破壞其中一個必要條件。請記住，這四個條件要同時成立，死結才會發生。我們先看第一個例子，再看第二個例子。",
    "B": "今天改看會計。流動資產包括現金、應收帳款與存貨。折舊是把成本分攤到各期，不是把資產一次列成費用。存貨週轉率可以看出存貨轉換成銷貨的速度。這筆支出可以資本化，另一筆支出不可以資本化，兩者不能混在一起。接著說明應收帳款，再說明應付帳款。請再看一次分錄，確認借貸方向沒有寫反。",
    "C": "建立連線時，系統使用三向交握。用戶端先送出同步請求，伺服器回覆確認，用戶端再送出最後確認。傳輸層負責把資料交給正確的應用程式。路由器依據封包的目的地位址轉送資料。子網路遮罩用來區分網路位址與主機位址。壅塞控制會在網路忙碌時降低傳送速度。流量控制則避免傳送端送得比接收端處理得更快。",
}

OPENCC = OpenCC("s2twp")


def normalize(text: str) -> str:
    converted = OPENCC.convert(text)
    return re.sub(r"[^\u3400-\u9fffA-Za-z0-9]", "", converted).lower()


def split_sentences(text: str) -> list[str]:
    return [part.strip() for part in re.split(r"[。！？!?]", text) if part.strip()]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--lecture", required=True)
    parser.add_argument("--script", required=True, choices=sorted(SCRIPTS))
    parser.add_argument("--engine", required=True, choices=["whisper", "chrome"])
    parser.add_argument("--run", required=True, type=int)
    parser.add_argument("--out", required=True)
    parser.add_argument("--audio", default="")
    parser.add_argument("--spoken-differs", action="store_true")
    parser.add_argument("--reference-corrected", default="")
    parser.add_argument("--spoken-note", default="")
    args = parser.parse_args()

    lecture = json.loads(Path(args.lecture).read_text(encoding="utf-8"))
    entries = lecture.get("entries") or []
    segments = [str(item.get("text") or "").strip() for item in entries]
    segments = [item for item in segments if item]
    raw_hypothesis = "".join(segments)
    raw_reference = SCRIPTS[args.script]
    preview_to_commit = []
    for item in entries:
        start = item.get("startMs")
        committed = item.get("committedMs")
        if isinstance(start, int) and isinstance(committed, int):
            preview_to_commit.append(committed - start)
    last_commit = None
    if entries and isinstance(entries[-1].get("committedMs"), int):
        last_commit = entries[-1]["committedMs"]

    record = {
        "run": args.run,
        "script": args.script,
        "engine": args.engine,
        "lectureFile": str(Path(args.lecture)),
        "audioFile": args.audio or lecture.get("audioFile"),
        "rawReference": raw_reference,
        "rawHypothesis": raw_hypothesis,
        "rawHypothesisSegments": segments,
        "normalizedReference": normalize(raw_reference),
        "normalizedHypothesis": normalize(raw_hypothesis),
        "referenceSentences": split_sentences(raw_reference),
        "hypothesisSegments": segments,
        "normalization": "OpenCC s2twp, then remove non-Chinese/non-alnum, then lowercase Latin",
        "spokenDiffersFromScript": bool(args.spoken_differs),
        "referenceCorrected": args.reference_corrected,
        "spokenNote": args.spoken_note,
        "appPreviewToCommitMs": preview_to_commit,
        "appLastCommitMs": last_commit,
        "audioDurationMs": lecture.get("audioDurationMs"),
        "latencyNote": "appPreviewToCommitMs = committedMs - startMs。這是 App 預覽首次出現到寫入的時間，不是聲學逐段定稿延遲。",
        "diagnosticFieldsPresent": sorted(lecture.keys()),
        "entryFieldsPresent": sorted(entries[0].keys()) if entries else [],
    }
    if args.spoken_differs and not args.reference_corrected.strip():
        record["status"] = "needsHumanReferenceReview"
    else:
        record["status"] = "readyToScore"
        if args.reference_corrected.strip():
            record["normalizedReference"] = normalize(args.reference_corrected)
            record["referenceSentences"] = split_sentences(args.reference_corrected)

    Path(args.out).write_text(
        json.dumps(record, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    print(args.out)


if __name__ == "__main__":
    main()
