"""彙整 18 次語音實驗。未執行的列保持空白，不填假結果。

用法：
  C:\\intellect_data\\venv\\Scripts\\python.exe tool/eval/speech_experiment_summarize.py ^
    --records path/to/records --out path/to/summary.md
"""
from __future__ import annotations

import argparse
import json
import subprocess
from pathlib import Path

PLAN = [
    (1, "A", "whisper"),
    (2, "A", "chrome"),
    (3, "B", "chrome"),
    (4, "B", "whisper"),
    (5, "C", "whisper"),
    (6, "C", "chrome"),
    (7, "A", "chrome"),
    (8, "A", "whisper"),
    (9, "B", "whisper"),
    (10, "B", "chrome"),
    (11, "C", "chrome"),
    (12, "C", "whisper"),
    (13, "A", "whisper"),
    (14, "B", "chrome"),
    (15, "C", "whisper"),
    (16, "A", "chrome"),
    (17, "B", "whisper"),
    (18, "C", "chrome"),
]


def score(record_path: Path) -> dict:
    dart = Path(r"C:\src\flutter\bin\dart.bat")
    completed = subprocess.run(
        [str(dart), "run", "tool/eval/speech_metrics.dart", "--record", str(record_path)],
        cwd=Path(__file__).resolve().parents[2],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    return json.loads(completed.stdout)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--records", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    records_dir = Path(args.records)
    rows = []
    for run, script, engine in PLAN:
        path = records_dir / f"run-{run:02d}.json"
        if not path.exists():
            rows.append(
                {
                    "run": run,
                    "script": script,
                    "engine": engine,
                    "status": "未執行",
                }
            )
            continue
        record = json.loads(path.read_text(encoding="utf-8"))
        if record.get("status") == "needsHumanReferenceReview":
            rows.append(
                {
                    "run": run,
                    "script": script,
                    "engine": engine,
                    "status": "needsHumanReferenceReview",
                }
            )
            continue
        scored_path = records_dir / f"run-{run:02d}.score-input.json"
        scored_path.write_text(
            json.dumps(
                {
                    "rawReference": record.get("rawReference"),
                    "rawHypothesis": record.get("rawHypothesis"),
                    "reference": record.get("normalizedReference"),
                    "hypothesis": record.get("normalizedHypothesis"),
                    "normalizedReference": record.get("normalizedReference"),
                    "normalizedHypothesis": record.get("normalizedHypothesis"),
                    "referenceSentences": record.get("referenceSentences"),
                    "hypothesisSegments": record.get("hypothesisSegments"),
                    "spokenDiffersFromScript": record.get("spokenDiffersFromScript"),
                    "referenceCorrected": record.get("referenceCorrected"),
                    "appPreviewToCommitMs": record.get("appPreviewToCommitMs"),
                    "appLastCommitMs": record.get("appLastCommitMs"),
                    "normalization": record.get("normalization"),
                },
                ensure_ascii=False,
                indent=2,
            ),
            encoding="utf-8",
        )
        scored = score(scored_path)
        rows.append(
            {
                "run": run,
                "script": script,
                "engine": engine,
                "status": scored.get("status", record.get("status")),
                "cer": scored.get("cer"),
                "substitutions": scored.get("substitutions"),
                "deletions": scored.get("deletions"),
                "insertions": scored.get("insertions"),
                "referenceChars": scored.get("referenceChars"),
                "distance": scored.get("distance"),
                "completeMissRate": scored.get("completeMissRate"),
                "partialMissRate": scored.get("partialMissRate"),
                "appPreviewToCommitMs": record.get("appPreviewToCommitMs"),
            }
        )

    lines = [
        "# 語音實驗彙整",
        "",
        "未執行的列保持空白。延遲欄是 App 預覽到寫入，不是聲學逐段定稿延遲。",
        "",
        "| 次數 | 稿 | 引擎 | 狀態 | CER | S | D | I | 參考字元 | 完全漏句率 | 部分遺漏率 |",
        "|---|---|---|---|---|---|---|---|---|---|---|",
    ]
    for row in rows:
        lines.append(
            "| {run} | {script} | {engine} | {status} | {cer} | {substitutions} | {deletions} | {insertions} | {referenceChars} | {completeMissRate} | {partialMissRate} |".format(
                run=row["run"],
                script=row["script"],
                engine=row["engine"],
                status=row.get("status", ""),
                cer="" if row.get("cer") is None else f"{row['cer']:.4f}",
                substitutions="" if row.get("substitutions") is None else row["substitutions"],
                deletions="" if row.get("deletions") is None else row["deletions"],
                insertions="" if row.get("insertions") is None else row["insertions"],
                referenceChars="" if row.get("referenceChars") is None else row["referenceChars"],
                completeMissRate=""
                if row.get("completeMissRate") is None
                else f"{row['completeMissRate']:.4f}",
                partialMissRate=""
                if row.get("partialMissRate") is None
                else f"{row['partialMissRate']:.4f}",
            )
        )

    lines.extend(["", "## 分路徑彙整", ""])
    for engine in ("whisper", "chrome"):
        scored_rows = [
            row
            for row in rows
            if row["engine"] == engine and row.get("status") == "scored"
        ]
        if not scored_rows:
            lines.append(f"- {engine}：尚無已計分結果。")
            continue
        total_distance = sum(row["distance"] for row in scored_rows)
        total_chars = sum(row["referenceChars"] for row in scored_rows)
        weighted = total_distance / total_chars if total_chars else 0
        mean = sum(row["cer"] for row in scored_rows) / len(scored_rows)
        lines.append(
            f"- {engine}：已計分 {len(scored_rows)} 次；總字元加權 CER {weighted:.4f}；各次 CER 平均 {mean:.4f}。"
        )

    Path(args.out).write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(args.out)


if __name__ == "__main__":
    main()
