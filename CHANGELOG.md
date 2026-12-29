# Changelog

## 0.9.0

- Talk to the camera with your AI assistant: a local MCP server lets Claude, Cursor and other MCP apps read and change
  settings, take photos and save profiles, e.g. “Give me the best settings for recording a video”. Off by default;
  ⋯ › Connect AI Assistant….
- Kiyo Pro Ultra: real HDR, with a dark and a bright room mode. The old HDR switch is now called Backlight
  Compensation, which is what it sets. 1080p at 60 fps drops to 30 fps with HDR on.
- Kiyo Pro Ultra: MJPEG quality (Performance, Quality or a manual level).
- Lens distortion compensation takes effect right away; no more SAVE and replug. Like HDR and MJPEG quality, it
  restarts the preview, and other apps using the camera must be closed first.
- The firmware version uses Razer's own numbering (e.g. 1.0.6.1), so it can be compared with Razer's updater.
- Choosing an autofocus mode or lighting now shows that the other one is set too: the camera takes both at once.
- The preview's resolution menu is grouped by size and leaves out choppy frame rates below 24 fps.
- Fixed: the preview could start at 1080p 24 fps instead of the selected resolution and frame rate.
- Fixed: sliders with many steps, such as manual focus, showed a grey band of tick marks.
- Kiyo X is now community-tested (#7).

## 0.8.0

- Kiyo X (1532:0E06) support for standard UVC controls; Razer-only settings are hidden, and the "USB 3 for 4K" hint
  is not shown for this 1080p camera. Added from a community-reported descriptor dump (#7).

## 0.7.0

- Kiyo (1532:0E03) support for standard UVC controls; Razer-only settings are hidden, and the "USB 3 for 4K" hint
  is not shown for this 1080p camera. Community-tested (#8).
  The ring light is not controlled: no documented control for it was found.
- Kiyo V2 (1532:0E0B) support for standard UVC controls; Razer-only settings are hidden. Community-tested.
- The USB 2 badge in the bottom bar shows its notice in a tooltip as soon as you hover it (#11).
- README: link to the Windows port, and selector 2 is described as an acknowledgement, not a way to read settings (#6).

## 0.6.0

- Kiyo Pro (1532:0E05) support for standard UVC controls; Razer-only settings are hidden, and the
  "USB 3 for 4K" hint is not shown for this 1080p camera. Community-tested.
- Kiyo V2 X (1532:0E0C) support for standard UVC controls; Razer-only settings are hidden. Community-tested.
- The USB 2 hint only shows for cameras that support USB 3, not for USB 2 cameras such as the Kiyo V2 X.
- Camera list: "Connect your Kiyo" now opens a list of the USB cameras plugged in, with why each can or can't be
  used, and the settings panel shows the same list while disconnected. Unsupported Razer cameras link to a prefilled
  GitHub issue. With several Kiyos plugged in, pick one in the ⋯ menu or the menu bar menu; the preview follows.
- `kiyoctl cameras` lists USB cameras and whether they are supported.

## 0.5.0

- Kiyo Pro Ultra: the ⋯ menu shows the camera's firmware version and links to Razer's firmware updater (Windows
  only). Kiyo Control itself does not update firmware: too risky, a failed flash can brick the camera. `kiyoctl info` prints model, USB link and firmware version.

## 0.4.0

- Kiyo V2 Pro (1532:0E0A) support for standard UVC controls; Razer-only settings are hidden.
  Community-tested; thanks to @samanthahuggan.

## 0.3.0

- Preview resolution and frame rate: click the format next to PREVIEW (up to 4K; the camera only offers
  4K when connected to a USB 3 port, not through a USB 2 hub such as a keyboard's). Like Synapse's setting it only changes this app's preview;
  Zoom, Teams, OBS and others choose their own.
- USB 2 warning next to the resolution picker when the camera is connected through a USB 2 hub, and the
  picker refreshes when you replug the camera (e.g. into a USB 3 port for 4K).
- Update notice: once a day the app asks GitHub for the latest release and shows a banner when a
  newer version is out (Download / Skip This Version). Menu bar: **Check for Updates…** and
  **Check for Updates Automatically**.

## 0.2.0

- HDR setting (On/Off) in the Processing tab, using the camera's backlight compensation. On hardware
  it lifts shadows (darkest quarter 84 → 136) while highlight clipping stays the same (4.8% → 5.0%).
  Replaces the separate "Backlight compensation" switch.

## 0.1.0

First release.

- Standard camera controls: zoom, pan, tilt, focus, auto exposure, white balance, brightness,
  contrast, saturation, sharpness, anti-flicker, backlight compensation.
- Razer settings (verified on hardware): ISO, shutter speed, metering, exposure compensation,
  AF mode (Standard/Face), AF tracking, AF lighting, mirror, 2D/3D noise reduction,
  lens distortion compensation.
- SAVE also stores changed Razer settings in the camera's memory, like Synapse's Save.
- Field of view presets (Wide/Medium/Narrow) and FOV in degrees, based on the zoom.
- Live preview: changes apply immediately, profiles only change when you press Save.
- Revert, Reset All Settings, and automatic backups before every reset or restore.
- Profiles, re-applied when the camera connects and after the Mac wakes.
- Menu bar app with Launch at Login.
- Zoom presets 1–5 per profile, also in the menu bar menu.
- `kiyoctl` command-line tool.
