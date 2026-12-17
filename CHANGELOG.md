# Changelog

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

- First public release: uosc interface, speech waveform, upscaler profiles on keys, auto-profiles for 4K, anime, HDR and 5.1/7.1 downmix.
