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

The app starts in **Professional mode**. Select **Quick create** in the sidebar to open **Inspiration mode** for free. Describe your idea or import a chat. Choose a genre, duration and lead or let AI decide. **Create song plan** sends one paid request to DeepSeek Pro. Edit the lyrics and arrangement before **Confirm and create song** requests one Mureka 9.5 track. The app keeps the generated vocal and runs separation, mixing, alignment and export locally. If a local stage fails, fix the setup and use **Resume locally** to reuse the selected take. Lyric or arrangement changes require new music.

**Professional mode** keeps the ten steps for manual control and local models.

In Rap or Pop, expand **Lyric preferences** on the source or lyric input screen. The default is **Explore the theme**. Choose **Stay faithful** or **Reframe the story** to keep the plot, or **Free association** for a looser interpretation. Combine expression styles and techniques as needed. Changes apply on the next writing request and leave existing lyrics intact. Drafting uses one request by default.

1. Under **Artist & models**, set a stage name. For optional cloud lyrics choose DeepSeek or OpenAI. For Mureka select Tencent Cloud and provide the corresponding TokenHub key. Enable access with the provider first. Use Save, Unlock and Verify only for the chosen service. A successful key check does not guarantee model access or balance.
2. Add anonymized material. Choose a style or leave it open. The interface language and lyric language are separate. Some creative descriptions, lyric prompts and diagnostics remain in Chinese.
3. Generate once, revise or paste lyrics, and keep section labels on their own lines. Adjust arrangement, then generate and compare takes. Cloud requests may incur charges. Check completed takes before retrying after a timeout.
4. Separate the selected take. Play flagged lines and judge them by ear. Recognition may miss fast or melodic phrases. Keep the original, use the test voice or record 20–25 seconds without backing music. Check the lead before mixing.
5. Render the mix. Edit line starts in seconds in Export. Times must increase and stay within the track. Build a single or add up to seven exported tracks. Listen in Downloads and inspect the ZIP before sharing.

## Mandopop

Switch to Pop before choosing references. Saved styles and presets are separate for each mode. Choose a genre and optional vocal settings in Style. Review the density warning before generating short songs. When recording, speak first and then sing comfortably without music. After conversion, expand Pitch comparison in Master to review sustained pitch differences. This comparison uses RMVPE with the original vocal as a reference, so it cannot judge whether the original matches a score.

## Troubleshooting

- **Missing tools** — Install Homebrew or make uv and FFmpeg available in the standard Homebrew or local bin directory. Install Apple developer tools for Git and compilation. Reopen Setup.
- **Download interrupted** — Check disk space and access to GitHub and Hugging Face, then repair the relevant module. Preserve any work before changing the runtime.
- **Missing voice** — Confirm microphone access in macOS settings. Use a clean, audible sample. Do not mix a silent or badly separated lead.

## Architecture

SwiftUI in `Mac/` saves project versions and orchestrates stages. The signed app bundles the engine scripts and catalog. Setup creates a separate writable Runtime under Application Support. `engine/deck.py` reads a per-take request and calls the local production, alignment and export modules. The local runner uses offline Hugging Face mode. Optional provider requests are handled by `Mac/Cloud.swift`. Installation downloads weights separately. See [privacy](../SECURITY.md).

## Usage and writing checks

DeepSeek Pro is the initial writing default. Existing local or cloud choices are retained. Check the model and masked key before generating. **Artist & models → Usage and costs** lists local generation requests, timestamps, masked keys, model IDs, response status and available usage. The Usage folder in the community app support directory is separate from song exports and contains no lyrics or full keys.

[DeepSeek](https://api-docs.deepseek.com/zh-cn/quick_start/pricing/) estimates span off-peak and peak rates, using all hits and all misses as bounds if cache data is unavailable. [Tencent Cloud](https://cloud.tencent.com/document/product/1823/130055/) estimates use CNY 1 per Mureka 9.5 lyrics-to-song or MiniMax 3.0 track. Rates are a snapshot. Check the provider bill for discounts, rate changes and unconfirmed requests before retrying.

The local rhyme tool flags clichés, dense lines and frequent language switches. History matching ignores punctuation, spacing and case across other titles in the latest 100 versions. It cannot establish originality. Manual transitions take priority. Detailed voice conversion aligns onsets and follows phrase dynamics. Pitch flags are listening aids.

## Genre blend and workspace

Expand Genre blend on the lyrics or arrangement page. Rap and pop have separate catalogs. Pick up to four genres and adjust their relative weights. The header shows normalized percentages. Choose a male, female or automatic lead and one of seven opening options. Chorus first allows you to back up the draft and move an existing tagged chorus to the top. Selecting a structure without a chorus cancels that opening. These controls guide generation. Listen to verify the result.

Describe the sound in your own words. Confirming Refine with AI sends the description and sound preferences to DeepSeek Pro for one metered request. The original is saved and music generation stays manual.

Open Workspace in the upper right to preview recent audio, restore versions, save and append lyric excerpts, import TXT or timestamped LRC files, or save style presets. Reference tracks are for local listening only. Save a recording or import authorized isolated vocals in Voices. You can name and reuse them across projects. Run local conversion manually in Professional mode.

Project files contains Library.json and the Library folder with local audio copies. Removing a library entry keeps the audio for existing projects. To delete a copy permanently, check that older versions no longer need it and remove it in Finder.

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

Start with browsing, cloud music or local production. Install more components later in the environment panel. Preflight prices are estimates. The usage panel shows provider-reported CNY or USD amounts when available, otherwise an estimate or an unconfirmed amount.

- If a music response was saved, keep the same settings and choose **Resume last track** to resume the download or local processing. Temporary download links can expire.
- An uncertain charge blocks an identical submission. Check the provider's bill before unlocking the entry in the usage panel. Unlocking discards recovery data. Resubmission or changing parameters can incur another charge.
