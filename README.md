<p align="center">
  <img src="https://raw.githubusercontent.com/mpv-player/mpv/master/etc/mpv-icon-8bit-128x128.png" width="120" alt="mpv icon">
</p>

<h1 align="center">mpv-cinema</h1>

<p align="center">
  A clean mpv setup for Windows — movies, series and anime.<br>
  A speech waveform above the timeline, upscalers on keys, and an
  installer that asks what you watch and sets everything up for it.
</p>

<p align="center">
  <a href="https://github.com/iK4w4/mpv-cinema/releases"><img src="https://img.shields.io/github/v/release/iK4w4/mpv-cinema" alt="Release"></a>
  <img src="https://img.shields.io/badge/platform-Windows_10_%2F_11-333" alt="Platform">
  <img src="https://img.shields.io/badge/player-mpv_%C2%B7_uosc-007ec6" alt="Player">
  <img src="https://img.shields.io/badge/license-MIT-333" alt="License">
</p>

<p align="center">
  <a href="https://www.youtube.com/@iK4w4"><img src="https://img.shields.io/badge/YouTube-@iK4w4-FF0000?logo=youtube&logoColor=white" alt="YouTube"></a>
  <a href="https://t.me/iK4w4"><img src="https://img.shields.io/badge/Telegram-@iK4w4-26A5E4?logo=telegram&logoColor=white" alt="Telegram"></a>
  <a href="https://t.me/AskKawaBot"><img src="https://img.shields.io/badge/Telegram_Bot-@AskKawaBot-26A5E4?logo=telegram&logoColor=white" alt="Telegram Bot"></a>
</p>

No shuffle, no loop buttons, no music-player clutter. This is a
video player, set up for watching videos. Fast by default: the
heavy stuff (shaders, interpolation) stays off until you ask
for it with a key.

## Download

Download **INSTALL-MPV-CINEMA.bat** from the
[latest release](https://github.com/iK4w4/mpv-cinema/releases/latest)
and run it. Windows 10 or 11, 64-bit, 32-bit and ARM.

1. Click **Yes** on the admin prompt.
2. Answer 5 short questions — what you watch, PC power, screen,
   sound, subtitles. Pressing **Enter** takes the recommended
   answer every time.
3. When Default Apps opens at the end, pick **mpv** and click
   **Set default**.

That is all. The installer downloads the latest mpv build and
ffmpeg (about 62 MB), checks both by size and SHA-256 hash,
installs everything to `C:\mpv-cinema` with this config in
`portable_config\`, registers mpv for the formats it supports,
and adds Desktop and Start menu shortcuts.

Good to know:

- **Admin rights** are needed to write to `C:\` and register mpv
  for all users. The file is plain text — open it in Notepad and
  read every line before running it, if you like.
- If Windows SmartScreen warns about an unknown file, click
  **More info**, then **Run anyway**. That warning appears for
  any unsigned script downloaded from the internet.
- **Your answers actually change the setup:** Anime prefers
  Japanese audio and frame-step keys; Movies prefers your
  language and evens out dialogue volume; a strong PC upscales
  HD automatically; a weak PC or battery saving switches to
  light scaling and turns the waveform off; an HDR screen gets
  HDR passthrough; a surround system keeps full 5.1/7.1 instead
  of the stereo downmix. Your Windows language is used for
  subtitles automatically.
- **Any graphics card:** NVIDIA, AMD and Intel are detected.
  Gaming laptops use the strong card, battery mode uses the
  weak card.
- **Updating:** run the installer again — your saved answers
  become the defaults, or run it with `/auto` to skip the
  questions entirely. Your old install is moved to a dated
  `C:\mpv-cinema-backup-...` folder and kept, never deleted,
  and your saved playback positions and recent-files list are
  carried over. If anything fails, the old install is put back
  automatically.
- **Removing:** run `C:\mpv-cinema\UNINSTALL-MPV-CINEMA.bat`.
  Backup folders are kept; delete those yourself.

## Features

| | |
|---|---|
| **Speech waveform** | A waveform track above the controls, on the same time axis as the timeline. Cyan is speech, grey is silence. It builds itself when a file opens; jump between speech segments with `Alt+Right` / `Alt+Left`, hide it with `w` |
| **Setup questions** | The installer tunes audio and subtitle language, upscaling, HDR, sound and subtitle size to your answers — and remembers them for updates |
| **Upscalers on keys** | `Ctrl+1` to `Ctrl+4` apply FSRCNNX, FSRCNNX+, FSRCNNX-Anime or Anime4K. Profiles restore cleanly, so nothing leaks into the next file |
| **Auto-profiles** | 4K gets clean downscaling, anime folders get debanding, low-resolution video gets light debanding, HDR tone-maps or passes through, 5.1/7.1 folds down to stereo without losing dialogue |
| **Clean scaling** | EWA Lanczos sharp upscaling, Mitchell downscaling, sigmoid and linear-light scaling for all content by default |
| **uosc interface** | Dark glass look, cyan accent; controls fade out when the cursor goes idle, the waveform stays. OP/ED chapter ranges are coloured on the timeline |
| **Sane defaults** | 50% start volume, position saved on quit, subtitles also found in `subs/` folders, interlaced video deinterlaces automatically, anime signs and karaoke placement left untouched |
| **Dialogue key** | `F1` evens out quiet dialogue and loud effects on any file |

## The waveform

`scripts/wave.lua` decodes the audio of the opened file once,
caches the peaks under `cache/waveforms/`, and draws the track.
It prefers `ffmpeg.exe` next to `mpv.exe`; without it, mpv
encodes the audio itself (slower, first time per file only).
Local files only — streams are not processed. Height, speech
threshold and sample rate live in `script-opts/wave.conf`.

## Keys

| Key | Action |
|---|---|
| `Tab` | Toggle UI |
| `Left` / `Right` | Seek 10 seconds (frame-step in Anime setup) |
| `,` / `.` | Frame step back / forward |
| `d` | Cycle deband |
| `Ctrl+D` | Auto deinterlace detect |
| `g` | Toggle interpolation (smoother pans) |
| `c` | Clear shaders |
| `Ctrl+1` / `Ctrl+2` / `Ctrl+3` / `Ctrl+4` | FSRCNNX / FSRCNNX+ / FSRCNNX-Anime / Anime4K |
| `n` | Cycle denoise shaders (replaces the current shader chain) |
| `h` | Recent files |
| `b` | Open file |
| `Alt+c` | Chapters |
| `F1` | Dialogue loudness normalisation |
| `a` | Toggle audio normalisation |
| `y` / `Y` | Load / select subtitles |
| `v` | Show / hide subtitles |
| `Alt+j` / `Alt+k` | Subtitle size |
| `Z` / `z` | Subtitle delay |
| `w` | Hide / show waveform |
| `Alt+Left` / `Alt+Right` | Previous / next speech segment |
| `/` | Console |
| Mouse click | Pause / play |
| Right-click | Menu |
| Mouse wheel | Seek |
| `Alt+a` / `Alt+z` / `Alt+x` / `Alt+s` | File / Audio / Subtitles / Shaders menus |

## Manual install

You need mpv first. The
[Shinchiro Windows build](https://github.com/shinchiro/mpv-winbuild-cmake)
is a good one; any recent mpv build works.

```text
# Windows, portable install (recommended)
git clone https://github.com/iK4w4/mpv-cinema.git portable_config
# then move portable_config/ next to mpv.exe

# or, per-user install
git clone https://github.com/iK4w4/mpv-cinema.git %APPDATA%\mpv
```

`portable_config/` next to `mpv.exe` wins over `%APPDATA%\mpv\`
if both exist. On Linux/macOS, clone to `~/.config/mpv` instead
— but remove the Windows-only lines in `mpv.conf`
(`gpu-api=d3d11`, `gpu-context=d3d11`, `priority=high`, `snap-window=yes`) first, and set `gpu-api`
to what your system supports.

One warning: do **not** add `scripts/autoload.lua`. It turns one
opened file into a whole-directory playlist. `autoload=no` is
already set in `script-opts/uosc.conf`.

## What's in here

| File | What it does |
|---|---|
| `INSTALL-MPV-CINEMA.bat` | The easy installer, same file as the release download |
| `mpv.conf` | Renderer, scaling, sync, audio and subtitle defaults |
| `profiles.conf` | Upscaler profiles and the auto-profiles |
| `input.conf` | Key bindings and the uosc menu |
| `scripts/wave.lua` | The speech waveform track |
| `scripts/uosc/` | uosc 5.13.0 interface |
| `scripts/thumbfast.lua` | Timeline thumbnails |
| `scripts/memo.lua` | Recent-files menu (`h`) |
| `scripts/autodeint.lua` | Automatic deinterlace detection (`Ctrl+D`) |
| `shaders/` | Only the shaders the profiles actually use |
| `fonts/` | Subtitle and OSD fonts, uosc icons |

## Notes

- uosc's self-update needs its `ziggy-windows.exe` helper, which
  is intentionally not committed — platform binaries do not
  belong in a config repository. Get it from a uosc release if
  you want the in-player update check; everything else works
  without it.
- `cache/` (including saved positions) and `script-opts/memo-history.log`
  are runtime state and are ignored by git (see `.gitignore`).

## Feedback

- **Bugs & ideas** — open an
  [issue](https://github.com/iK4w4/mpv-cinema/issues).
- **Questions** — message [@AskKawaBot](https://t.me/AskKawaBot)
  on Telegram.
- Like it? A ⭐ star helps other people find it.

## Credits

- Interface: [uosc](https://github.com/tomasklaen/uosc) by
  Tomáš Klaen (GPL-3.0).
- Thumbnails: [thumbfast](https://github.com/po5/thumbfast) and
  recent files: [memo](https://github.com/po5/memo), both by po5
  (MPL-2.0).
- Shaders: FSRCNNX and SSIM by igv, Anime4K by bloc97,
  KrigBilateral by Shiandow, nlmeans by an3223 and Clément
  Bœsch.
- Full license details for every bundled piece are in
  [THIRD-PARTY.md](THIRD-PARTY.md) — third-party files keep
  their own licenses.
- Find the author on Telegram (https://t.me/iK4w4) and
  YouTube (https://www.youtube.com/@iK4w4).

## License

MIT — see [LICENSE](LICENSE). Copyright (c) 2026 iK4w4. The MIT
license covers this repository's own files only; bundled
third-party components keep their own licenses (see
[THIRD-PARTY.md](THIRD-PARTY.md)).
