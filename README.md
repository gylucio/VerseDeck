![VerseDeck AI Music Studio](docs/banner.svg)

**English** · [简体中文](README.zh-CN.md) · [User guide](docs/guide.md) · [Privacy](SECURITY.md) · [Contributing](CONTRIBUTING.md)

# VerseDeck

Make Mandarin rap and pop on your Mac. Start with a scene, edit the lyrics, then hear the song. If you like the take but the vocal sits too far back, keep the performance and remix it. If a lyric appears too early, change its timestamp and rebuild the export.

**Apple silicon · macOS 14 or later · English and Chinese interface**

Once the models are installed, you can write, generate, separate stems, mix and export offline without an API key.

> [!IMPORTANT]
> **Build this branch for all three Quick create modes.** The [v1.0.0 release](https://github.com/gylucio/VerseDeck/releases/tag/v1.0.0) supports local production in Professional mode. Its Quick create workflow is cloud-only.

## Choose how to make music

| Quick create | Lyrics | Music | Provider charges |
| --- | --- | --- | --- |
| **Local** · default for new songs | Qwen on your Mac | ACE-Step on your Mac | None |
| **Cloud** | DeepSeek Pro | Mureka 9.5 via Tencent Cloud | Lyrics by usage, music per track |
| **Hybrid** | DeepSeek Pro | ACE-Step on your Mac | Lyrics by usage only |

Every mode lets you review the lyrics before generating music. VerseDeck keeps the generated vocal and handles stem separation, lyric alignment, mixing and export on your Mac. If you already have a DeepSeek plan, you can switch to local music on the review screen without paying for another draft.

## Make a 30-second demo

### 1. Build the app

Install Xcode Command Line Tools first. Setup needs internet access and either [Homebrew](https://brew.sh/) or an existing installation of `uv` and `ffmpeg`.

```sh
git clone --branch feature/quick-create-modes --single-branch https://github.com/gylucio/VerseDeck.git
cd VerseDeck
bash Mac/build.sh
open "dist/VerseDeck Community.app"
```

You can also [download this branch](https://github.com/gylucio/VerseDeck/archive/refs/heads/feature/quick-create-modes.zip), unzip it and double-click `Build.command`. Open the app that Finder reveals when the build finishes.

### 2. Install the local models

Open **Setup & models → Local production**. Install **Lyrics**, **Music & repair**, then **Stems & timing**. Each includes Core. You can skip voice conversion to keep the generated singer.

Allow several GB for dependencies and weights. For Cloud or Hybrid, [install only the components you need](docs/guide.md#what-to-install).

### 3. Listen to the chorus

Click **New song → Quick create**. Choose **Local**, **Pop** and `00:30`. Leave the title blank and try this prompt.

> Every evening the pianist upstairs gets stuck on the same bar. Today I taped up the last moving box and heard them play right through it. Write a quiet Mandarin pop song. In the chorus I pick up the broom to bang on the ceiling and end up tapping along instead.

1. Click **Create song plan**. Read the chorus aloud. If the draft gives away the ending, move that line to the end.
2. Click **Confirm and create song**. When the track is ready, click a lyric to jump to that line.
3. Reopen the song in **My music** or download MP3, FLAC, WAV or a ZIP with synced lyrics and an offline player.

**How long does it take?** On one Apple silicon Mac with 16 GB of memory and the models already installed, two local pop tracks took 43 and 51 seconds from confirmation to export. Both targeted 30 seconds. The resulting tracks ran for 39 and 30 seconds. Check duration and lyric timing by ear before a live demo.

## Take control in Professional mode

![Pop style controls in Professional mode](docs/studio.png)

| What you want to change | Where to go |
| --- | --- |
| Try a different delivery on the chorus | Adjust **Style**, then compare versions in **Takes** or regenerate a section with ACE-Step |
| Bring the vocal forward | Raise the lead gain in **Master** and render the mix again |
| Fix a lyric that appears too soon | Edit line starts in **Export** and rebuild the package |
| Find yesterday’s take | Open **History** and look for the time and production step |

Professional mode also supports bilingual lyrics, blends of up to four genres, voice conversion with authorized recordings and albums of up to eight tracks. See the [user guide](docs/guide.md).

## Before you share

VerseDeck stores projects and history unencrypted on your Mac. Remove private details before importing chats. Cloud and Hybrid send the relevant inputs to the selected providers. Check their bills for actual charges. Use material and recordings you have permission to process. Publishing to a music platform is a manual step.

[Privacy](SECURITY.md) · [Recover interrupted work](docs/guide.md#recover-interrupted-work) · [Third-party notices](NOTICE.md)

Original VerseDeck code is available under the [MIT license](LICENSE). The [Seed-VC patch](engine/seed.patch) is licensed separately under [GPL-3.0](engine/LICENSE-GPL-3.0).
