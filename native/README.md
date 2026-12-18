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

Point at a shelf and push the stick sideways to scroll through its titles. Up and down scroll the page. When the controls are hidden, the first trigger press shows them without activating the button beneath it. B/Y closes Studio before leaving playback.

Select a field in VR to open the keyboard. Choose **Done** before submitting. In Settings choose a Jellyfin theme and Near, Standard or Far. The home screen reads Jellyfin’s saved section order for the signed-in account. Switch off ambient screen light in Settings if you prefer a dark surround.

The shelf stays at the same point in the room as you lean. Select several titles in sequence to compare details without filling the Back history. During playback, the arc shows the current chapter and uses server chapter images when available. A seekable video without chapter data gets evenly spaced timestamps. Only selecting a card changes playback position.

In VR, open **Picture** and choose the projection that matches the source (flat, equirectangular 180° or 360°) and packing (2D, side-by-side or top/bottom). The chosen view takes over when controls hide. Squeeze the trigger away from the cards to return to the controls. Projection and packing reset for each new video.

## Offline media and downloads

Choose **Offline media** before signing in, or open it in Settings. **Local files** browses one folder at a time. Enter a directory and choose Open, use Up to reach other folders, or use Browse in the desktop app. On Android use Allow media and grant access to the media types you want to play. Android storage restrictions still apply. On-device playback uses filesystem paths. Cloud providers and content URIs are unsupported.

Downloads and Local files share themed shelves. Continue Playing shows partially watched or listened-to files. Open a card to resume, or use **Pull closer** to browse the shelf in the room. Choose **Manage** on Downloads and select a card to confirm removal. This action is unavailable for local source files.

New downloads request a JPEG from the server to keep alongside the media. Existing videos without artwork get a preview frame from the bundled VLC decoder. For local files, place an image with the same base name as the media file, optionally ending in `-poster`, in the same directory. Music also supports embedded covers where available and `cover`, `folder` or `AlbumArt` artwork. Supported sidecar formats are JPG, JPEG, PNG and WebP. Files without usable artwork have a title card.

- Play local video, music and audiobooks with the native player. Open JPEG, PNG and WebP photos, or read EPUB, CBZ and text files using the existing reader. Select a photo to launch the VR gallery. Local resume positions stay on this device.
- Open a title and choose **Download**. Pick **Save original** to preserve the file and embedded tracks. For video, choose a maximum height and target video bitrate, then **Save smaller copy**. The Jellyfin server transcodes and streams the result directly into a temporary file on the client. The device only saves the converted stream. **Save original** is the option that transfers the original file. Leave one setting on Auto to let the client or server choose it. A requested bitrate is a target, and Jellyfin can reduce resolution further. The smaller copy uses H.264 and AAC in MP4. It does not package separate subtitles or additional audio tracks.
- From a season or series page choose **Download season** or **Download series**. Review the episode count before starting. The queue saves episodes sequentially while the app runs. Cancel stops the queue and leaves completed copies available.
- The server must allow downloading and, for smaller copies, video transcoding. **Downloads** shows progress, playback and removal. Files and titles are stored unencrypted in this installation's app data. Anyone using the installation can play them after logout. Remove a saved copy to delete it from this device only. No background service, transfer resumption or server watch-history synchronization is provided for offline files.

## Music, lighting and stereo

In VR, select the world name beside **Visualizer** to choose an environment. **Visualizer** opens the last selection. Click the controller stick to change worlds without leaving playback. The meshes stay anchored as you lean, turn around or move within your play area.

| World | Audio response |
| --- | --- |
| Prism Bloom | Bass expands the ribbons, midrange brightens the central pattern and treble enlarges surrounding particles. |
| Crystal Canyon | Bass raises waves of hexagonal columns from above and below. Midrange lights their facets. |
| Spiral Galaxy | Two rotating star fields surround the listener. Bass expands the arms and treble brightens the dust. |
| Jellyfish Drift | Bass pulses the bells, midrange lights the bodies and treble changes the width of the tendrils. |

A/X pauses the music. Trigger or B/Y returns to playback controls. Use **Room light** in Settings to switch the ambient glow and screen-driven lighting of the cinema, living room and outdoor surfaces on or off.

For a flat video open **Picture**, choose **Depth** to set Low, Medium or High, then **2D to 3D**. Pull the trigger to restore the controls. Choose **Disable 3D** to return to the original picture. For sources already encoded in stereo use the side-by-side or top/bottom setting instead.

This experimental mode predicts relative depth at 192 × 108 and samples the video separately for each eye. A compact neural network uses color, image position and contrast at three scales. Its training scenes are synthetic layers with occlusion, textures and atmospheric haze. It can misjudge objects, produce shimmering edges or shift subtitles. It cannot reconstruct hidden detail or reliably recover real-world distances. The checked-in shader weights run on the local GPU. To regenerate them, run `py training/depth.py` with CPU PyTorch 2.6.0. No model download or Python runtime is needed in the installed app.

## Photographic rooms

The cinema, lounge, lakeshore and gallery use [Poly Haven photography](notices/CREDITS.txt). The native renderer maps a single panorama onto a surface displaced by estimated depth. The screen, photos and controls are separate objects. Small head movements reveal parallax. Stay near the original viewpoint for the best result. Walking up to furniture can stretch edges because the photos contain no hidden surfaces. Recenter after changing seats. Void skips the image and depth field entirely.

The app loads only the current environment. Each room contains a 512 × 256 inverse-depth field followed by a 6144 × 3072 JPEG, resized to 4096 × 2048 on Android before texture upload. No model or network access is required at runtime for the scenery.

To regenerate the checked-in assets from this directory, save the tonemapped equirectangular JPGs under `.tools/` using the four basenames in `rooms/`. Put the [Small ONNX model](https://huggingface.co/onnx-community/depth-anything-v2-small/blob/main/onnx/model.onnx) at `.tools/geometry/depth.onnx`. Make `onnxruntime-node@1.22.0` available to Node via NODE_PATH and FFmpeg available on PATH or set FFMPEG to the executable. Run `node bake-rooms.cjs`, then reimport the three menu previews in Godot. This is optional for builds.

## Using the room

| Feature | Controls |
| --- | --- |
| Personal shelf | Grip a card in a pulled-out row, or choose **Save to shelf** on a title. Open **Shelf** in the header. Hold grip over a saved card, aim at its new slot and release. Remove titles from their details page. |
| Music | Pull an album or track row forward to browse square sleeves. Open an album to see tracks. Trigger a track and choose **Music deck** to bring playback controls closer. Select another sleeve to switch tracks or press B/Y to return to the full player. |
| Gallery | Choose **Gallery** on a photo or photo listing. Walk within your headset boundary, or flick the stick horizontally to turn to another frame. Trigger a frame to open the photo. B/Y returns to the original view. |
| Books | Choose **Hold book** in the reader. Move the left controller to place the book. Flick the stick left or right to change spreads. Scroll vertically for longer text. B/Y puts the book down. |
| Environments | In **Settings** choose Void, Cinema, Living room or Outdoors. Your choice is stored on this device. Immersive video temporarily hides the room. |

The shelf is local to this device, server address and user ID. Saved metadata remains on the device after sign-out. The shelf does not change Jellyfin favorites. Only visible slots can be rearranged in one drag.

## VR studio

Open **Settings → VR studio** or **Studio** in the playback bar. The same controls work during local playback.

- **Spatial audio** defaults to Auto. Studio shows the decoded format. For 5.1 and 7.1 video, the native VLC extension keeps all source channels through the audio queue. At output, each speaker is positioned relative to the screen and the current headset pose. The headphone renderer applies ear-specific delay, gain and head-shadow filtering. Center follows the screen and LFE stays non-directional. Off folds multichannel tracks down to stereo. Stereo tracks stay stereo, with no synthetic surround channels. This is headphone playback, with no HDMI passthrough or object metadata. Music, desktop mode and Live TV use the standard VLC stereo path. Direct playback best preserves multichannel tracks. The VR transcode profile allows up to eight channels, though the server, codec or download may deliver fewer.
- **Passthrough** requires an OpenXR runtime with alpha blending or passthrough support. Place the screen against your wall using grips and screen distance, then choose **Save wall position**. **Restore wall position** recalls the pose in the current tracking space. A boundary reset or a different room can change the real-world location. The halo around the panel simulates reflected light over the camera view. There is no wall scanning or physical lamp control.
- **Follow head tilt** aligns the panel once with your current orientation, including roll. **Ceiling screen** points straight up. **Level screen** restores horizon alignment. The sleep timer cycles through 15, 30, 45, 60, 90 minutes and off. It dims video during the final minute and requests pause at expiry. A shared screening can override pause.
- **Hands** require OpenXR joint tracking. Aim from your shoulder through your index fingertip. Pinch thumb and index to choose. Pinch with both hands and adjust the distance to resize. Raise the left palm toward your face and pinch near the wrist labels with your right hand to skip or pause. In the music worlds move either hand or controller to paint light trails and bend the surrounding geometry. Left pinch or a controller trigger returns to playback.
- **Sports lounge** appears while playing a live channel. Choose up to two more channels. Look toward a screen for a third of a second to switch audio. Choose **Move**, point, then select to place a side screen. Grips move the main screen. Extra channels need separate tuner sessions and decoding capacity. Leaving playback closes them.
- **Community environments** accepts a direct HTTPS URL to a JSON preset. Install the supplied Afterglow link, then select its title to apply. Five presets are kept locally. A preset sets a built-in room, a visualizer index (0–3), tempo, spread and tint (0.1–2), and up to 200 colored boxes in metres. Each box contains x, y, z, width, height, depth and six RGB hex digits. See [Afterglow](afterglow.json). Downloads are limited to 64 KiB with no redirects or Jellyfin authorization headers. The renderer only creates built-in geometry.
- **Video detection** uses Jellyfin Video3DFormat and projection fields, names and tags such as VR180, 360, SBS and OU. For local MP4, M4V and MOV files it also checks st3d and equi boxes. Use the player controls to correct missing or incorrect tags. Fisheye and proprietary mesh projections need conversion to equirectangular first.

### Private theater

Open **SyncPlay → Private theater** or use Studio. Host and guests need direct network connectivity over TCP 24967 and access to the same Jellyfin library. Share the host LAN address and session invitation privately. The code pins the temporary TLS certificate and authenticates guests. Up to six guests can join. The host relays pose and voice packets. Microphones start muted. Enable voice explicitly and grant microphone permission if prompted. Use headphones to avoid feedback. Select **Wave** or move tracked hands. **Leave** closes the session. Signing out also disconnects.

For an invitation-only screening, stay outside a Jellyfin group. While hosting, playing a library video sends its item ID, position and playback state to connected guests. Each guest requests that title with their own Jellyfin account. A new host title replaces guest playback. Local files and live channels are excluded. If everyone joins the same SyncPlay group, Jellyfin handles transport while the LAN connection adds avatars and voice. SyncPlay groups retain the server's own visibility rules.

## SyncPlay

Use **SyncPlay** in the header to create or join a group. Once connected, the host can select a movie and press Play. Other participants can join during playback. Use the normal pause, resume and seek controls. Select the group name in the player to leave, or go Back to leave and stop playback.

Group playback uses Jellyfin's session WebSocket, server clock and SyncPlay HTTP requests. Each headset renders its own environment. The group shares media and transport state. Private theater adds optional LAN presence. Use a directly playable movie available to everyone. Group queue editing, rate changes, transcode selection and synchronized live TV are outside this implementation. A reverse proxy must forward the Jellyfin socket.

## Media and scope

- Browse server libraries, Continue Watching, Next Up, Continue Listening, recent additions, search, favorites, live channels and recordings. Sort and filter library pages, inspect details, favorite items, and change played status.
- Movies, TV episodes, music videos, home videos, music, audiobooks, playlists and mixed libraries use Jellyfin streams. Direct playback is the default. The **Transcode** action requests H.264/AAC HLS, subject to server policy. Live TV needs a configured tuner and server-side playback support.
- Player controls include seeking, volume steps, playback rate, audio and subtitle cycling, automatic next item, and Jellyfin position updates. Play all and Shuffle queue the current page of up to 36 items. Individual tracks and episodes default to auto-next.
- Photos support previous, next and slideshow. The book reader renders EPUB text in spine order, CBZ images and plain text. Books require download access and have a 128 MiB limit. The reader temporarily stores an archive in app storage and removes it on close. It does not reproduce EPUB layouts, embedded illustrations or DRM. PDF, CBR and other unsupported formats link to Jellyfin Web for download or another reader, which may require separate sign-in.
- No server administration, DVR scheduling, or offline library sync. Media decoding, particularly high-resolution video on Android, depends on the device. The headset build and stereo modes still require hardware validation.

## Native audio extension

Close running players before rebuilding. Setup uses Ubuntu 24.04 on WSL2 with Git, curl, GCC, build-essential, apt package lists and tar. The script `bash build-audio.sh` runs inside WSL from the native directory after VLC extraction. It installs isolated Rust 1.98.1, MinGW, libclang and Android NDK r27d tools under ~/.cache/jfvr. It applies spatial.patch and spatial.rs to godot-vlc v1.4.1 and cross-compiles its native library for all three targets. Rerun it after changing those sources. Keep the matching extension together with the client. The stock plugin lacks the stage API.

The conduct test plays lossless 5.1 and 7.1 files with isolated pulses in each channel. It checks the mapping of center, LFE, sides and rears, then measures the master bus with a center-only track and three simulated head angles. The fixture with stereo audio must continue to report two decoded channels.

## Build on Windows

From PowerShell in the project directory, run `./setup.ps1` once on a clean checkout, then `./build.ps1`. The prepared workspace already has the tools. Setup downloads checksum-pinned Godot, export templates, godot-vlc, Temurin JDK 17 and Apktool into the workspace. Android requires an installed Android SDK with platform-tools and build-tools at `ANDROID_HOME` or the default local SDK path. The build exports an unsigned Android APK into .tools, adds headset discovery and launch metadata, aligns it and verifies the signed APK. For desktop only use `./build.ps1 -Platforms 'Windows Desktop','Linux'`. Run `./installers.ps1` after export to produce Windows and Debian installers plus checksums. This requires 7-Zip and a default Ubuntu or Debian WSL distribution with dpkg-deb. Run `./package.ps1` for optional portable desktop archives.

The native renderer consumes the generated `upstream.gd` checked into the fork. To refresh it after merging Jellyfin changes, run `npm ci` at the repository root with Node 24, then run `node native/sync-ui.cjs`. Check for drift with `node native/sync-ui.cjs --check`. The generator evaluates the fork’s MUI theme factory, home-section constants, resume mappings, chapter artwork constants and English labels. No JavaScript runtime, browser or separately hosted UI is needed to run the client.

Use `./test.ps1 -FFmpeg 'path/to/ffmpeg.exe'` with Node.js and FFmpeg installed. The fixture binds to 127.0.0.1 on port 18341. It generates video, an audio-only M4A and artwork and exercises browsing, favorites, pause, resume, seeking, playback reporting, audio, text, photos and themes. A separate simulated theater test exercises ray projection, trigger input, typing, pulling a shelf, moving and resizing the screen, parallax, title comparisons, projection switching and chapter seeking. The spaces suite checks personal shelf ordering and isolation, album selection and track changes, gallery hit testing, book placement and pagination, and the four rooms. The immersive suite measures depth range, per-eye differences, reactive lighting, audio response and decay on pause. It switches all four environments and captures both front and rear views from different positions. The artwork suite checks local frame extraction, album art, photos, cached server art after sign-out and removal. The studio suite tests simulated placement, tracking joints, resizing, sleep, projection metadata, spatial routing, visualizer interaction, downloaded furniture, three simultaneous fixture streams and two clients exchanging TLS invitations, synthetic voice, gestures, a movie and pause state. It requires free TCP port 24967. The tests write captures and logs under .tools.

For real download tests set JELLYFIN_TEST_URL, JELLYFIN_TEST_USER and JELLYFIN_TEST_PASSWORD for a test account with download and transcoding permissions and one playable movie. Run `& .tools/Godot_v4.6.3-stable_win64_console.exe --xr-mode off --script tests/offline.gd --quit-after 4200`. Set TEST_SERIES=1 to include a two-episode series in the test library. The test uses a separate local directory, downloads originals and transcodes, checks cancellation and playback after logout, then removes its copies. Set EXPORT_TEST_CLIPS=1 to keep transcodes under .tools for FFprobe inspection. The completion marker is OFFLINE TEST COMPLETED.

For a real SyncPlay test, use a disposable Jellyfin account with group permissions and a library containing one directly playable movie longer than 45 seconds. Supply JELLYFIN_TEST_URL, JELLYFIN_TEST_USER and JELLYFIN_TEST_PASSWORD through the process environment. Set JELLYFIN_TEST_GUEST and JELLYFIN_TEST_GUEST_PASSWORD to test a second account, or omit both to use two sessions of the same account. Run the following from native. The test creates two sessions, changes playback state and reports progress on that movie. A successful run prints SYNCPLAY TEST COMPLETED. Check the log for script errors because Godot assertions alone do not set the process exit code.

```powershell
& .tools/Godot_v4.6.3-stable_win64_console.exe --xr-mode off --max-fps 60 --script tests/syncplay.gd --quit-after 2300
```

The Windows client was also tested with a separate loopback Jellyfin 10.8.13 instance using generated media. Direct video and HLS played, and the server confirmed favorites, played status and playback stops. Linux was smoke-tested headlessly under Ubuntu WSL. Quick Connect, real tuners, the full range of codecs and actual OpenXR devices were not tested.

See notices/CREDITS.txt and the accompanying license texts for asset and runtime attribution.
