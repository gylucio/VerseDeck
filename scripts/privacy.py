"""Public-source gate. Only reviewed relative paths can enter the source archive."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
FILES = set("""
.gitignore .github/workflows/ci.yml Build.command CONTRIBUTING.md LICENSE NOTICE.md README.md
README.zh-CN.md SECURITY.md docs/guide.md docs/guide.zh-CN.md docs/banner.svg docs/studio.png docs/studio.zh-CN.png
Mac/Artists.json Mac/Cloud.swift Mac/Deck.swift Mac/Delivery.swift Mac/Direction.swift
Mac/English.json Mac/Setup.swift Mac/Studio.swift Mac/build.sh
engine/LICENSE-GPL-3.0 engine/ace.py engine/align.py engine/build_ace.sh engine/deck.py engine/fetch_models.py
engine/produce.py engine/seed.patch engine/setup.sh engine/story.txt engine/venv.lock engine/voice.lock
scripts/Icon.swift scripts/package.sh scripts/privacy.py tests/smoke.py
""".split())
RULES = {
    "home or temporary path": rb'/(?:Users|home|private/var/folders|var/folders)/[^/\s]+/',
    "API credential": rb'(?i)(?<![A-Za-z0-9])(?:sk-|gh[pousr]_|github_pat_|AKIA|AKID|xox[baprs]-)[A-Za-z0-9_-]{16,}',
    "secret literal": rb"""(?i)(?:password|api[_-]?key|access[_-]?token|secret)\s*[:=]\s*["'][^"'\n]{8,}["']""",
    "private key": rb'-----BEGIN (?:[A-Z]+ )?PRIVATE KEY-----',
    "email": rb'[\w.+-]{1,64}@[\w.-]{1,190}\.[a-zA-Z]{2,}',
    "personal identifier": rb'(?<![\w.])1[3-9]\d{9}(?![\w.])',
    "PNG metadata": rb'(?:iTXt|tEXt|zTXt|eXIf|caBX)',
}


def check(name, data):
    if data.startswith(b'\x89PNG'):
        offset = 8
        while offset + 12 <= len(data):
            if re.fullmatch(RULES["PNG metadata"], data[offset+4:offset+8]):
                raise ValueError(f"{name}: PNG metadata")
            offset += int.from_bytes(data[offset:offset+4], "big") + 12
    for kind, pattern in RULES.items():
        if kind != "PNG metadata" and re.search(pattern, data):
            raise ValueError(f"{name}: {kind}")
    terms = os.environ.get("VERSEDECK_PRIVATE_TERMS", "").splitlines()
    for term in terms:
        if term and any(term.lower().encode(enc) in data.lower() for enc in ("utf-8", "utf-16le")):
            raise ValueError(f"{name}: private term")


def sources():
    if (ROOT / ".git").exists():
        listed = subprocess.check_output(
            ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=ROOT)
        extra = set(listed.decode().strip("\0").split("\0")) - FILES
        if extra:
            raise ValueError(f"Unexpected Git files: {len(extra)}")
    content = {}
    for name in sorted(FILES):
        path = ROOT / name
        if path.resolve() != path or not path.is_file():
            raise ValueError(f"Missing or linked file: {name}")
        data = path.read_bytes()
        if len(data) > 2_000_000:
            raise ValueError(f"Oversized file: {name}")
        check(name, data)
        if (ROOT / ".git").exists():
            staged = subprocess.run(["git", "show", ":" + name], cwd=ROOT, capture_output=True)
            if staged.returncode == 0:
                check(name, staged.stdout)
        content[name] = data
    return content


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--archive", action="store_true")
    parser.add_argument("--app", action="store_true")
    args = parser.parse_args()
    content = sources()
    print(f"Checked {len(content)} reviewed source files")
    if args.app:
        app = ROOT / "dist/VerseDeck Community.app"
        if not (app / "Contents/MacOS/VerseDeck").is_file():
            raise ValueError("Build first")
        for item in app.rglob("*"):
            if item.is_symlink():
                raise ValueError("Unexpected app symlink")
            if item.is_file():
                check(item.name, item.read_bytes())
        print("App scan passed")
    if args.archive:
        (ROOT / "dist").mkdir(exist_ok=True)
        with zipfile.ZipFile(ROOT / "dist/VerseDeck-1.0.0-source.zip", "w") as archive:
            for name, data in content.items():
                entry = zipfile.ZipInfo("VerseDeck/" + name)
                entry.external_attr = (0o100755 if name.endswith((".sh", ".command")) else 0o100644) << 16
                archive.writestr(entry, data, compress_type=zipfile.ZIP_DEFLATED)


if __name__ == "__main__":
    main()
