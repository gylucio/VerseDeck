import base64
import html
import json
import os
import re
import shutil
import subprocess
import tempfile
import wave
import zipfile
from pathlib import Path
import numpy as np

ROOT = Path(os.environ["VERSEDECK_RUNTIME"])
SR = 44100



def ff(*args, data=None):
    return subprocess.run(
        ["ffmpeg", "-v", "error", "-y", *args], input=data, stdout=subprocess.PIPE, check=True
    ).stdout


def read(path):
    return np.frombuffer(ff("-i", path, "-ar", str(SR), "-ac", "1", "-f", "f32le", "-"), "<f4")


def save(path, x):
    with wave.open(str(path), "wb") as w:
        w.setparams((1, 2, SR, 0, "NONE", "NONE"))
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def embed_id3_lyrics(path, plain, lrc):
    # FFmpeg writes a custom text field for lyrics. Prepend actual ID3v2.3 USLT and SYLT frames.
    def frame(key, payload):
        return key + len(payload).to_bytes(4, "big") + b"\0\0" + payload

    def text(value):
        return value.encode("utf-16") + b"\0\0"

    language = b"zho" if re.search(r"[\u4e00-\u9fff]", plain) else b"eng"
    prefix = b"\x01" + language
    frames = frame(b"USLT", prefix + text("") + text(plain))
    timed = bytearray()
    for line in lrc.splitlines():
        match = re.fullmatch(r"\[(\d+):(\d{2})\.(\d{2,3})\](.+)", line)
        if match:
            minute, second, fraction, words = match.groups()
            ms = (int(minute) * 60 + int(second)) * 1000 + int(fraction.ljust(3, "0"))
            timed += text(words) + ms.to_bytes(4, "big")
    if timed:
        frames += frame(b"SYLT", prefix + b"\x02\x01" + text("") + timed)
    tmp = path.with_suffix(".tmp")
    with path.open("rb") as src, tmp.open("wb") as dst:
        header = src.read(10)
        if header[:6] != b"ID3\x03\0\0":
            raise ValueError("需要标准 ID3v2.3 标签")
        size = sum(n << shift for n, shift in zip(header[6:], (21, 14, 7, 0))) + len(frames)
        dst.write(header[:6] + bytes((size >> shift) & 127 for shift in (21, 14, 7, 0)) + frames)
        shutil.copyfileobj(src, dst)
    tmp.replace(path)


def tag_masters(plan, out, cover):
    """Keep the original PCM and MP3 streams. Only the FLAC copy needs encoding."""
    picture = ["-i", out / "cover.png"] if cover else []
    attach = ["-map", "1:v:0", "-c:v", "copy", "-disposition:v:0", "attached_pic",
              "-metadata:s:v:0", "comment=Cover (front)"] if cover else []
    for i, track in enumerate(plan["tracks"], 1):
        stem = f"{i:02}"
        tags = dict(title=track["title"], artist=track.get("artist") or plan["artist"],
                    album=plan["album"], album_artist=plan["artist"], track=str(i), genre=track["style"])
        metadata = ["-map_metadata", "-1"]
        for key, value in tags.items():
            metadata += ["-metadata", f"{key}={value}"]
        lrc = (out / (stem + ".lrc")).read_text(encoding="utf-8-sig").strip()
        plain = "\n".join(track["lyrics"])
        wav, mp3 = out / (stem + ".wav"), out / (stem + ".mp3")
        with tempfile.TemporaryDirectory(dir=out) as tmp:
            tagged = Path(tmp)
            ff("-i", mp3, *picture, "-map", "0:a:0", "-c:a", "copy", *metadata, *attach,
               "-id3v2_version", "3", tagged / mp3.name)
            embed_id3_lyrics(tagged / mp3.name, plain, lrc)
            ff("-i", wav, *picture, "-map", "0:a:0", "-c:a", "flac", *metadata, *attach,
               "-metadata", "LYRICS=" + (lrc or plain), "-metadata", "UNSYNCEDLYRICS=" + plain,
               tagged / (stem + ".flac"))
            ff("-i", wav, "-map", "0:a:0", "-c:a", "copy", *metadata, tagged / wav.name)
            # WAV readers vary. Keep RIFF INFO and reuse the MP3's ID3v2 tag for artwork.
            with (tagged / mp3.name).open("rb") as src, (tagged / wav.name).open("r+b") as dst:
                header = src.read(10)
                if header[:3] != b"ID3" or dst.read(4) != b"RIFF":
                    raise ValueError("无法写入音频标签")
                size = sum(n << shift for n, shift in zip(header[6:], (21, 14, 7, 0)))
                tag = header + src.read(size)
                dst.seek(0, 2)
                dst.write(b"id3 " + len(tag).to_bytes(4, "little") + tag + b"\0" * (len(tag) % 2))
                length = dst.tell() - 8
                dst.seek(4)
                dst.write(length.to_bytes(4, "little"))
            for f in tagged.iterdir():
                f.replace(out / f.name)


def export(plan, out, ref, cover=None):
    if cover:
        shutil.copyfile(cover, out / "cover.png")
    tag_masters(plan, out, bool(cover))
    esc = html.escape

    def uri(f):
        return base64.b64encode((out / f).read_bytes()).decode()

    css = """body{max-width:680px;margin:6vh auto;padding:20px;background:#101113;color:#eee;font:16px system-ui}
    article{background:#1c1d21;border-radius:18px;margin:20px 0;padding:22px}b,summary{color:#c3ff39}
    pre{white-space:pre-wrap;line-height:1.8}audio{width:100%;margin:12px 0}summary{cursor:pointer}"""
    title = esc(plan["album"])
    note = "AI 辅助创作 · " + ("原唱混音" if plan.get("original") else "转换人声" if ref else "合成声节奏样带")
    if len(plan["tracks"]) > 1 and "palette" in plan:
        note = "AI 辅助创作 · 专辑"
    cover = f'<img style="width:100%;max-width:420px;border-radius:15px" src="data:image/png;base64,{uri("cover.png")}">' if (out / "cover.png").is_file() else ""
    page = f'<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{title}</title><style>{css}</style>{cover}<h1>{title}</h1><p>{esc(plan["artist"])} · {note}</p>'
    for i, t in enumerate(plan["tracks"], 1):
        key = f"{i:02}"
        words = esc("\n".join(t["lyrics"]))
        artist = esc(t.get("artist", plan["artist"]))
        page += f'<article><b>{key}　{artist}　{esc(t["style"])} / {t["bpm"]} BPM</b><h3>{esc(t["title"])}</h3><audio controls preload="none" src="data:audio/mpeg;base64,{uri(key + ".mp3")}"></audio><details><summary>歌词</summary><pre>{words}</pre></details></article>'
    page += '<script>const list=[...document.querySelectorAll("audio")];list.forEach((a,i)=>{a.onplay=()=>list.forEach(b=>{if(a!==b)b.pause()});a.onended=()=>{if(list[i+1]?.closest("article")?.querySelector("details"))list[i+1].play()}})</script></html>'
    (out / "index.html").write_text(page)
    (out / "分享文案.txt").write_text(
        f"《{plan['album']}》 / {plan['artist']}\n"
        + note
        + "\n"
        + "\n".join(
            f"{i:02} 《{t['title']}》 · {t['style']} · {t['lyrics'][0]}"
            for i, t in enumerate(plan["tracks"], 1)
        )
    )
    with zipfile.ZipFile(out.parent / "VerseDeck.zip", "w", zipfile.ZIP_DEFLATED, compresslevel=1) as zipout:
        for f in sorted(out.iterdir()):
            if f.suffix in (".lrc", ".mp3", ".flac", ".png", ".wav", ".html", ".txt"):
                name = f.name
                if f.stem.isdigit() and 1 <= int(f.stem) <= len(plan["tracks"]):
                    track = plan["tracks"][int(f.stem) - 1]
                    credit = (track.get("artist") or plan["artist"]) + " - " + track["title"]
                    safe = re.sub(r'[\\/:*?"<>|\x00-\x1f]', "-", credit).strip(" .")[:56]
                    name = f.stem + " " + safe + f.suffix
                zipout.write(f, name)


def convert(folder, key, ref, n, detailed=False):
    engine = ROOT / ".seed-vc"
    with tempfile.TemporaryDirectory() as temp:
        output = Path(temp)
        subprocess.run(
            [
                ROOT / ".voice/bin/python",
                "openrap_metal.py",
                "--diffusion-steps",
                "24" if detailed else "12",
                "--source",
                folder / (key + "-guide.wav"),
                "--target",
                ref,
                "--output",
                output,
                "--f0-condition",
                "True",
                "--fp16",
                "False",
            ],
            cwd=engine,
            env={**os.environ, "PYTORCH_ENABLE_MPS_FALLBACK": "1"},
            check=True,
        )
        x = read(next(output.glob("vc_*.wav")))
        if abs(len(x) - n) > SR // 2 or np.max(abs(x)) < 0.002:
            raise ValueError("换声时长或音量异常")
        return np.pad(x[:n], (0, max(n - len(x), 0))) * (0.48 / np.max(abs(x)))


def local_writer():
    from huggingface_hub import hf_hub_download
    from mlx_lm import load

    path = Path(
        hf_hub_download("mlx-community/Qwen3-1.7B-4bit", "model.safetensors", local_files_only=True)
    ).parent
    if not (Path(path) / "model.safetensors").exists():
        raise ValueError("本地写词模型尚未下载完成，可编辑示例歌词进行制作。")
    return load(path)
