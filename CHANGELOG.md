# Changelog

## 0.2.0

### Added

- Easy installer for Windows: download `INSTALL-MPV-CINEMA.bat`,
  run it, answer 5 short questions, then pick mpv in Default
  Apps. It fetches the latest mpv build and ffmpeg, checks both
  by size and SHA-256 hash, installs everything to
  `C:\mpv-cinema`, registers mpv, and adds shortcuts.
- 64-bit, 32-bit and ARM Windows are detected automatically.
- Setup questions for what you watch, PC power, screen, sound
  and subtitles. Answers are saved for updates; `/auto` skips
  the questions.
- An uninstaller inside `C:\mpv-cinema`.

### Changed

- Config is general now, not tuned to one PC: no NVIDIA-only
  line, no Japanese-first audio by default, clean scaling for
  all content, Left/Right seek, subtitles also found in
  `subs/` folders, interlaced video deinterlaces automatically.
- HDR has no forced brightness cap: SDR screens tone-map, HDR
  screens pass through.
- Low-resolution video gets light debanding automatically.
- README leads with the easy install; the manual install is
  still there below it.

### Fixed

- Surround systems no longer get folded down to stereo when
  Surround is picked in the installer.
- Hybrid laptops use the strong graphics card in normal mode
  and the weak card in battery mode.

## 0.1

### Added

- First public release: uosc interface, speech waveform,
  upscaler profiles on keys, auto-profiles for 4K, anime, HDR
  and 5.1/7.1 downmix.
