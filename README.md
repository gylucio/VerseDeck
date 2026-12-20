![VerseDeck — AI Music Studio](docs/banner.svg)

**English** · [简体中文](README.zh-CN.md) · [Setup and workflow](docs/guide.md) · [Privacy](SECURITY.md)

# VerseDeck

Write and produce Mandarin rap on an Apple silicon Mac. Start with a story or chat, compare takes, record a voice reference, and export a mix with synchronized lyrics. Each step stays editable. You can work without a ChatGPT session.

**0.9.0 preview** · macOS 14+ · Apple silicon · SwiftUI + Python 3.11

![Fictional rooftop garden project in VerseDeck](docs/studio.png)

## Try it

1. Install Xcode Command Line Tools, then clone the source and build the app.

   ```sh
   git clone https://github.com/gylucio/VerseDeck.git
   cd VerseDeck
   bash Mac/build.sh
   open "dist/VerseDeck Community.app"
   ```

   You can also download the source ZIP, extract it and double-click **Build.command**. Finder reveals the built app in `dist/`.
2. Open **Setup & models**. Choose English or Chinese. Install **Core** first. Have [Homebrew](https://brew.sh/) available or install both uv and FFmpeg yourself. Installation requires network access and several GB of disk space.
3. Choose **Lyrics**, **Music** and **Voice & stems** for a fully local workflow. Music requires Apple developer tools. Model downloads can take a while. To use a cloud music service, install Core and Stems instead and configure a supported provider in **Artist & models**.
4. Click **New song**, then **Add fictional chat**. Try “Give the rooftop sunflowers a drum solo.” Pick your preferences, generate lyrics or paste your own, then continue to **Takes**. Start with one short take.

The preview is ad-hoc signed for local testing and has no Apple notarization. If macOS blocks a downloaded binary, review and build the source. No hosted release or model weights are included.

## What you can do

- Combine up to four style references from a catalog of 19 artists and 57 links. References guide writing and arrangement. Artist voices and recordings are not included.
- Write in Chinese, English or both. Review repeated lines and rhymes locally. Keep the first draft or request a revision.
- Generate locally with ACE-Step or opt into cloud generation. Rework a time range as a separate take.
- Separate stems, keep the original singer or convert the lead using an authorized recording. Review timing, mix levels and lyrics.
- Export WAV, MP3, LRC, text and a standalone player. Group up to eight tracks with optional cover art. Publishing is manual.

## Before sharing

The app saves unencrypted project files on this Mac. Cloud actions send selected inputs to the provider and may cost money. Review the [data flow](SECURITY.md) before importing a chat or sharing an export.

[Architecture and model setup](docs/guide.md) · [Contributing](CONTRIBUTING.md)

## License

Original work is licensed under [MIT](LICENSE). The [Seed-VC patch](engine/seed.patch) is separately licensed under [GPL-3.0](engine/LICENSE-GPL-3.0). See [third-party notices](NOTICE.md).
