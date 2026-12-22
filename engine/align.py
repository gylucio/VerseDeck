"""Match ASR syllables to the supplied text, preserving monotonic line timing."""

import json, re, sys
from pathlib import Path
import numpy as np



def syllables(s):
    from pypinyin import lazy_pinyin
    tokens = []
    for part in re.findall(r"[一-龥]+|[A-Za-z]+(?:['’][A-Za-z]+)?", s):
        tokens.extend(lazy_pinyin(part) if "一" <= part[0] <= "龥" else [part.lower().replace("’", "'")])
    return tokens


def align(wav, lines, duration):
    import mlx_whisper
    from huggingface_hub import hf_hub_download

    cache = wav.with_suffix(".asr.json")
    if not cache.exists():
        path = Path(
            hf_hub_download(
                "mlx-community/whisper-large-v3-turbo", "weights.safetensors", local_files_only=True
            )
        ).parent
        result = mlx_whisper.transcribe(
            str(wav),
            path_or_hf_repo=str(path),
            language="zh",
            word_timestamps=True,
            condition_on_previous_text=False,
            temperature=0.0,
        )
        cache.write_text(json.dumps(result["segments"], ensure_ascii=False, default=float))
    # Whisper can hallucinate repeated credits in silent vocal stems.
    from produce import read, SR
    samples = read(wav)
    width = SR // 20
    rms = np.sqrt(np.mean(samples[:len(samples)//width*width].reshape(-1, width) ** 2, axis=1))
    floor = min(0.002, float(rms.max()) * 0.005) if len(rms) else 0
    heard = []
    time = []
    for seg in json.loads(cache.read_text()):
        left = max(0, int(seg["start"] * 20) - 2)
        right = int(seg["end"] * 20) + 3
        if not np.any(rms[left:right] > floor):
            continue
        for w in seg.get("words", []):
            syl = syllables(w["word"])
            heard.extend(syl)
            time.extend(np.linspace(w["start"], w["end"], len(syl), endpoint=False))
    words = [syllables(l) for l in lines]
    actual = sum(words, [])
    n, m = len(actual), len(heard)
    if not n or not m:
        raise ValueError("无中文人声可供对齐")
    score = np.zeros((n + 1, m + 1), dtype=int)
    score[0, :] = -np.arange(m + 1)
    score[:, 0] = -np.arange(n + 1)
    for i, a in enumerate(actual, 1):
        for j, b in enumerate(heard, 1):
            score[i, j] = max(
                score[i - 1, j - 1] + (3 if a == b else -1), score[i - 1, j] - 1, score[i, j - 1] - 1
            )
    anchors, indices = {}, {}
    i, j = n, m
    while i and j:
        if actual[i - 1] == heard[j - 1] and score[i, j] == score[i - 1, j - 1] + 3:
            anchors[i - 1] = time[j - 1]
            indices[i - 1] = j - 1
            i -= 1
            j -= 1
        elif score[i, j] == score[i - 1, j] - 1:
            i -= 1
        elif score[i, j] == score[i, j - 1] - 1:
            j -= 1
        else:
            i -= 1
            j -= 1
    if len(anchors) < 3:
        raise ValueError("歌词匹配失败，请重新生成")
    idx = sorted(anchors)
    syllable_times = np.interp(np.arange(n), idx, [anchors[k] for k in idx])
    if idx[0]:
        syllable_times[: idx[0]] = np.linspace(time[0], anchors[idx[0]], idx[0], endpoint=False)
    syllable_times[idx[-1] :] = np.linspace(anchors[idx[-1]], duration, n - idx[-1], endpoint=False)
    edges = np.cumsum([0] + [len(a) for a in words])
    ratios = [
        round(sum(i in anchors for i in range(lo, hi)) / int(hi - lo), 2) if hi > lo else None
        for lo, hi in zip(edges, edges[1:])
    ]
    starts = np.interp(edges[:-1], np.arange(n + 1), np.append(syllable_times, duration))
    gap = min(0.24, duration / (len(starts)+1))
    for i in range(1, len(starts)):
        starts[i] = max(starts[i], starts[i - 1] + gap)
    for i in reversed(range(len(starts))):
        starts[i] = min(starts[i], duration - gap * (len(starts) - i))
    issues = []
    for k, ratio in enumerate(ratios):
        if ratio is not None and ratio < .6:
            reason = "疑似漏唱或未识别" if ratio == 0 else "疑似错唱或咬字不清"
            issues.append(dict(line=k, time=float(starts[k]), reason=reason))
    # Extra repeated phrases, excluding repetitions already present in the script.
    matched = set(indices.values())
    until = 0
    for j in range(3, m):
        if j < until:
            continue
        for size in range(min(j, m-j, 24), 2, -1):
            if heard[j-size:j] == heard[j:j+size] and any(
                all(x not in matched for x in range(begin, begin+size)) for begin in (j-size, j)
            ):
                k = max(0, int(np.searchsorted(starts, time[j], side="right")) - 1)
                issues.append(dict(line=k, time=float(time[j]), reason="疑似额外重复"))
                until = j + size
                break
    report = {
        "issues": sorted(issues, key=lambda item: item["time"]),
        "matched": len(anchors),
        "lineMatch": ratios,
        "total": n,
        "asr": m,
        "ratio": round(len(anchors) / n, 3),
        "times": list(starts),
    }
    print(wav, report["ratio"], flush=True)
    wav.with_suffix(".match.json").write_text(json.dumps(report))
    return starts


def pitch_review(original, converted):
    # RMVPE returns one pitch estimate per 10 ms. Ignore short consonants and slides.
    voiced = (original > 0) & (converted > 0)
    if voiced.sum() < 50:
        return None
    error = np.zeros(len(original))
    error[voiced] = np.abs(12 * np.log2(converted[voiced] / original[voiced]))
    review = []
    for start in range(0, len(error) - 29, 10):
        if (error[start:start+30] > 1.5).sum() >= 24:
            if not review or start / 100 - review[-1] >= 3:
                review.append(round(max(0, start / 100 - 0.5), 2))
    return review


def compare_pitch(folder):
    import librosa
    import torch
    sys.path.insert(0, str(Path.cwd()))
    from modules.rmvpe import RMVPE
    from hf_utils import load_custom_model_from_hf

    weights = load_custom_model_from_hf("lj1995/VoiceConversionWebUI", "rmvpe.pt")
    model = RMVPE(weights, is_half=False, device="cpu")
    def contour(tag):
        samples, _ = librosa.load(folder / f"01-{tag}.wav", sr=16000)
        with torch.inference_mode():
            return np.concatenate([model.infer_from_audio(samples[i:i+320000])[:2000]
                                   for i in range(0, len(samples), 320000)])
    review = pitch_review(contour("guide"), contour("lead"))
    if review is not None:
        (folder / "pitch.json").write_text(json.dumps({"review": review}))


if __name__ == "__main__" and sys.argv[1] == "--pitch":
    compare_pitch(Path(sys.argv[2]))
elif __name__ == "__main__":
    d = Path(sys.argv[1])
    plan = json.loads((d / "plan.json").read_text())
    track = plan["tracks"][int(sys.argv[2]) - 1]
    align(d / (sys.argv[2] + "-guide.wav"), track["lyrics"], int(sys.argv[3]))
