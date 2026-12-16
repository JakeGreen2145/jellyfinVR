# Jellyfin VR

Independent OpenXR client for Jellyfin. Godot 4.6.3 draws a world-anchored theater with a 1920 × 1080 panel. The same app can run in a desktop window. godot-vlc 1.4.1 supplies native playback on all three platforms.

## Run

- Windows x64 — run `JellyfinVR-Setup-x64.exe`. It installs under Local AppData, adds a Start menu shortcut and registers an uninstaller in Installed apps. No administrator access is needed. The installer is unsigned.
- Debian/Ubuntu x64 — run `sudo apt install ./JellyfinVR-amd64.deb` and open Jellyfin VR from the application launcher. A desktop-only launch action is also available. Remove with `sudo apt remove jellyfin-vr`. Other distributions can extract the portable tarball and run `chmod +x JellyfinVR.x86_64 && ./JellyfinVR.x86_64` on glibc 2.35+.
- Android ARM64 — sideload `JellyfinVR-arm64.apk` on an OpenXR headset with developer mode enabled. With a connected authorized device, run `adb install -r dist/JellyfinVR-arm64.apk`. This development APK uses a local debug key. Keep the key in `.tools/editor_data/keystores` for subsequent upgrades. Store submission, vendor certification and release signing are outside this build.

For PC VR start your active OpenXR runtime before opening the app. Use `--xr-mode off` for desktop use. A working Vulkan driver is required.

Enter the complete Jellyfin server address including scheme, port and any base path. On a standalone headset use the server's network address. Sign in with a username and password or approve a Quick Connect code in another client. The app remembers the address, username, device identifier, theme, theater distance and book chapter. Credentials and access tokens stay in memory. VLC receives authenticated playback URLs, so keep diagnostic logs private. Prefer HTTPS. HTTP sends credentials and media without encryption. Use a trusted server, and enter its final URL directly because API redirects are disabled.

## Controls

| Action | Headset | Desktop |
| --- | --- | --- |
| Point and choose | Aim either controller and squeeze trigger | Mouse click |
| Scroll | Thumbstick up/down, shelf arrows | Wheel, shelf arrows |
| Back | B or Y | Escape or Back |
| Play or pause | A or X | Space |
| Seek | Timeline or skip buttons | Timeline or arrow keys |
| Bring a row forward | Grip a cover with the pointing controller and pull 10 cm toward your seat, or choose **Pull closer** | VR only |
| Browse the arc | Stick left/right to page, point and trigger to select, B/Y to close | VR only |
| Inspect chapters | Click the stick or choose **Chapters** | VR only |
| Move the screen | Hold one grip away from a cover and aim | VR only |
| Resize | Hold both grips and move hands apart or together | VR only |
| Recenter and reset size | Tap grip away from covers | VR only |

Select a field in VR to open the keyboard. Choose **Done** before submitting. In Settings choose a Jellyfin theme and Near, Standard or Far. The home screen reads Jellyfin’s saved section order for the signed-in account. Switch off ambient screen light in Settings if you prefer a dark surround.

The shelf stays at the same point in the room as you lean. Select several titles in sequence to compare details without filling the Back history. During playback, the arc shows the current chapter and uses server chapter images when available. A seekable video without chapter data gets evenly spaced timestamps. Only selecting a card changes playback position.

In VR, choose the projection that matches the source (flat, equirectangular 180° or 360°) and packing (2D, side-by-side or top/bottom). The chosen view takes over when controls hide. Squeeze the trigger away from the cards to return to the controls. Projection and packing reset for each new video.

## Media and scope

- Browse server libraries, Continue Watching, Next Up, Continue Listening, recent additions, search, favorites, live channels and recordings. Sort and filter library pages, inspect details, favorite items, and change played status.
- Movies, TV episodes, music videos, home videos, music, audiobooks, playlists and mixed libraries use Jellyfin streams. Direct playback is the default. The **Transcode** action requests H.264/AAC HLS, subject to server policy. Live TV needs a configured tuner and server-side playback support.
- Player controls include seeking, volume steps, playback rate, audio and subtitle cycling, automatic next item, and Jellyfin position updates. Play all and Shuffle queue the current page of up to 36 items. Individual tracks and episodes default to auto-next.
- Photos support previous, next and slideshow. The book reader renders EPUB text in spine order, CBZ images and plain text. Books require download access and have a 128 MiB limit. The reader temporarily stores an archive in app storage and removes it on close. It does not reproduce EPUB layouts, embedded illustrations or DRM. PDF, CBR and other unsupported formats link to Jellyfin Web for download or another reader, which may require separate sign-in.
- No server administration, DVR scheduling, offline library sync or SyncPlay. Media decoding, particularly high-resolution video on Android, depends on the device. The headset build and stereo modes still require hardware validation.

## Build on Windows

From PowerShell in the project directory, run `./setup.ps1` once on a clean checkout, then `./build.ps1`. The prepared workspace already has the tools. Setup downloads checksum-pinned Godot, export templates, godot-vlc, Temurin JDK 17 and Apktool into the workspace. Android requires an installed Android SDK with platform-tools and build-tools at `ANDROID_HOME` or the default local SDK path. The build exports an unsigned Android APK into .tools, adds headset discovery and launch metadata, aligns it and verifies the signed APK. For desktop only use `./build.ps1 -Platforms 'Windows Desktop','Linux'`. Run `./installers.ps1` after export to produce Windows and Debian installers plus checksums. This requires 7-Zip and a default Ubuntu or Debian WSL distribution with dpkg-deb. Run `./package.ps1` for optional portable desktop archives.

The native renderer consumes the generated `upstream.gd` checked into the fork. To refresh it after merging Jellyfin changes, run `npm ci` at the repository root with Node 24, then run `node native/sync-ui.cjs`. Check for drift with `node native/sync-ui.cjs --check`. The generator evaluates the fork’s MUI theme factory, home-section constants, resume mappings, chapter artwork constants and English labels. No JavaScript runtime, browser or separately hosted UI is needed to run the client.

Use `./test.ps1 -FFmpeg 'path/to/ffmpeg.exe'` with Node.js and FFmpeg installed. The fixture binds to 127.0.0.1 on port 18341. It generates video and artwork and exercises browsing, favorites, pause, resume, seeking, playback reporting, audio, text, photos and themes. A separate simulated theater test exercises ray projection, trigger input, typing, pulling a shelf, moving and resizing the screen, parallax, title comparisons, projection switching and chapter seeking. The tests write captures and logs under .tools.

The Windows client was also tested with a separate loopback Jellyfin 10.8.13 instance using generated media. Direct video and HLS played, and the server confirmed favorites, played status and playback stops. Linux was smoke-tested headlessly under Ubuntu WSL. Quick Connect, real tuners, the full range of codecs and actual OpenXR devices were not tested.

See notices/CREDITS.txt and the accompanying license texts for asset and runtime attribution.
