![VerseDeck — AI Music Studio](docs/banner.svg)

**English** · [简体中文](README.zh-CN.md) · [Setup and workflow](docs/guide.md) · [Privacy](SECURITY.md)

# VerseDeck

Write and produce Mandarin rap and pop on an Apple silicon Mac. Start with a story or chat, compare takes, record a voice reference, and export a mix with synchronized lyrics. Each step stays editable. You can work without a ChatGPT session.

**1.0.0** · macOS 14+ · Apple silicon · SwiftUI + Python 3.11

![Pop style controls in VerseDeck](docs/studio.png)

## Try it

1. [Download the Apple silicon DMG](https://github.com/gylucio/VerseDeck/releases/download/v1.0.0/VerseDeck-1.0.0-arm64.dmg), open it and drag VerseDeck Community into Applications. To build from source instead, install Xcode Command Line Tools and run

   ```sh
   git clone --branch v1.0.0 https://github.com/gylucio/VerseDeck.git
   cd VerseDeck
   bash Mac/build.sh
   open "dist/VerseDeck Community.app"
   ```

   You can also [download the source ZIP](https://github.com/gylucio/VerseDeck/releases/download/v1.0.0/VerseDeck-1.0.0-source.zip), extract it and double-click **Build.command**. Finder reveals the built app in `dist/`.
2. Choose your interface language in **Artist & models**. Open **Setup & models** and install **Core** first. Have [Homebrew](https://brew.sh/) available or install both uv and FFmpeg yourself. Installation requires network access and several GB of disk space.
3. Choose **Lyrics**, **Music** and **Voice & stems** for a fully local workflow. Music requires Apple developer tools. Model downloads can take a while. To use a cloud music service, install Core and Stems instead and configure a supported provider in **Artist & models**.
4. In Professional mode click **New song**, then **Add fictional chat**. Try “Give the rooftop sunflowers a drum solo.” Pick your preferences, generate lyrics or paste your own, then continue to **Takes**. Start with one short take.

The application is ad-hoc signed and has no Apple notarization. If macOS blocks a downloaded binary, review and build the source. Model weights are downloaded separately.

## Choose a mode

The app starts in **Professional mode**. Select **Quick create** in the sidebar to open **Inspiration mode** for free. Describe your idea or import a chat. Choose a genre, duration and lead or let AI decide. **Create song plan** sends one paid request to DeepSeek Pro. Edit the lyrics and arrangement before **Confirm and create song** requests one Mureka 9.5 track. The app keeps the generated vocal and runs separation, mixing, alignment and export locally. If a local stage fails, fix the setup and use **Resume locally** to reuse the selected take. Lyric or arrangement changes require new music.

**Professional mode** keeps the ten steps for manual control and local models.

Switch between Rap and Pop in the sidebar. A snapshot preserves the original project. Your material and lyrics carry over, while audio needs a new take. Pop adds mood, delivery, range, hook and harmony preferences to the same ten steps.

## What you can do

- Combine up to four style references from 19 rap artists and 57 links or 12 Mandopop artists with track searches. References guide writing and arrangement. Artist voices and recordings are not included.
- Write in Chinese, English or both. Review repeated lines and rhymes locally. Keep the first draft or request a revision.
- Generate locally with ACE-Step or opt into cloud generation. Rework a time range as a separate take.
- Separate stems, keep the original singer or convert the lead using an authorized recording. Review timing, mix levels and lyrics.
- Export FLAC, WAV, MP3, LRC, text and a standalone player. Group up to eight tracks with optional cover art. Publishing is manual.

## Before sharing

The app saves unencrypted project files on this Mac. Cloud actions send selected inputs to the provider and may cost money. Review the [data flow](SECURITY.md) before importing a chat or sharing an export.

[Architecture and model setup](docs/guide.md) · [Contributing](CONTRIBUTING.md)

## License

Original work is licensed under [MIT](LICENSE). The [Seed-VC patch](engine/seed.patch) is separately licensed under [GPL-3.0](engine/LICENSE-GPL-3.0). See [third-party notices](NOTICE.md).
