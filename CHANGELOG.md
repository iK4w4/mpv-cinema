# Changelog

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
