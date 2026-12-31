# Changelog

## What's different since 0.2.4

### Changed

- **Waveform cache** — stronger cache keys, so old peaks are rebuilt once per file on first play.

### Fixed

- **External audio waveform** — the waveform now decodes the selected external audio file itself (the exact stream, also in the mpv fallback), its cache follows that file's size and date so swapping it rebuilds the peaks, short or long external tracks are accepted, and switching audio tracks never leaves the old track's waveform on screen.
- **Waveform** — fractional options in `script-opts/wave.conf` no longer break decoding, the auto-show timer no longer overrides hiding it, `Alt+LEFT` lands on the talk you just passed, cache and image writes are checked, and two mpv windows no longer share temp files.
- **Autodeint** — an interrupted or undecided detection now removes its filters and restores the deinterlace setting instead of leaving pullup or deinterlace off, a verdict applies to that file only, and pressing `ctrl+d` again cannot save the verdict as the original setting.
- **Recent files** — magnet-style entries open again, in-memory history reads full paths instead of truncated ones, and pruning the history file can no longer lose it on a crash or failed write.
- **Delete file** — deleting from the uosc menu now removes exactly the named file, including names with `%VAR%`-style text or a curly apostrophe, to the Recycle Bin or permanently.
- **Installer** — a partial copy now fails and rolls back instead of installing half a setup, a failed choices patch or file write installs nothing and leaves the old install untouched, carried-over positions and recent files warn by name if they cannot move, a declined admin prompt exits with an error in the installer and uninstaller, temp paths with brackets in the username work, the downloaded 7-Zip tool is always fresh and checked as a real Windows program before it runs, and failed shortcuts warn instead of staying silent.
- **Auto-profiles** — audio-only and idle states no longer error in the 4K, Low-Res, Anime and Auto-Upscale profile conditions.
- **uosc menus and controls** — external tracks without a title no longer crash the track menu, a failed stream-quality reload no longer seeks the next file, shuffle cannot pick from an empty pool, controls cannot get negative widths, and chapters like Metropolis or Red Lights are no longer coloured as opening or ending.

## What's different since 0.2.3

### Added

- **Denoise key `n`** — cycles off → HQ → Light, and the active upscaler stays on; shaders picked in `script-opts/denoise.conf`.
- **First-run welcome** — the essential keys, once, on the first file played; `F2` shows it again, `enabled=no` in `script-opts/welcome.conf` turns the automatic show off.
- **High-contrast subtitles** — `Alt+o` puts a dark box behind plain subtitles and stays on across files; press again to take it away.
- **Reset Video key `C`** — one key restores the balanced picture for the current file.
- **Audio-delay keys `x` / `X`** — ±0.1 s lip-sync, matching `z` / `Z` for subtitles.
- **Stats overlay** — `i` shows it, `I` toggles it; frame timings on page 2, `script-opts/stats.conf` to tune it.
- **Installer choices, by hand** — commented block at the end of `mpv.conf`: HDR screen, TV viewing, big subtitles, surround sound, for manual installs.
- **Auto-Upscale profile** — commented-out opt-in block in `profiles.conf`, for manual installs on strong PCs.
- **Troubleshooting** — new README section: wrong config folder, stutter, no waveform, missing subtitles, quiet dialogue, screenshots, welcome, crash log.

### Changed

- **Screenshots** — now land in `screenshots/` inside the config folder, not next to the video.
- **OSD messages** — stay 2.5 s; the title bar stays 2.5 s too; `d` / `g` / `a` confirm on screen, upscaler keys say "Profile: ...", `F1` says "Dialogue boost: ON/OFF".
- **Memo history** — capped at 500 entries, pruned on launch; `max_history_entries` in `script-opts/memo.conf`.
- **Thumbnailer** — stays warm 120 s between timeline hovers, so the first thumbnail no longer waits on a cold start.
- **Crash log** — `mpv.log` is now written by default, holding the last run only.
- **Autodeint** — detection time is a real option now, `detect_seconds` in `script-opts/autodeint.conf` (default 4 s, clamped 1–30 s).

### Fixed

- **Installer** — dead branch removed; weak-PC choice now also turns off the extra scaling passes; config zips are checked for paths escaping the install folder.
- **Waveform** — builds even when the audio track ends well before the video, with silence bars past the audio instead of a stretched waveform; draws up to 6.5x faster on long movies, same picture.
- **Autodeint** — no longer errors if detection is interrupted mid-way; it just leaves the video progressive.
- **Delete file** — uosc delete now sends the file to the Recycle Bin instead of deleting it outright.
- **Welcome marker** — the shown-once marker now lands in the config folder, so the welcome really shows only once; `F2` works even with `enabled=no`.
- **Denoise chain** — `n` reads and writes the shader chain as a list, so shader paths are never split apart or mangled.
- **Memo history cap** — a non-numeric or fractional `max_history_entries` no longer breaks the launch-time prune.
- **Installer checks** — the config download and the installed copy are now checked for the denoise, subtitle-contrast, welcome, stats and nlmeans files too, and zip entries with `..` hidden by trailing dots or spaces, or any colon, are rejected.

## What's different since 0.2.2

### Fixed

- **Weak PC install** — the weak or battery-saving answer no longer fails the install; it always rolled back before.
- **Waveform** — the speech waveform script loads again; it crashed on startup before, so `w` and the speech jumps did nothing.
- **Waveform track** — it now follows the selected audio track, aligns on maximised and scaled displays, and redraws cleanly on resize.
- **Dialogue key `F1`** — toggles cleanly with 5.1/7.1 files too, and the stereo downmix no longer leaks into the next file.
- **Installer safety** — system tools are called by full path, saved answers are validated, and a declined admin prompt says so instead of closing silently.
- **Installer log** — a failed run can no longer show a previous run's log, choices or uninstaller as its own.
- **Graphics card pick** — NVIDIA and Radeon RX win over integrated Arc graphics, and an empty card name can no longer borrow the previous card's name.
- **Downloads** — stalled connections time out, a stale release list is never reused, and assets without a published hash fall back to the pinned release.
- **Credits** — shader licenses and authors corrected to match the bundled files.
- **README keys** — every key written exactly as bound, `W` listed beside `w` for the waveform.

## 0.2.2

### Fixed

- **Graphics card pick** — the exact card name is written now, so Intel and AMD cards match too, not only NVIDIA.
- **Proxy downloads** — timeouts on the proxy routes as well, nothing can hang forever.
- **Installer warnings** — an old failure marker can no longer cause a false warning on a good run.
- **Uninstaller** — admin prompt cannot loop, same guard as the installer.
- **Dialogue key `F1`** — same loudness settings as the installer choice, so it toggles it off instead of stacking a second one.
- **README** — menu keys labelled correctly; Linux note lists every Windows-only line.

## 0.2.1

### Fixed

- **Surround choice** — 5.1/7.1 now really stays surround; the stereo downmix no longer runs.
- **Dialogue-first** — loudness evening now works on stereo files too, not only 5.1.
- **Weak-PC choice** — auto-profiles no longer turn debanding and HDR peak computing back on.
- **Interpolation key `g`** — it switches the sync mode with it, so it actually works.
- **Installer freshness** — the config and 7-Zip tool are downloaded fresh every run; no stale or pre-planted files are reused.
- **Installer safety** — download timeouts, hash check fails closed, admin prompt cannot loop, backup and rollback cannot nest folders, patch failures are reported instead of hidden.
- **Graphics card pick** — full card name is used, and Intel Arc is never picked as the weak card.
- **Subtitle languages** — 3-letter track codes (fas, chi, por and more) match now.
- **Docs** — key names in the README match the real bindings; credits list completed.

## 0.2.0

### Added

- **Easy installer** — run `INSTALL-MPV-CINEMA.bat`, click Yes, pick mpv in Default Apps. Done.
- **5 setup questions** — what you watch, PC power, screen, sound, subtitles. Enter = recommended.
- **Smart setup** — your language for subtitles, anime or movie defaults, auto-upscale on strong PCs, light mode on weak PCs, HDR passthrough, surround or dialogue-first sound.
- **All Windows types** — 64-bit, 32-bit and ARM detected automatically.
- **Uninstaller** — inside `C:\mpv-cinema`.

### Changed

- **General config** — works on any PC now, not tuned to one machine.
- **Clean scaling** for all content; Left/Right seek, frame-step on `,` and `.`
- **HDR uncapped** — SDR screens tone-map, HDR screens pass through.
- **Subtitles** also found in `subs/` folders; interlaced video deinterlaces automatically.
- **Updating** — just run the installer again. Old install kept as a dated backup, positions and recent files carried over.

### Fixed

- **Surround sound** no longer folded down to stereo when Surround is picked.
- **Hybrid laptops** use the strong graphics card normally, the weak card in battery mode.

## 0.1

### Added

- Public release: uosc interface, speech waveform, upscaler profiles on keys, auto-profiles for 4K, anime, HDR and 5.1/7.1 downmix.
