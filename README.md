# Dotfiles

Personal Omarchy / Arch Linux configuration.

## Contents

- `.bashrc` — Bash configuration with `ANDROID_HOME` and `cmdline-tools` / `platform-tools` in `PATH`.
- `.config/omarchy/plugins/kaaal.phone-webcam/` — Omarchy bar plugin to use an Android phone as a virtual webcam via `scrcpy` + `v4l2loopback` (switch camera, resolution, FPS, zoom, rotation, torch).
- `.config/omarchy/plugins/kaaal.phone-mirror/` — Omarchy bar plugin to mirror and control an Android phone screen via `scrcpy` (turn screen off, stay awake, audio, resolution, always on top).
- `.config/omarchy/shell.json` & `.config/omarchy/shell.toml` — Omarchy shell & bar layout configuration.

## Requirements

```bash
sudo pacman -S scrcpy v4l2loopback-dkms
sudo modprobe v4l2loopback video_nr=10 exclusive_caps=1 card_label="Poco X8 Pro"
```
