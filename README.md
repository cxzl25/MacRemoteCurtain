# MacRemoteCurtain

[![build](https://github.com/cxzl25/MacRemoteCurtain/actions/workflows/build.yml/badge.svg)](https://github.com/cxzl25/MacRemoteCurtain/actions/workflows/build.yml)

<img src="Resources/AppIcon.png" width="128" align="right" alt="icon">

**English** · [简体中文](README.zh-CN.md)

**RemoteCurtain** is a tiny macOS menu-bar app that blacks out your Mac's **physical** screen while someone is remote-controlling it, so people near the desk can't see what you do. The remote side keeps seeing the desktop normally.

It works on top of the remote tools you already use; it is not a remote-desktop server itself.

- **macOS Screen Sharing / VNC** (standard and High Performance mode)
- **NetEase UU Remote (网易UU远程)**: a pure-black alternative to its built-in privacy screensaver, which shows a logo on the free plan

## Features

- **Auto mode**: blacks out when a remote session is detected; restores 6 s after it ends.
- **Two blackout methods**:
  - **Gamma (default)**: sets every physical display's gamma table to zero. Screen capture reads the frame before gamma is applied, so the remote view is unaffected, whatever capture API the remote tool uses.
  - **Overlay window**: a black full-screen window marked `sharingType = .none`, so capture APIs that honor it (e.g. ScreenCaptureKit) skip it.
- **Hotkey ⌃⌥⌘B**: exits the blackout immediately (pauses until the current remote session ends); press again to resume.
- **Multi-display**, display hot-plug, sleep/wake.
- **f.lux / Night Shift friendly**: f.lux is paused during a gamma blackout (it rewrites gamma every 2 s, which would flicker) and resumed afterwards. Your original color tables are restored when the blackout lifts.
- **No permissions required**: no Screen Recording, no Accessibility.

## Install

1. Download `RemoteCurtain-x.y.z.dmg` from [Releases](https://github.com/cxzl25/MacRemoteCurtain/releases). It is a universal build (Apple Silicon + Intel) for macOS 11 or later.
2. Drag **RemoteCurtain** to Applications.
3. The app is **ad-hoc signed and not notarized** (no paid Apple developer account), so Gatekeeper blocks the first launch. Either right-click the app → **Open**, or run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/RemoteCurtain.app
   ```
4. Optional: turn on **Launch at login** in the menu. It is off by default. Menu-bar apps are not reopened by macOS's "Reopen windows when logging back in", so without this option the app won't come back after a restart. On macOS 13 and later the system shows a "Login item added" notification. The option is available only when the app is in Applications.

Verify the download with the SHA-256 published on the release page:
```bash
shasum -a 256 RemoteCurtain-x.y.z.dmg
```

## Usage

<img src="docs/images/menubar-icons.png" width="600" alt="Menu-bar icon states: idle, blacked out, paused">

The menu bar shows one small curtain icon: open when idle, closed while blacked out, and open with a pause sign when paused by the hotkey. Open the menu or hover over the icon to see which remote session triggered it.

| Menu item | What it does |
|---|---|
| **Mode**: Auto / Black out now / Off | When to black out |
| **Blackout method**: Gamma / Overlay window | Switches immediately |
| **Detect**: VNC / Screen Sharing, UU Remote | Toggle each detector |
| **General**: Launch at login | Off by default. Uses `SMAppService` on macOS 13+, with a LaunchAgent fallback |
| About RemoteCurtain | Shows the version and opens this GitHub page |
| Quit (restore screen) | Restores the screen and quits |

When you're at the Mac and the screen is black, press **⌃⌥⌘B**.

The menu follows your system language (Chinese or English).

## How it works

Both methods rely on one fact: the picture on your display and the picture a remote tool captures go down different paths in macOS. RemoteCurtain changes one path and leaves the other alone.

```
app windows
    │
    ▼
WindowServer compositor (stacks all windows into a frame)
    ├────────► capture: ScreenCaptureKit / Screen Sharing / UU / screenshots
    ▼
framebuffer
    │
    ▼
display pipeline: gamma lookup table  ◄── method 1 zeroes this
    │
    ▼
physical display
```

**Gamma (default).** Before pixels reach the display, the GPU maps every color value through a per-display gamma table. This is the same table f.lux and Night Shift change. RemoteCurtain sets the table to output 0 for every input, so the display shows black. Capture reads the frame *before* the gamma table, which is why screenshots don't pick up f.lux's tint. The remote view is unaffected, whatever capture API the remote tool uses. RemoteCurtain saves the original tables and restores them when it lifts the blackout, and re-applies black within 0.1 s if another app rewrites them. f.lux rewrites them every 2 seconds, which would show the screen for a moment each time, so RemoteCurtain pauses f.lux (`SIGSTOP`) while blacked out and resumes it (`SIGCONT`) afterwards, or on its next launch if it was killed. Other color tools that rewrite gamma periodically may still cause flicker; use the overlay method with those. Changing gamma cannot damage hardware: it is the same as showing a black image.

**Overlay window.** A borderless black window per display, above everything (`CGShieldingWindowLevel() + 1`), click-through, with `sharingType = .none`. The compositor draws it on the display, while capture APIs that honor `sharingType` (such as ScreenCaptureKit) leave it out. UU Remote's own privacy screen works the same way.

| | Gamma | Overlay window |
|---|---|---|
| Where it acts | display pipeline | compositor |
| Remote view stays normal because | capture happens before gamma | capture excludes the window |
| Depends on the remote tool | no | yes, it must honor `sharingType` |
| macOS 12 Screen Sharing | ✅ | ❌ |
| DisplayLink displays | ❌ | ✅ |
| f.lux / Night Shift | both write gamma; f.lux is paused during blackout | no conflict |
| Backlight | stays on | stays on |

In Screen Sharing High Performance mode, macOS streams a virtual display (vendor `aapl`) and takes the physical displays offline. Both methods skip virtual displays, because blacking one out would black out the remote view.

If the app quits, the screen is restored. That holds even if it crashes or is force-killed: when a process exits, macOS reverts its gamma changes and removes its windows. Both were tested with `kill -9` on macOS 26. If the screen ever stays black, relaunch the app and choose Off, or log out and back in.

## How detection works

| Remote tool | Signal | Notes |
|---|---|---|
| Screen Sharing / VNC | An `ESTABLISHED` TCP connection on the local VNC port | The port is looked up in `/etc/services` (`vnc-server` / `rfb`), the same way `com.apple.screensharing` does, so a custom port is picked up automatically; it falls back to 5900. Third-party VNC servers with their own port setting are not detected |
| UU Remote | The host process `UURemoteServer` holds an active `PreventUserIdleDisplaySleep` assertion named `UURemote Disable Display Sleep`, or has ≥ 3 UDP sockets on two consecutive checks | UU 4.51 can use a single UDP socket both during a session and while idle. The generic `Wake Up Display` request can outlast a session and is ignored. These signals are undocumented and may change with UU updates |

State changes are logged to `~/Library/Logs/RemoteCurtain.log` (menu → Open log…), which helps diagnose false detections.

Detection runs every 2 s with `netstat`, `pgrep` and `lsof`. When UU detection is enabled and the host process is running, RemoteCurtain also checks its power assertions via IOKit. If the lookup fails, the UDP rule still applies.

In Screen Sharing **High Performance** mode, macOS streams a virtual display and the physical displays go offline. RemoteCurtain leaves virtual displays alone, because blacking them out would black out the remote view too.

## Limitations

- **Only the picture is hidden.** Local keyboard and mouse still work, and anyone who knows ⌃⌥⌘B can lift the blackout.
- **The backlight stays on** in gamma mode; the screen is black, not off.
- **DisplayLink** and some adapters ignore gamma, so use the overlay method there.
- The **overlay** method depends on the capture side honoring `sharingType = .none`. On macOS 12 Screen Sharing it doesn't, and the remote view goes black. Use gamma instead.
- **Login window**: not active before a user logs in.
- **Testing so far**: macOS 26 (Apple Silicon) with Screen Sharing (standard and High Performance) and UU Remote, where both methods work. macOS 12.7 (Intel) with Screen Sharing, where gamma works and the overlay does not (see above). Other macOS versions and hardware are untested. Bug reports are welcome.

## Build from source

```bash
scripts/build.sh               # native arch, needs Xcode Command Line Tools → build/RemoteCurtain.app
scripts/build.sh --universal   # arm64 + x86_64, needs full Xcode
scripts/package-dmg.sh         # universal .dmg + .sha256 (styled install window, uses Finder via AppleScript)
scripts/package-dmg.sh --native  # same, native arch only, for previewing the dmg window
```

Pushing a `v*` tag builds the universal dmg on GitHub Actions and attaches it to a release.


## License

[MIT](LICENSE)

*UU Remote / 网易UU远程 is a trademark of NetEase. This project is not affiliated with NetEase or Apple.*
