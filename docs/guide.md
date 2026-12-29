# VerseDeck user guide

[简体中文](guide.zh-CN.md) · [Home](../README.md) · [Quick create](#quick-create) · [Professional mode](#professional-mode) · [Troubleshooting](#troubleshooting) · [Recovery](#recover-interrupted-work)

## What to install

Use an Apple silicon Mac running macOS 14 or later. Follow the [installation instructions](../README.md#1-install-the-app) to install 1.0.1 or build from source. The app uses an ad hoc signature and has no Apple notarization. Setup downloads model weights separately.

**Setup & models** determines which components are on your Mac. Choose the generation mode for each new song in the studio.

| Goal | Install in this order | API keys |
| --- | --- | --- |
| Browse, edit or paste lyrics | Skip installation and open the studio | None |
| Local Quick create | Lyrics, Music & repair, Stems & timing | None |
| Hybrid Quick create | Music & repair, Stems & timing | DeepSeek |
| Cloud Quick create | Stems & timing | DeepSeek and Tencent Cloud TokenHub |
| Convert a voice using an authorized recording | Add Voice & stems for Professional mode | None for local processing |

Each component includes Core. Voice & stems also includes Stems & timing. The synthetic test voice needs local music generation as well. Even with cloud music, install Stems & timing so your Mac can finish the track.

Initial setup requires a network connection. Leave room for model caches, two Python environments, WAV stems and version history. **Check again** shows tool paths, installation markers and free space. If you moved or deleted cached models, choose **Repair** even if the component still shows a checkmark.

## Quick create

Select **New song**, then **Quick create**. If a finished song is open, clicking **Quick create** takes you to that song’s results.

| Mode | Create song plan | Confirm and create song |
| --- | --- | --- |
| Local | Qwen writes the lyrics on your Mac | ACE-Step generates music locally |
| Cloud | DeepSeek Pro receives your material and preferences, billed by usage | Mureka 9.5 via Tencent Cloud receives lyrics and arrangement instructions, billed per track |
| Hybrid | DeepSeek Pro receives your material and preferences, billed by usage | ACE-Step generates music locally at no additional charge |

### First session

1. New songs default to Local. Choose **Pop** or **Rap** and try `00:30`. Leave the title blank to get a title with your draft. Try the [sample prompt](../README.md#3-listen-to-the-chorus).
2. Click **Create song plan**. Check the line count, any phrases you wanted to keep and where the chorus lands. If you see an orange density warning, cut repeated lines or increase the duration.
3. Edit a line or two directly on the review screen. **Edit idea** returns to the prompt. Requesting another Cloud or Hybrid plan may incur another charge.
4. Check the engine next to the confirmation button. For an existing DeepSeek plan, choose **Hybrid · Local ACE-Step** to reuse the lyrics. Older cloud drafts keep their cloud setting. Install local music generation before switching.
5. Click **Confirm and create song** once and keep the window open. VerseDeck keeps the generated singer, separates stems, aligns lyrics, mixes and packages the song. Click a lyric to seek, or reopen the result in **My music**.

### Which steps need to run again?

| Change | Where to resume |
| --- | --- |
| Sing different words or change genre, length or arrangement | Generate a new take from the review screen. Cloud music may incur another charge |
| Adjust lead level, compression or ambience | Render again in **Master**, then rebuild the package |
| Edit line timing, title or artist credit | Make changes in **Export** and rebuild the package |
| Recover from a local failure after a take was selected | Keep the settings, repair the component and click **Resume locally** |

## Professional mode

Choose **Back to Pro** to compare takes, regenerate a section or change the singer. The ten steps in the sidebar retain files from each stage. Switching between Rap and Pop saves the old version and carries the material and lyrics over. Generate a new take to hear the change.

In Rap or Pop, expand **Lyric preferences** on the source or lyric input screen. The default is **Explore the theme**. Choose **Stay faithful** or **Reframe the story** to keep the plot, or **Free association** for a looser interpretation. Combine expression styles and techniques as needed. Changes apply on the next writing request and leave existing lyrics intact. Drafting uses one request by default.

1. Under **Artist & models**, set a stage name. For optional cloud lyrics choose DeepSeek or OpenAI. For Mureka select Tencent Cloud and provide the corresponding TokenHub key. Enable access with the provider first. Use Save, Unlock and Verify only for the chosen service. A successful key check does not guarantee model access or balance.
2. Add anonymized material. Choose a style or leave it open. The interface language and lyric language are separate. Some creative descriptions, lyric prompts and diagnostics remain in Chinese.
3. Generate once, revise or paste lyrics, and keep section labels on their own lines. Adjust arrangement, then generate and compare takes. Cloud requests may incur charges. Check completed takes before retrying after a timeout.
4. Separate the selected take. Play flagged lines and judge them by ear. Recognition may miss fast or melodic phrases. Keep the original, use the test voice or record 20–25 seconds without backing music. Check the lead before mixing.
5. Render the mix. Edit line starts in seconds in Export. Times must increase and stay within the track. Build a single or add up to seven exported tracks. Listen in Downloads and inspect the ZIP before sharing.

## Mandopop

Switch to Pop before choosing references. Saved styles and presets are separate for each mode. Choose a genre and optional vocal settings in Style. Review the density warning before generating short songs. When recording, speak first and then sing comfortably without music. After conversion, expand Pitch comparison in Master to review sustained pitch differences. This comparison uses RMVPE with the original vocal as a reference, so it cannot judge whether the original matches a score.

## Troubleshooting

- **Quick create only offers cloud generation.** Check whether you opened the v1.0.0 release. Quit the older app and follow the [README](../README.md) to install and open 1.0.1. A new song should offer Local, Cloud and Hybrid.
- **A 30-second track runs long.** Duration is a target. VerseDeck uses the actual duration when it differs substantially. Check the player before timing a presentation.
- **Lyrics advance too early.** Open **Export → Line timing** and edit the seconds at the start of each line. Rebuild the package and click the lyrics to verify the new positions.
- **Tencent Cloud returns HTTP 402.** Check your TokenHub balance and model access. If the lyrics are ready, switch to Hybrid on the review screen to generate music locally.

- **Missing tools** — Install Homebrew or make uv and FFmpeg available in the standard Homebrew or local bin directory. Install Apple developer tools for Git and compilation. Reopen Setup.
- **Download interrupted** — Check disk space and access to GitHub and Hugging Face, then repair the relevant module. Preserve any work before changing the runtime.
- **Missing voice** — Confirm microphone access in macOS settings. Use a clean, audible sample. Do not mix a silent or badly separated lead.

## Architecture

SwiftUI in `Mac/` saves project versions and orchestrates stages. The signed app bundles the engine scripts and catalog. Setup creates a separate writable Runtime under Application Support. `engine/deck.py` reads a per-take request and calls the local production, alignment and export modules. The local runner uses offline Hugging Face mode. Optional provider requests are handled by `Mac/Cloud.swift`. Installation downloads weights separately. See [privacy](../SECURITY.md).

## Usage and writing checks

Professional mode initially selects DeepSeek Pro for writing. For local lyrics, choose **Local Qwen · free** in **Lyrics**. Existing local or cloud choices are retained. Check the model and masked key before generating. **Artist & models → Usage and costs** lists cloud requests made from this Mac, timestamps, masked keys, model IDs, response status and available usage. The Usage folder in the community app support directory is separate from song exports and contains no lyrics or full keys.

[DeepSeek](https://api-docs.deepseek.com/zh-cn/quick_start/pricing/) estimates span off-peak and peak rates, using all hits and all misses as bounds if cache data is unavailable. [Tencent Cloud](https://cloud.tencent.com/document/product/1823/130055/) estimates use CNY 1 per Mureka 9.5 lyrics-to-song or MiniMax 3.0 track. Rates are a snapshot. Check the provider bill for discounts, rate changes and unconfirmed requests before retrying.

The local rhyme tool flags clichés, dense lines and frequent language switches. History matching ignores punctuation, spacing and case across other titles in the latest 100 versions. It cannot establish originality. Manual transitions take priority. Detailed voice conversion aligns onsets and follows phrase dynamics. Pitch flags are listening aids.

## Genre blend and workspace

The reference catalog links to 57 tracks by 19 rap artists and includes song searches for 12 Mandopop artists. References guide writing, rhythm and instrumentation. The app ships without artist recordings or voice models of those artists.

Expand Genre blend on the lyrics or arrangement page. Rap and pop have separate catalogs. Pick up to four genres and adjust their relative weights. The header shows normalized percentages. Choose a male, female or automatic lead and one of seven opening options. Chorus first allows you to back up the draft and move an existing tagged chorus to the top. Selecting a structure without a chorus cancels that opening. These controls guide generation. Listen to verify the result.

Describe the sound in your own words. Confirming Refine with AI sends the description and sound preferences to DeepSeek Pro for one metered request. The original is saved and music generation stays manual.

Open Workspace in the upper right to preview recent audio, restore versions, save and append lyric excerpts, import TXT or timestamped LRC files, or save style presets. Reference tracks are for local listening only. Save a recording or import authorized isolated vocals in Voices. You can name and reuse them across projects. Run local conversion manually in Professional mode.

Open **Project files** to find `Library.json` and the `Library` folder with local audio copies. Removing a library entry keeps the audio for existing projects. To delete a copy permanently, check that older versions no longer need it and remove it in Finder.

## My music

Open My music in the sidebar to browse local projects. Search by title, artist, album or genre. Filter by rap or pop, then drafts, finished songs or albums. Finished means the current version has playable export files on disk. A record icon stands in for missing artwork.

- Play opens a preview. Click a synced lyric to seek, or switch tracks in a finished album.
- Edit saves your current work before switching. Use the download menu for audio and available ZIP packages.
- Use the ellipsis menu to rename or move a work to Trash. Rebuild exports to update embedded titles. Restore items in Trash at any time. Audio files and old versions remain on disk.
- New projects have distinct IDs. Older named projects are grouped by artist and title, so identically named older works may share a card. Their creation date uses the earliest available version. Return to the studio and open History for individual snapshots.

## Check song details before uploading

Review the title and artist at export. A single uses its title as the album name. Select Album track to enter a different name. New projects have no artwork by default. Tags apply to final masters only. Backing and comparison files are unchanged.

Select Add cover or Replace cover in My music, the export step or Downloads. Choose a local PNG, JPG, HEIC or WebP image, preview it and select Save. Square images work best. VerseDeck stores a local PNG copy with a maximum edge of 3000 pixels. You can remove artwork in the same dialog. Drafts use it on the next export. Finished projects update audio across the album, the offline player and the ZIP while retaining previous versions. Download the updated files again.

Prefer lossless FLAC or MP3 for uploads. WAV files also carry tags, but player support varies. For older exports, select Add song details and artwork from the download menu in My music, review the details and rebuild the package. Existing online copies stay unchanged. Check your public artist credit before uploading. A service may display its own catalog match.

The final MP3 and WAV contain plain and timed ID3 lyrics. FLAC carries timestamped LRC and plain lyrics in its tags. Keep the same-named LRC beside the track for players that support external lyrics. Online services may not display embedded lyrics.

## Recover interrupted work

If a take was selected, try **Resume locally** first. Otherwise, check whether the music service returned a result before you retry. Preflight prices are estimates. The usage panel shows provider-reported CNY or USD amounts when available, otherwise an estimate or an unconfirmed amount.

- If a music response was saved, keep the same settings and choose **Resume last track** to resume the download or local processing. Temporary download links can expire.
- An uncertain charge blocks an identical submission. Check the provider's bill before unlocking the entry in the usage panel. Unlocking discards recovery data. Resubmission or changing parameters can incur another charge.
