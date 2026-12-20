# Setup and workflow

[中文版](guide.zh-CN.md) · [Home](../README.md)

## Choose a route

| Goal | Install in Setup | Also needed |
| --- | --- | --- |
| Explore or paste lyrics | Nothing | Skip setup |
| Write locally | Lyrics | Core is included |
| Generate locally or replace a section | Music | Xcode Command Line Tools, model downloads |
| Cloud song with original vocal | Core + Stems | Enabled music provider, billing |
| Use your own voice | Voice & stems | Authorized recording |
| Synthetic test voice | Music + Voice & stems | No personal recording |

Use a native Apple silicon session. Keep a generous disk margin for the model caches, two Python environments, WAV stems and history. The first install can take several minutes. Use **Check again** to inspect tool paths, installed markers and free space. **Repair** reruns installation and reuses cached assets. A checkmark records completed installation, not a guarantee every cached checkpoint is intact.

## Make a track

1. Under **Artist & models**, set a stage name. For optional cloud lyrics choose DeepSeek or OpenAI. For Mureka select Tencent Cloud and provide the corresponding TokenHub key. Enable access with the provider first. Use Save, Unlock and Verify only for the chosen service. A successful key check does not guarantee model access or balance.
2. Add anonymized material. Choose a style or leave it open. The interface language and lyric language are separate. Some creative descriptions, lyric prompts and diagnostics remain in Chinese.
3. Generate once, revise or paste lyrics, and keep section labels on their own lines. Adjust arrangement, then generate and compare takes. Cloud requests may incur charges. Check completed takes before retrying after a timeout.
4. Separate the selected take. Play flagged lines and judge them by ear. Recognition may miss fast or melodic phrases. Keep the original, use the test voice or record 20–25 seconds without backing music. Check the lead before mixing.
5. Render the mix. Edit line starts in seconds in Export. Times must increase and stay within the track. Build a single or add up to seven exported tracks. Listen in Downloads and inspect the ZIP before sharing.

## Troubleshooting

- **Missing tools** — Install Homebrew or make uv and FFmpeg available in the standard Homebrew or local bin directory. Install Apple developer tools for Git and compilation. Reopen Setup.
- **Download interrupted** — Check disk space and access to GitHub and Hugging Face, then repair the relevant module. Preserve any work before changing the runtime.
- **Missing voice** — Confirm microphone access in macOS settings. Use a clean, audible sample. Do not mix a silent or badly separated lead.

## Architecture

SwiftUI in `Mac/` saves project versions and orchestrates stages. The signed app bundles the engine scripts and catalog. Setup creates a separate writable Runtime under Application Support. `engine/deck.py` reads a per-take request and calls the local production, alignment and export modules. The local runner uses offline Hugging Face mode. Optional provider requests are handled by `Mac/Cloud.swift`. Installation downloads weights separately. See [privacy](../SECURITY.md).
