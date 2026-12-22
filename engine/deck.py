"""VerseDeck local stage runner. Each invocation writes a new take."""
import json, sys, secrets, shutil, re, subprocess
import numpy as np
from pathlib import Path
from ace import synth, stems, reference, change_voice, master, finish
from produce import export, local_writer, ff, read, SR, save, ROOT


def render(p, d):
    i = p["stage"]
    paths = [Path(x) for x in p["takes"]]
    if i == 6 and p.get("replaceCover"):
        source = paths[6]
        plan = json.loads((source / "plan.json").read_text())
        tracks = plan["tracks"]
        tracks[0]["title"] = p["title"]
        plan["artist"] = p["artist"]
        plan["album"] = p.get("albumTitle") or p["title"]
        out = d / "专辑"
        out.mkdir()
        for n in range(1, len(tracks) + 1):
            for ext in [".wav", ".mp3", ".lrc", "-lyrics.txt"]:
                name = f"{n:02}{ext}"
                shutil.copyfile(source / "专辑" / name, out / name)
        for name in ["01-before.wav", "01-backing.wav", "歌词时间说明.txt"]:
            if (source / "专辑" / name).is_file():
                shutil.copyfile(source / "专辑" / name, out / name)
        (d / "plan.json").write_text(json.dumps(plan, ensure_ascii=False))
        export(plan, out, not plan.get("original"), p.get("coverPath"))
        return
    seconds = p["seconds"]
    pop = p.get("isPop", False)
    if not 15 <= seconds <= 240:
        raise ValueError("时长应为 15 到 240 秒")
    if i == 1:
        if not p["story"].strip():
            raise ValueError("请先填写故事或聊天记录")
        from mlx_lm import generate
        from mlx_lm.sample_utils import make_sampler, make_logits_processors
        model, tokenizer = local_writer()
        count = min(100, max(4, round(seconds * p["bpm"] / 240 * (0.50 if pop else 0.92))))
        prompt = p.get("draftPrompt") or (p["brief"] + "\n" + p.get("writingGuide", "") + "\n" + p["story"])
        if p.get("revision"):
            prompt += "\n保留未修改的段落，输出完整歌词，不解释。"
        else:
            prompt += f"\n一次写完约{count}行。只输出原创歌词和独占一行的英文段落标签，例如 [Verse]，不要输出分析。"
        if not p["title"].strip() or (p["title"] == "未命名作品" and not p.get("titleEdited")):
            prompt += "\n第一行必须是 [Title] 加原创歌名，从第二行开始输出分段歌词。"
        text = tokenizer.apply_chat_template([dict(role="user", content=prompt)], tokenize=False,
                                             add_generation_prompt=True, enable_thinking=False)
        raw = generate(model, tokenizer, prompt=text, max_tokens=200 + count * 24, verbose=False,
                       sampler=make_sampler(temp=0.77, top_p=0.9),
                       logits_processors=make_logits_processors(repetition_penalty=1.1))
        (d / "raw.txt").write_text(raw)
        lines = [line.strip() for line in raw.splitlines() if line.strip()]
        body = [line for line in lines if not line.startswith("[")]
        if not 2 <= len(body) <= 120 or any(len(line) > 36 for line in body):
            raise ValueError("草稿行数或行长不合规，已保留 raw.txt，可手动修改。")
        if (p.get("direction") or {}).get("form") == 2 and re.search(r"(?im)^\s*\[(chorus|hook|副歌)", raw):
            raise ValueError("草稿出现副歌，请手动调整 raw.txt。")
        if p.get("commentary"):
            clock = r"午夜|凌晨|半夜|[零〇一二两三四五六七八九十0-9]+(?:点(?:半|[零〇一二三四五六七八九十0-9]+分?)?|[:：]\d{2})"
            unknown = set(re.findall(clock, raw)) - set(re.findall(clock, p["story"])) - {"一点"}
            if unknown or (len(body) >= 8 and body[:4] == body[4:8]):
                raise ValueError("草稿新增时间或整段重复，请核对 raw.txt。")
        (d / "draft.txt").write_text("\n".join(lines))
        return
    script = p["lyrics"].strip()
    lines = [x.strip() for x in script.splitlines() if x.strip() and not x.strip().startswith("[")]
    if len(lines) < 2 or len(lines) > 120 or max(map(len, lines)) > 36:
        raise ValueError("请保留 2 到 120 行歌词，每行最多 36 字")
    track = dict(title=p["title"], bpm=p["bpm"], style=p["style"], lyrics=lines, script=script)
    album = (p.get("albumTitle") or "").strip()
    plan = dict(palette=p.get("palette", "lime"), album=album or p["title"], artist=p["artist"], tracks=[track])
    plan["single"] = not album
    plan["original"] = bool(p.get("original") or p.get("blend") == 0)
    (d / "plan.json").write_text(json.dumps(plan, ensure_ascii=False))
    if i == 2:
        vocal = p.get("vocalPrompt", "clear rhythmic verses")
        if pop:
            caption = f"{p.get('language', 'Mandarin Chinese')} {p['style']}, sung pop melody, {p['bpm']} BPM, {vocal}, {p['caption']}"
        else:
            caption = f"{p['style']} {p.get('language', 'Mandarin Chinese')} rap, solo emcee, upfront vocals, lyrics in order, {p['bpm']} BPM, {vocal}, {p['caption']}"
        region = None
        if p.get("repair"):
            a, b, instruction = p["repair"]
            region = (paths[2] / "01/song.wav", float(a), float(b))
            caption = instruction + ". " + caption
        synth(d / "01", caption, script, p["bpm"], seconds, secrets.randbelow(2**30),
              language="en" if p.get("language")=="English" else "zh", audition=True, region=region)
        return
    if i == 3:
        # Keep Demucs cache within this take, away from the original recording.
        (d / "01").mkdir()
        song = d / "01/song.wav"
        song.symlink_to(paths[2] / "01/song.wav")
        stems(song, d, "01", seconds)
        guide = read(d / "01-guide.wav")
        if np.std(guide) < 0.002:
            raise ValueError("几乎没有主唱，请试听并更换原唱版本")
        from align import align
        try:
            align(d / "01-guide.wav", lines, seconds)
        except ValueError as exc:
            # A non-silent performance may contain sustained or English vocals.
            if str(exc) not in ("无中文人声可供对齐", "歌词匹配失败，请重新生成"):
                raise
            times = [round(j * seconds / len(lines), 3) for j in range(len(lines))]
            (d / "01-guide.match.json").write_text(json.dumps(dict(times=times, ratio=0, estimated=True)))
        
        return
    for name in ["guide", "backing", "before"]:
        f = f"01-{name}.wav"
        (d / f).symlink_to(paths[3] / f)
    if i == 4:
        if p.get("original"):
            (d / "01-lead.wav").symlink_to(paths[3] / "01-guide.wav")
            return
        if not p["personal"]:
            ref = reference()
        else:
            ref = d / "reference.wav"
            ff("-i", p["recording"], "-t", "25", "-ar", "44100", "-ac", "1", ref)
            if len(read(ref)) < SR * 3 or read(ref).std() < 0.002:
                raise ValueError("请录制至少 3 秒清晰人声")
        change_voice(d, "01", seconds, ref, p.get("detailed", False))
        if pop or p.get("detailed"):
            # The converted take remains usable when the optional diagnostic fails.
            check = subprocess.run([ROOT / ".voice/bin/python", Path(__file__).resolve().with_name("align.py"),
                                    "--pitch", d.resolve()], cwd=ROOT / ".seed-vc")
            if check.returncode:
                print("Pitch analysis unavailable, review vocals manually.", flush=True)
    elif i == 5:
        lead = paths[4] / "01-lead.wav"
        amount = 1 if p.get("original") else float(p.get("blend", 100)) / 100
        if amount == 1:
            (d / "01-lead.wav").symlink_to(lead)
        else:
            x, y = read(lead), read(d / "01-guide.wav")
            mixed = x * amount + y * (1 - amount)
            save(d / "01-lead.wav", mixed / max(1, np.max(np.abs(mixed))))
        master(d, "01", seconds, 10 ** (p["gain"] / 20), p.get("space", 0), p.get("compression", 0), p["bpm"], p.get("doubling", 0), p.get("polish", False), pop=pop)
        x = np.frombuffer(ff("-i", d / "专辑/01.wav", "-f", "f32le", "-"), "<f4")
        if not np.isfinite(x).all() or np.std(x) < 0.002:
            raise ValueError("混音异常，请回听分轨")
        rms = np.sqrt(np.mean(x.reshape(-1, 2 * SR // 10) ** 2, axis=1))
        active = np.flatnonzero(rms > 0.0001)
        gap = int(np.diff(active).max() - 1) if len(active) > 1 else 0
        meter = subprocess.run(["ffmpeg", "-hide_banner", "-i", d / "专辑/01.mp3", "-af",
                                "loudnorm=print_format=json", "-f", "null", "-"], stderr=subprocess.PIPE, text=True, check=True).stderr
        measured, _ = json.JSONDecoder().raw_decode(meter[meter.rindex("{"):])
        (d / "check.json").write_text(json.dumps(dict(peak=float(20*np.log10(np.abs(x).max())),gap=gap/10,
            lufs=float(measured["input_i"]), truePeak=float(measured["input_tp"])), allow_nan=False))
    elif i == 6:
        if p.get("albumTitle") is not None and not album:
            raise ValueError("请填写专辑名称")
        if not p["title"].strip() or not p["artist"].strip():
            raise ValueError("请填写歌名和艺名")
        out = d / "专辑"
        out.mkdir()
        for name in ["01.wav", "01.mp3", "01-before.wav", "01-backing.wav"]:
            shutil.copyfile(paths[5] / "专辑" / name, out / name)
        match = paths[3] / "01-guide.match.json"
        if match.exists():
            result = json.loads(match.read_text())
            if result.get("estimated") and p.get("timing") is None:
                (out / "歌词时间说明.txt").write_text("自动对齐失败，LRC 为均匀估时，分享前请人工校准。")
            if p.get("timing") is not None:
                times = [float(x.split()[0]) for x in p["timing"].splitlines() if x.strip()]
                if len(times) != len(lines) or not all(0 <= a < b <= seconds for a,b in zip(times, times[1:]+[seconds])):
                    raise ValueError("每行一个起点，按升序填写，不能超出歌曲时长")
                result["times"] = times
            (d / match.name).write_text(json.dumps(result))
        additions = p.get("albumTracks") or []
        if album and additions:
            if len(additions) > 7:
                raise ValueError("一张专辑最多 8 首")
            sources = [paths[5]]
            for entry in additions:
                folder = Path(entry["folder"])
                if folder in sources or folder == paths[6]:
                    raise ValueError("曲目重复，请检查曲序")
                info = json.loads((folder / "plan.json").read_text())
                item = info["tracks"][0]
                if not item["lyrics"] or item["title"] != entry["title"]:
                    raise ValueError("曲目资料不匹配，请重新选择")
                sources.append(folder)
                item["artist"] = info["artist"]
                plan["tracks"].append(item)
                key = f"{len(sources):02}"
                stamps = []
                for row in (folder / "专辑/01.lrc").read_text().splitlines():
                    minute, sec = row[1:row.index("]")].split(":")
                    stamps.append(60 * int(minute) + float(sec))
                if len(stamps) != len(item["lyrics"]):
                    raise ValueError(item["title"] + " 歌词时间缺失，请先重新打包单曲")
                (d / (key+"-guide.match.json")).write_text(json.dumps(dict(times=stamps)))
            for index, folder in enumerate(sources, 1):
                key = f"{index:02}"
                ff("-i", folder / "专辑/01.wav", "-af", "loudnorm=I=-14:TP=-1.8:LRA=9,aresample=44100",
                   "-c:a", "pcm_s24le", out / (key+".wav"))
                ff("-i", out / (key+".wav"), "-b:a", "256k", out / (key+".mp3"))
            (d / "plan.json").write_text(json.dumps(plan,ensure_ascii=False))
        finish(plan, d, seconds, cover=p.get("coverPath"))


if __name__ == "__main__":
    folder = Path(sys.argv[1]).resolve()
    render(json.loads((folder / "request.json").read_text()), folder)
