"""不載入 Whisper，只驗證逐字稿清理規則。"""
from asr_stream import clean_transcript, strip_prompt_leak, suppress_echo


def test_thanks_hallucination_dropped() -> None:
    assert clean_transcript("謝謝。") == ""
    assert clean_transcript("謝謝謝謝謝謝") == ""
    assert clean_transcript("謝謝。謝謝。謝謝。") == ""
    assert clean_transcript("謝謝老師，我們先看這頁") == "謝謝老師，我們先看這頁"
    assert clean_transcript("好，謝謝，謝謝。") == "好"
    assert clean_transcript("那就掰掰了謝謝觀看感謝觀看") == "那就掰掰了"
    assert clean_transcript("作詞・作曲・編曲") == ""
    assert clean_transcript("編曲") == ""
    assert strip_prompt_leak("這樣（巨量資料分析", "巨量資料分析") == "這樣"
    assert strip_prompt_leak("這邊是有概念（巨量資料分析）。", "巨量資料分析") == "這邊是有概念。"
    assert strip_prompt_leak("對，巨量資料分析。", "巨量資料分析") == "對。"
    assert strip_prompt_leak("巨量資料分析。", "巨量資料分析") == ""
    assert clean_transcript("請多多") == ""
    assert clean_transcript("我都會想到這場課堂內容。") == "我都會想到。"


def test_punct_and_garbage_dropped() -> None:
    assert clean_transcript("。") == ""
    assert clean_transcript("，") == ""
    assert clean_transcript("はい。") == ""
    assert clean_transcript("インカインシー") == ""
    assert clean_transcript("競賽有拿槍\ufffd") == "競賽有拿槍"
    assert (
        clean_transcript("還是把它踢下來（趕快把它踢下來（等一下就放掉（")
        == "還是把它踢下來，趕快把它踢下來，等一下就放掉"
    )
    assert clean_transcript("（（（") == ""


def test_repeats_collapsed() -> None:
    loop = "你會不會有任何東西" * 5
    assert clean_transcript(loop) == "你會不會有任何東西"
    assert clean_transcript("你會不會有任何東西你會不會有") == "你會不會有任何東西"
    assert (
        clean_transcript("MapReduce by KingKey MapReduce by KingKey")
        == "MapReduce by KingKey"
    )


def test_echo_suppressed() -> None:
    assert suppress_echo("好，明天是在那邊。", "好，明天是在那邊。") == ""
    assert (
        suppress_echo(
            "當然記得資料檔要擺好然後可以在這邊下指令",
            "然後可以在這邊下指令",
        )
        == ""
    )
    assert suppress_echo("作業系統的死結有", "作業系統的死結有四個") == "作業系統的死結有四個"
    assert suppress_echo("好。", "好。") == ""
    assert suppress_echo("好", "好。") == ""
    assert suppress_echo("OK!", "OK!") == ""


if __name__ == "__main__":
    test_thanks_hallucination_dropped()
    test_punct_and_garbage_dropped()
    test_repeats_collapsed()
    test_echo_suppressed()
    print("ok")
