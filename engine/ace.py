"""Local ACE-Step 1.5 / HTDemucs / Seed-VC production."""

import json, subprocess, sys, shutil
from pathlib import Path
import numpy as np
from produce import ROOT, SR, ff, read, save, export, convert
from fetch_models import files

ACE = ROOT / ".ace"
VOICE = ROOT / ".voice/bin/python"
def synth(directory, caption, lyrics, bpm, seconds, seed, lm=True, language="zh", audition=False, region=None):
    directory.mkdir(exist_ok=True, parents=True)
    song = directory / "song.wav"
    if song.exists():
        return song
    request = directory / "prompt.json"
    data = dict(
        caption=caption,
        lyrics=lyrics,
        bpm=bpm,
        duration=seconds,
        vocal_language=language,
        timesignature="4",
        keyscale="D minor",
        seed=seed,
        inference_steps=8,
        guidance_scale=1.0,
        shift=3.0,
        output_format="wav16",
        synth_model=files[0],
        lm_model=files[3],
        use_cot_caption=False,
    )
    extra = []
    if region:
        source, start, end = region
        from scipy.io import wavfile
        rate, original = wavfile.read(source)
        left, right = round(start * rate), min(len(original), round(end * rate))
        if left < 0 or right - left < rate:
            raise ValueError("重做范围至少一秒，且必须落在原曲内")
        data.update(task_type="repaint", repainting_start=start, repainting_end=right / rate)
        extra = ["--src-audio", source]
        lm = False
    request.write_text(json.dumps(data, ensure_ascii=False, indent=2))

    def run(tool):
        subprocess.run(
            [ACE / "build" / tool, "--models", ACE / "models", "--request", request, *extra], cwd=ACE, check=True
        )

    if lm:
        run("ace-lm")
        request = directory / "prompt0.json"
        codes = json.loads(request.read_text())
        if not codes.get("audio_codes"):
            raise ValueError("ACE-Step 未生成音频编码")
        codes.update(output_format="wav16", lyrics=lyrics, duration=seconds)
        request.write_text(json.dumps(codes, ensure_ascii=False, indent=2))
    run("ace-synth")
    wav = request.with_name(request.stem + "0.wav")
    duration = len(read(wav)) / SR
    if audition and not 15 <= round(duration) <= 240:
        raise ValueError("生成时长超出 15 到 240 秒，已保留原音频")
    if not audition and duration < seconds * 0.95:
        raise ValueError("生成音频过短，保留现场")
    if region:
        # Only copy the selected samples. Crossfade inside the two boundaries.
        channels = 1 if original.ndim == 1 else original.shape[1]
        raw = ff("-i", wav, "-ar", str(rate), "-ac", str(channels), "-f", "f32le", "-")
        patch = np.frombuffer(raw, "<f4").reshape((-1,) + original.shape[1:])[left:right]
        if len(patch) != right - left or not np.isfinite(patch).all() or patch.std() < 0.0001:
            raise ValueError("局部生成音频缺失或过短，已保留原版")
        scale = 1 if original.dtype.kind == "f" else float(2 ** (8 * original.itemsize - 1))
        old = original[left:right] / scale
        gain = np.clip(old.std() / patch.std(), 0.6, 1.7)
        w = np.ones(len(patch))
        fade = int(rate * .08)
        w[:fade] = np.linspace(0, 1, fade)
        w[-fade:] = w[:fade][::-1]
        w = w.reshape((-1,) + (1,) * (patch.ndim - 1))
        combined = old * (1-w) + patch * gain * w
        original[left:right] = np.clip(combined, -1, 1 - 1e-7) * scale
        wavfile.write(song, rate, original)
    else:
        wav.rename(song)
    return song


def split(song):
    base = song.parent / "htdemucs" / song.stem
    if not (base / "no_vocals.wav").exists():
        subprocess.run(
            [
                VOICE,
                "-m",
                "demucs.separate",
                "-n",
                "htdemucs",
                "--two-stems",
                "vocals",
                "--shifts",
                "0",
                "-d",
                "cpu",
                "--float32",
                "-o",
                song.parent,
                song,
            ],
            check=True,
        )
    return base / "vocals.wav", base / "no_vocals.wav"


def reference():
    dest = ROOT / "runs/test-tone"
    ref = dest / "ref.wav"
    if not ref.exists():
        sample = synth(
            dest,
            "Mandarin Chinese male solo rap, low warm grainy baritone, dry close microphone, confident rhythmic flow, minimal sparse kicks, no backing voices",
            "[Verse]\n夜里那一班车 开往城市北边\n收起口袋里面 那张皱的零钱\n灯光掠过我的脸\n明天见 明天见\n我在路上 再走一遍",
            94,
            22,
            7425,
            True,
        )
        vocal, _ = split(sample)
        x = read(vocal)
        i = max(range(0, len(x) - 7 * SR, SR), key=lambda j: np.mean(x[j : j + 7 * SR] ** 2))
        if np.std(x[i : i + 7 * SR]) < 0.009:
            raise ValueError("测试音色无效")
        save(ref, x[i : i + 7 * SR])
    return ref


def stems(source, d, key, seconds):
    lead, beat = split(source)
    duration = len(read(lead)) / SR
    if abs(duration - seconds) > seconds * 0.05:
        raise ValueError("分轨时长偏差过大")
    for f, tag in [(lead, "guide"), (beat, "backing"), (source, "before")]:
        ff(
            "-i",
            f,
            "-af",
            f"atempo={duration / seconds:.9f},aresample={SR},apad,atrim=end_sample={seconds * SR},afade=t=out:st={seconds - 1.6}:d=1.6",
            "-ac",
            "1" if tag == "guide" else "2",
            d / f"{key}-{tag}.wav",
        )


def align_dynamics(guide, converted):
    # Compare onset envelopes, not waveforms: the two timbres differ.
    def onsets(x):
        level = np.sqrt(np.mean(x.reshape(-1, SR // 100) ** 2, axis=1))
        return np.maximum(0, np.diff(np.log1p(level * 100)))
    a, b = onsets(guide), onsets(converted)
    scale = np.linalg.norm(a) * np.linalg.norm(b)
    if scale < 1e-6:
        return converted
    scores = np.array([np.dot(a[max(0, -k):len(a)-max(0, k)], b[max(0, k):len(b)-max(0, -k)]) / scale
                       for k in range(-16, 17)])
    lag = int(scores.argmax()) - 16
    if scores.max() < max(0.18, scores[16] + 0.05):
        return converted
    shift = lag * (SR // 100)
    return np.pad(converted, (max(-shift, 0), max(shift, 0)))[max(shift, 0):max(shift, 0)+len(guide)]


def change_voice(d, key, seconds, ref, detailed=False):
    n = seconds * SR
    guide = read(d / f"{key}-guide.wav")
    if np.std(guide) < 0.002:
        raise ValueError("生成曲无人声")
    if detailed:
        clean = d / "clean-reference.wav"
        ff("-i", ref, "-af", "highpass=f=75,silenceremove=start_periods=1:start_duration=0.12:start_threshold=-45dB:start_silence=0.1,loudnorm=I=-20:TP=-3:LRA=10", "-ar", str(SR), "-ac", "1", clean)
        if len(read(clean)) < 3 * SR:
            raise ValueError("去除开头静音后有效参考过短，请重录")
        ref = clean
    converted = convert(d, key, ref, n, detailed)
    if detailed:
        converted = align_dynamics(guide, converted)
    # Follow the source dynamics to suppress voice hallucinations in instrumental gaps.
    rms = lambda x: np.sqrt(np.mean(x.reshape(-1, 441) ** 2, axis=1) + 1.0e-10)
    envelope = np.convolve(rms(guide), np.ones(13) / 13, "same")
    ratio = np.clip(envelope / np.maximum(0.001, np.convolve(rms(converted), np.ones(13) / 13, "same")), 0, 3)
    gain = ratio * np.clip(envelope / 0.012, 0, 1)
    if detailed:
        # Limit gain pumping in breaths and between words.
        # Track the phrase contour without flattening consonants and vibrato.
        window = np.hanning(27)
        slow = np.convolve(gain, window / window.sum(), "same")
        gain = np.minimum(2, 0.55 * gain + 0.45 * slow)
        gain *= np.clip(envelope / 0.004, 0, 1)
    converted *= np.interp(np.arange(n) / 441, np.arange(len(gain)), gain)
    if np.std(converted) < 0.002:
        raise ValueError("换声后音量过低")
    save(d / f"{key}-lead.wav", converted / max(1, np.max(np.abs(converted)) / 0.97))


def master(d, key, seconds, gain=1.12, space=0, compression=0, bpm=93, doubling=0, polish=False, pop=False):
    n = seconds * SR
    out = d / "专辑"
    out.mkdir(exist_ok=True)
    for tag in ["backing", "before"]:
        shutil.copyfile(d / f"{key}-{tag}.wav", out / f"{key}-{tag}.wav")
    fx = "highpass=f=68,"
    if polish:
        fx += "equalizer=f=260:t=q:w=1:g=-1.6,equalizer=f=3100:t=q:w=1:g=1.3,deesser=i=0.25:m=0.35:f=0.55,"
    if pop and polish:
        fx = "highpass=f=60,equalizer=f=300:t=q:w=1:g=-1.2,highshelf=f=8500:g=1.0,deesser=i=0.22:m=0.34:f=0.55,"
    if compression:
        fx += f"acompressor=threshold=0.10:ratio={1+compression/25}:attack=12:release=110:makeup={1+compression/160},"
    if space:
        fx += f"aecho=1:0.9:36|{round(30000/bpm)}:{space*0.0014}|{space*0.0022},"
    voice = f"[1:a]{fx}volume={gain},pan=stereo|c0=c0|c1=c0"
    if doubling:
        voice += (f",asplit[dry][copy];[copy]highpass=f=150,vibrato=f=1.7:d=0.18,"
                  f"adelay=17|31,volume={doubling/250}[wide];[dry][wide]amix=inputs=2:normalize=0")
    mix = "[v];[0:a][v]"
    if polish:
        mix = ("[vox];[vox]asplit[v][key];[0:a]highpass=f=27[beat];"
               "[beat][key]sidechaincompress=threshold=0.07:ratio=1.5:attack=12:release=160[bed];[bed][v]")
    chain = f"{voice}{mix}amix=inputs=2:normalize=0,loudnorm=I=-14:TP=-1.5:LRA=8,aresample=44100,apad,atrim=end_sample={n},afade=t=out:st={seconds - 1}:d=1"
    if pop and polish:
        # Gentler, slower ducking keeps sustained notes from pumping the backing.
        chain = chain.replace("ratio=1.5:attack=12:release=160", "ratio=1.3:attack=22:release=240")
    if pop:
        chain = chain.replace("TP=-1.5:LRA=8", "TP=-1.9:LRA=10").replace("attack=12:release=110", "attack=24:release=190")
    ff(
        "-i",
        d / f"{key}-backing.wav",
        "-i",
        d / f"{key}-lead.wav",
        "-filter_complex",
        chain,
        "-c:a",
        "pcm_s24le",
        out / f"{key}.wav",
    )
    ff("-i", out / f"{key}.wav", "-b:a", "256k", out / f"{key}.mp3")
    if any(len(read(out / f"{key}.{suffix}")) != n for suffix in ["mp3", "wav"]):
        raise ValueError("解码采样数不匹配")


def finish(plan, d, seconds, *, cover=False):
    out = d / "专辑"
    for i, t in enumerate(plan["tracks"], 1):
        k = f"{i:02}"
        matches = d / (k + "-guide.match.json")
        if not matches.exists():
            subprocess.run([sys.executable, Path(__file__).with_name("align.py"), d, k, str(seconds)], check=True)
        stats = json.loads(matches.read_text())
        times = stats["times"]
        (out / (k + ".lrc")).write_text(
            "\n".join(f"[{int(s // 60):02}:{s % 60:05.2f}]" + line for s, line in zip(times, t["lyrics"]))
        )
        (out / (k + "-lyrics.txt")).write_text(t.get("script") or "\n".join(t["lyrics"]))
    export(plan, out, not plan.get("original"), cover)
