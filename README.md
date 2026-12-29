<p align="center">
  <img src="docs/icon.png" width="128" alt="Kiyo Control icon">
</p>

<h1 align="center">Kiyo Control</h1>

<p align="center">
  Camera settings for the <b>Razer Kiyo Pro Ultra</b>, <b>Kiyo V2 Pro</b>, <b>Kiyo V2</b>, <b>Kiyo V2 X</b>, <b>Kiyo Pro</b>, <b>Kiyo</b> and <b>Kiyo X</b> on macOS — the controls Razer Synapse offers on Windows but not on Mac.
</p>

<p align="center">
  <a href="#install"><b>Install</b></a> ·
  <a href="https://www.paypal.com/donate/?hosted_button_id=CSFVGLP7FFYMU"><img src="https://img.shields.io/badge/Donate-PayPal-00457C?logo=paypal&logoColor=white" alt="Donate with PayPal" align="center"></a>
</p>

> **Unofficial.** Kiyo Control is an independent, community-made project. It is not affiliated with,
> endorsed by, or supported by Razer Inc. See [Disclaimer](#disclaimer).

**On Windows?** See [kiyo-control-windows](https://github.com/koveitan/kiyo-control-windows), a community port
that follows the same design.

<p align="center">
  <img src="docs/kiyo-control.png" width="800" alt="Kiyo Control window with camera settings on the left and a live preview on the right">
</p>

## Features

- Live preview while you adjust; nothing is stored in a profile until you press **Save** (⌘S).
- **Revert** to the last saved settings, **Reset All Settings** to factory defaults.
- Automatic backups: the camera's state is saved when it connects and before every reset or restore
  (`~/Library/Application Support/KiyoControl/backups`, last 20 kept). Restore from the `…` menu.
- **SAVE** also stores the Razer settings in the camera's memory, so they stick without the app, also on other computers.
- Profiles, re-applied when the camera is plugged in and after the Mac wakes from sleep.
- Runs from the menu bar, optionally at login, so profiles apply without opening the window.
- Zoom presets 1–5 per profile, also one click away in the menu bar menu.
- Works while other apps (Zoom, Meet, OBS…) use the camera.
- Preview resolution and frame rate, like Synapse's. 4K needs a USB 3 port; through a USB 2 hub (such as
  a keyboard's) the camera offers up to 1080p. Other apps choose their
  own when they turn the camera on: in OBS under Video Capture Device › Properties › Resolution/FPS Type:
  Custom, in Zoom under Settings › Video › HD.
- Talk to it with your AI assistant: “Give me the best settings for recording a video”. See
  [AI assistants](#ai-assistants).
- Tells you when a new version is out.
- Shows the camera's firmware version in the `…` menu (`kiyoctl info` prints it too). Kiyo Pro Ultra only.
- Camera list: when no Kiyo is connected, the window lists the USB cameras it sees and why it can't use them
  (not responding, a Razer model not supported yet, not a Kiyo). With two Kiyos plugged in, pick one in the `…` menu
  or the menu bar menu.

### Firmware updates: not supported

Kiyo Control does not update the camera's firmware, and won't. Razer's update protocol is undocumented,
and a wrong command or an unplug halfway could brick the camera. Use Razer's own updater, which runs
on Windows only: [Kiyo Pro Ultra firmware updater](https://mysupport.razer.com/app/answers/detail/a_id/9777).

The version the app shows (e.g. `1.0.6.1`) uses the same numbering as Razer's updater. `kiyoctl info` also
prints the version from the USB descriptor (e.g. `8.21`), which is numbered differently.

| Status | Settings |
|---|---|
| Working | Zoom, pan, tilt, auto/manual focus, auto exposure, white balance, brightness, contrast, saturation, sharpness, anti-flicker, backlight compensation |
| Working (Razer commands) | ISO, shutter speed, metering, exposure compensation, AF mode (Standard/Face), AF tracking, AF lighting, mirror, 2D/3D noise reduction, lens distortion compensation, HDR (dark/bright room), MJPEG quality |
| Working (app) | Field of view presets Wide/Medium/Narrow (set the zoom; FOV in degrees is calculated from it) |

HDR, lens distortion compensation and MJPEG quality restart the preview, because the camera only picks them up when
a stream starts. It ignores them while another app is streaming, so close other camera apps before changing them.
With HDR on, 1080p at 60 fps drops to 30 fps.

The **Kiyo V2 Pro** (USB 1532:0E0A) only supports the standard controls, plus shutter speed and gain in manual
exposure. The Razer commands (ISO, metering, mirror, noise reduction, lens correction…) are hidden,
because nobody has documented this camera's extension unit. The app sends nothing to it.

The **Kiyo V2** (USB 1532:0E0B) works the same way: standard controls, plus shutter speed and gain in manual
exposure. Its extension units are not documented, so the Razer commands are hidden and nothing is sent to them.
It supports 4K over USB 3.

The **Kiyo V2 X** (USB 1532:0E0C) works the same way as the V2 Pro: standard controls, plus shutter speed and gain in
manual exposure, and no Razer commands. It is a 1080p USB 2 camera, so the app shows no USB 3 hint for it.

The original **Kiyo Pro** (USB 1532:0E05) works the same way: standard controls, plus shutter speed and gain in
manual exposure. Its extension units differ from the Pro Ultra's and are not documented, so the Razer commands are
hidden and nothing is sent to them. It is a 1080p camera, so the "USB 3 for 4K" hint is not shown.

The original **Kiyo** (USB 1532:0E03) works the same way as the Kiyo Pro: standard controls, plus shutter speed and
gain in manual exposure, and no Razer commands. It is a 1080p USB 2 camera, so no USB 3 hint is shown. Its ring light
is not controlled by the app: no documented control for it was found.

The **Kiyo X** (USB 1532:0E06) works the same way as the V2 X: standard controls, plus shutter speed and gain in
manual exposure, and no Razer commands. It is a 1080p USB 2 camera, so no USB 3 hint is shown.

Support for the V2 Pro, V2, V2 X, Kiyo Pro, Kiyo and Kiyo X was added and tested by owners of those cameras (the
Kiyo V2 and Kiyo Pro on firmware 8.21); the maintainer has only tested the Pro Ultra.

## Install

You need a Mac with macOS 15 (Sequoia) or newer and a Razer Kiyo Pro Ultra, Kiyo V2 Pro, Kiyo V2, Kiyo V2 X, Kiyo Pro, Kiyo or Kiyo X.

### Easiest: one line

1. Open **Terminal** (press ⌘ Space, type *Terminal*, press Return).
2. Paste this line and press Return:

   ```sh
   curl -fsSL https://raw.githubusercontent.com/f0ns/kiyo-control/main/scripts/install.sh | sh
   ```

3. Kiyo Control opens. When it asks for the camera, click **Allow**.

Run the same line again later to update.

### Or: download it yourself

1. **Download.** Go to the [latest release](../../releases/latest) and click **KiyoControl-….zip**
   under *Assets*. It lands in your Downloads folder.
2. **Unzip.** Double-click the zip. You now have **KiyoControl** (the icon with the green ring).
3. **Move it to Applications.** Drag KiyoControl into the **Applications** folder in Finder's sidebar.
4. **Open it the first time.** Double-click KiyoControl in Applications. macOS will say it
   *"cannot verify"* the app, because it's a free app that isn't registered with Apple. That's expected:
   - Click **Done** (not *Move to Trash*).
   - Open  › **System Settings** › **Privacy & Security**.
   - Scroll down to the message about KiyoControl and click **Open Anyway**, then enter your password.
   - Click **Open Anyway** once more in the window that appears.

   You only have to do this once.
5. **Allow the camera.** When asked *"KiyoControl would like to access the camera"*, click **Allow**.
   This is for the live preview.

That's it. Plug in the camera and the settings appear.

### Everyday use

- Change settings and watch the preview. Nothing is kept until you click **SAVE**; **Revert**
  undoes your changes.
- Closing the window keeps KiyoControl running in the **menu bar** (the camera icon at the top of
  the screen), so your settings come back whenever you plug the camera in.
- Want it to start automatically? Click the menu bar icon and turn on **Launch at Login**.
- Settings greyed out? Click the camera status at the bottom left (**Connect your Kiyo**) to see which
  cameras the app found. An unsupported Razer camera has a **Help add it** link that opens a prefilled GitHub issue.
- Made a mess? Click **Reset All Settings**, or the **⋯** button › **Restore Backup**.
- New version out? A banner at the top of the window tells you. The app asks GitHub once a day
  (nothing about you or your camera is sent); turn it off in the menu bar menu under
  **Check for Updates Automatically**.

### Uninstall

Click the menu bar icon › **Quit**, then drag KiyoControl from Applications to the Trash.
To also remove your profiles, delete the folder `~/Library/Application Support/KiyoControl`.

## AI assistants

Kiyo Control has a local [MCP](https://modelcontextprotocol.io) server, so you can ask Claude, Cursor or another
assistant that can run local MCP servers things like
*“Give me the best settings for recording a video”* or *“I look too dark, fix it”*. It reads the settings, takes a
photo, changes what's needed and checks the result. You see the changes live in the app; they are only kept when
you agree to save them.

1. In the app, click **⋯** › **Connect AI Assistant…** and turn on **Allow AI assistants to control
   the camera**.
2. Copy the command for Claude Code, or the configuration for Claude Desktop and other apps, and paste it where the
   window says.
   For Claude Code, with the app in Applications:

   ```sh
   claude mcp add --scope user kiyo -- "/Applications/KiyoControl.app/Contents/MacOS/kiyoctl" mcp
   ```

Photos come with measurements a still picture can't show: moving grain and flicker, over a second of video.
Resolution and frame rate for a recording are chosen in the recording app, not here.

**Privacy.** This is off by default. Nothing listens on the network: the app opens a socket only your macOS user can
use. While it's on, any program you run can take photos through Kiyo Control, and photos an
assistant takes are sent to the company behind it. Turn it off in the same window or the menu bar menu.

## Build

Requires macOS 15+ and Xcode.

```sh
scripts/build-app.sh
open build/KiyoControl.app
```

## Tests

```sh
swift test             # unit tests for KiyoKit (uses a fake camera, no hardware needed)
scripts/smoke.sh 4 25  # launches the app 4x25s with a self-test; fails on any crash (camera plugged in)
scripts/smoke.sh 1 60 KIYO_MODE_CYCLE=1  # switches the preview through every resolution and frame rate
```

`scripts/release.sh` builds a release zip (and signs/notarizes when `DEVELOPER_ID` and
`NOTARY_PROFILE` are set). The icon is drawn in code: `swift scripts/make-icon.swift Resources/AppIcon.icns`.

## Command line

```sh
swift build --product kiyoctl
.build/debug/kiyoctl cameras            # USB cameras and whether they are supported
.build/debug/kiyoctl info               # model, USB link, firmware version
.build/debug/kiyoctl list               # every control with value and range
.build/debug/kiyoctl set zoom 200       # 2.0x
.build/debug/kiyoctl backup
.build/debug/kiyoctl restore <backup.json>
.build/debug/kiyoctl snap frame.jpg      # grab one frame
```

`kiyoctl save-to-camera --yes` stores the current Razer settings in the camera's memory, like
Synapse's Save button (the app's SAVE does this when a Razer setting changed). Standard UVC settings (zoom, brightness…)
are not kept by the camera across a replug; the app re-applies those from your profile.

## How it works

The camera is a standard UVC device. Settings are UVC control requests sent over the USB default pipe
via Apple's IOUSBHost framework, without claiming the device, so other apps keep streaming. `tools/uvc-dump.c` and `tools/uvc-probe.c` are read-only
helpers that list the camera's descriptors and vendor extension unit controls.

Razer-specific features are 8-byte commands sent to extension unit 6
(`23e49ed0-1178-4f31-ae52-d2fb8a8d3b48`, selector 1). Selector 2 only holds an acknowledgement of the last
command, so it cannot be used to read the current settings: Razer settings the app did not set stay unknown. The command
layouts come from USB captures of Synapse documented by the
[cameractrls](https://github.com/soyersoyer/cameractrls/issues/19) project. Thanks!
`scripts/hardware-test.sh` checks them on a real camera by comparing frames before and after each change.
Never send guessed commands to that unit. The app only sends the save-to-camera command when you press SAVE after
changing a Razer setting.

## Support

Kiyo Control is free and open source. If it saves you from booting Windows, you can
[buy me a coffee via PayPal](https://www.paypal.com/donate/?hosted_button_id=CSFVGLP7FFYMU) ☕
(also the **♥ Donate** link in the app).

## Credits

The Razer-specific command layouts were documented by
[cameractrls](https://github.com/soyersoyer/cameractrls) contributors (issue #19) from USB captures.
Kiyo Control uses those facts about the camera's protocol; it contains no code from cameractrls,
Razer Synapse or any other Razer software.

## Disclaimer

- **No warranty, use at your own risk.** This software is provided "as is", without warranty of any
  kind (see [LICENSE](LICENSE)). The authors are not liable for any damage to your camera, computer,
  data or anything else, including from settings saved to the camera.
- **Not affiliated with Razer.** Razer, Kiyo, Kiyo Pro Ultra and Synapse are trademarks or registered
  trademarks of Razer Inc. The names are used only to describe which hardware this software works
  with. This project is not affiliated with, endorsed by, sponsored by, or supported by Razer Inc.
  For official support, use Razer's own software and support channels.
- **Interoperability.** Kiyo Control talks to the camera through the standard USB Video Class
  interface and documented vendor commands, solely to make the camera usable on macOS. It contains
  no Razer firmware, software, code, images or other proprietary material; `scripts/legal-check.sh`
  checks this on every change.
- **Warranty of your device.** Changing camera settings with third-party software might affect
  Razer's support or warranty. Check Razer's terms if that matters to you.

## License

MIT, see [LICENSE](LICENSE).
