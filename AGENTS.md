# AGENTS.md

Guidance for AI coding agents (and humans) working on this repo.

## What this is

RemoteCurtain is a macOS menu-bar app. It blacks out the Mac's **physical** displays while a remote session is active (Screen Sharing / VNC, UU Remote), and the remote view stays normal. The repo has plain Swift files compiled with `swiftc`. There is no Xcode project, no SwiftPM package, and no third-party dependencies.

## Layout

| Path | Purpose |
|---|---|
| `Sources/main.swift` | Config, detection, blackout, menu, hotkey. The only app source with top-level code |
| `Sources/UUDetection.swift` | UU assertion matching and session detection. Tested independently in `Tests/main.swift` |
| `Sources/LoginItem.swift` | Launch at login: `SMAppService.mainApp` (macOS 13+), LaunchAgent fallback. Off by default, never prompted |
| `Sources/Glyph.swift` | `curtainGlyph(state:)`, the menu-bar icon. `scripts/menubar-preview` uses it too |
| `Resources/Info.plist` | Bundle metadata. `__VERSION__` is replaced at build time |
| `Resources/AppIcon.icns`, `AppIcon.png` | App icon, generated (see below) |
| `scripts/build.sh` | Builds `build/RemoteCurtain.app` (`--universal` needs full Xcode) |
| `scripts/package-dmg.sh` | Universal build, then dmg and `.sha256` |
| `scripts/release-notes.sh <ver>` | Prints the release notes for a version from CHANGELOG |
| `scripts/bump.sh <ver>` | Turns `[Unreleased]` into a version, commits and tags. It does not push |
| `scripts/make-icon.swift` | Regenerates the app icon |
| `scripts/dmg-background/main.swift` | Regenerates `Resources/dmg-background.tiff` (1x + 2x). Icon coordinates must match `package-dmg.sh` |
| `scripts/menubar-preview/main.swift` | Regenerates `docs/images/menubar-icons.png` |
| `.github/workflows/` | `build.yml` builds on push/PR to main. `release.yml` builds the dmg and the GitHub release on a `v*` tag |

## Commands

```bash
scripts/build.sh                                   # native-arch build
pkill RemoteCurtain; open build/RemoteCurtain.app  # restart the running app after a rebuild
swift scripts/make-icon.swift                      # after changing the icon drawing
xcrun swiftc Sources/Glyph.swift scripts/menubar-preview/main.swift -o build/preview && build/preview   # after changing Glyph.swift
```

The local machine may only have Command Line Tools. Then `--universal` fails on x86_64, and CI (full Xcode) is the source of truth for universal builds.

## Design constraints (don't break these)

- **No permissions.** Don't add anything that needs Screen Recording or Accessibility unless it is opt-in and clearly gated.
- **Gamma is the default method.** It works whatever capture API the remote tool uses. The overlay method relies on capture honoring `sharingType = .none`, and macOS 12 Screen Sharing does not.
- **Skip virtual displays** (`CGDisplayVendorNumber == 'aapl'` / `0x6161706C`). Screen Sharing High Performance mode streams one, and blacking it out blacks out the remote view. Mirrored displays *are* included, because each display has its own gamma.
- **Never hammer gamma.** If a display reads back non-zero after a write, it is marked unsupported and skipped. Rewriting gamma every 0.1 s on a virtual display caused cursor misalignment in VNC.
- **Gamma is per-process**: macOS reverts a process's gamma changes when it exits, even on `kill -9`. This was tested on macOS 26 and restored within 0.2 s, Overlay windows are destroyed with their process too (also tested). A crash can't leave the screen black with either method.
- **Restore the user's gamma.** Save each display's table before zeroing it and write it back afterwards, so f.lux / Night Shift keep their tint. Fall back to `CGDisplayRestoreColorSyncSettings()`.
- **f.lux rewrites gamma every 2 s** (measured), which makes a gamma blackout flicker. `Flux.pause()` sends `SIGSTOP` to `org.herf.Flux` during a gamma blackout, and `Flux.resume()` sends `SIGCONT` afterwards. The paused pids are stored in defaults (`fluxStopped`) and resumed at launch, so a killed RemoteCurtain can't leave f.lux frozen past its next start. Restore gamma *before* resuming f.lux.
- **VNC port** comes from `/etc/services` via `getservbyname("vnc-server" | "rfb")`, which is how `com.apple.screensharing` gets it. Don't hard-code 5900.
- **UU detection** checks the host PIDs from `UURemote.app/Contents/Helpers/UURemoteServer`. Only the server's active `PreventUserIdleDisplaySleep` assertion named `UURemote Disable Display Sleep` counts. Ignore `Wake Up Display`, which can linger after disconnect. Keep ≥ 3 UDP sockets on 2 consecutive checks as an independent fallback. UU 4.51 can have 1 UDP socket both idle and in session. TCP can drop to 1 during a session. Earlier measurements saw 5–305 UDP sockets during sessions. A `nettop` traffic check took 13–30 s per call, too slow for the 2 s tick. These signals are undocumented, so keep detection easy to switch off.
- **Log** state changes (not every tick) to `~/Library/Logs/RemoteCurtain.log` with the counts that drove the decision.
- **Hotkey** ⌃⌥⌘B uses Carbon `RegisterEventHotKey`, which needs no Accessibility permission.
- **Every user-facing string uses `L("中文", "English")`.** The menu follows the system language.
- Minimum macOS 11 (arm64) and 10.15 (x86_64). Always pass `-target` to `swiftc`. Its default deployment target is the host OS.

## Pitfalls already hit

- In an `NSObject` subclass, a global named `method` shadows the ObjC `method(for:)`. That is why it's called `blackMethod`.
- With more than one Swift file, top-level statements are only allowed in a file named `main.swift`.
- In zsh scripts, `print "---"` is parsed as options. Use `print -r -- "---"`.
- dmg window: the Finder AppleScript step can drop a `.VolumeIcon.icns` copied in beforehand, so the script re-adds it afterwards. `SetFile -a V` alone doesn't hide `.background` when the user shows hidden files, so hidden items are also positioned below the visible area.
- Menu-bar (`LSUIElement`) apps are not restored by "Reopen windows when logging back in". Coming back after a restart needs the login item.

## Changes and releases

1. Add a line under `## [Unreleased]` in `CHANGELOG.md` for every user-visible change (Keep a Changelog: Added / Changed / Fixed).
2. If the change affects behavior or limitations, update **both** `README.md` and `README.zh-CN.md`.
3. Release: `scripts/bump.sh x.y.z`, then `git push origin main vx.y.z`. CI builds the universal dmg, and the release notes come from CHANGELOG.

## Testing

Run the UU detection tests without launching the app (use `x86_64-apple-macos10.15` on Intel):

```bash
mkdir -p build
xcrun swiftc -target arm64-apple-macos11 Sources/UUDetection.swift Tests/main.swift -o build/test-uu
build/test-uu
```

Manual checks:
- Detection without blacking out the screen: `netstat -an -p tcp | grep ESTABLISHED` (VNC port), and `lsof -nP -a -p $(pgrep -f UURemote.app/Contents/Helpers/UURemoteServer) -i UDP`.
- Blackout itself: connect from another device and check that the remote view is normal and the local screen is black. Running a blackout locally blinds whoever is at the machine. ⌃⌥⌘B exits.
- Tested so far: macOS 26 (Apple Silicon) with Screen Sharing (standard and High Performance) and UU, and macOS 12.7 (Intel) with Screen Sharing (gamma only).
