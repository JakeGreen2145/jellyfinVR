# Jellyfin VR

Installable OpenXR client for Windows x64, Linux x64 and Android ARM64. The app runs on the device, connects directly to your Jellyfin server and uses libVLC for playback. No browser or web deployment is required.

| Platform | Native package | Install |
| --- | --- | --- |
| Windows | `JellyfinVR-Setup-x64.exe` | Run the per-user installer, then open Jellyfin VR from Start. |
| Debian / Ubuntu | `JellyfinVR-amd64.deb` | `sudo apt install ./JellyfinVR-amd64.deb` |
| Android VR | `JellyfinVR-arm64.apk` | Sideload with `adb install -r JellyfinVR-arm64.apk` on an authorized headset. |

The Windows installer is unsigned. The APK is development-signed. Physical headset validation is pending.

## A library within reach

Grip a cover and pull it toward you. Its Jellyfin row opens in a shallow arc below the screen. Look from one title to the next while the screen shows details, then start playback. During a film, click the stick to bring chapter images into the same space. The film keeps running while you browse.

Use one grip away from a cover to move the screen and two to resize it. Equirectangular 180° and 360° video surrounds the viewer. All three modes support mono, side-by-side and top/bottom sources.

Save and arrange a personal shelf, browse album sleeves with a floating music deck, walk around framed photos, or hold a book in your left hand. Preview a photographic cinema, lounge or lakeshore in Settings, or choose Void for an empty space. The [photographic rooms](native/README.md#photographic-rooms) use estimated depth for seated viewing. SyncPlay lets friends join a screening from their own devices and control the same movie together. See the [room and SyncPlay controls](native/README.md#using-the-room).

## VR studio

Open Studio during playback for head-tracked discrete 5.1 and 7.1 headphone playback, passthrough placement, reclined viewing, a sleep timer, community room presets and a private LAN theater with voice and tracked gestures. For Live TV, add two independently positioned channels and turn toward a screen to switch audio. See [controls and device requirements](native/README.md#vr-studio).

## Watch without a connection

Choose **Offline media** at sign-in to browse local files or downloads. Save originals or request smaller H.264 copies of movies, episodes, entire seasons or series. Saved files remain available to everyone using the installation after logout.

The VR player also includes four immersive music environments driven by the audio spectrum, room lighting sampled from the screen and an experimental on-device 2D-to-stereo depth model. See the [offline and immersive controls](native/README.md#offline-media-and-downloads) for limitations and testing instructions.

## Build the native apps

See the [native setup guide](native/README.md) for prerequisites, controls and test coverage. On Windows run the following in PowerShell from this checkout.

```powershell
cd native
./setup.ps1
./build.ps1
./installers.ps1
```

The packages are written to `native/dist/`. Godot renders the app and handles OpenXR. The [UI generator](native/sync-ui.cjs) imports Jellyfin Web's theme palettes, home section defaults, resume section rules, chapter artwork settings and text from this fork. The native home screen also reads the user's Jellyfin section preferences. The rest of the UI is implemented in native controls. Upstream React views and plugins do not automatically run in the native app.

## Keeping up with upstream

The default branch is `vr`. The `master` branch tracks unmodified Jellyfin Web history. After cloning this fork, run `git remote add upstream https://github.com/jellyfin/jellyfin-web.git` once. To integrate changes, fetch upstream, fast-forward master and merge into vr.

```sh
git fetch upstream master
git switch master
git merge --ff-only upstream/master
git push origin master
git switch vr
git merge master
npm ci
node native/sync-ui.cjs
node native/sync-ui.cjs --check
cd native
./test.ps1
./build.ps1
./installers.ps1
```

For a contribution to Jellyfin Web, start a topic branch at `upstream/master` and cherry-pick only the relevant web changes. Keep native packaging and fork documentation separate.

---

## Upstream Jellyfin Web documentation

The following instructions refer to the upstream browser client. Use the native guide above for VR.

<h1 align="center">Jellyfin Web</h1>
<h3 align="center">Part of the <a href="https://jellyfin.org">Jellyfin Project</a></h3>

---

<p align="center">
<img alt="Logo Banner" src="https://raw.githubusercontent.com/jellyfin/jellyfin-ux/master/branding/SVG/banner-logo-solid.svg?sanitize=true"/>
<br/>
<br/>
<a href="https://github.com/jellyfin/jellyfin-web">
<img alt="GPL 2.0 License" src="https://img.shields.io/github/license/jellyfin/jellyfin-web.svg"/>
</a>
<a href="https://github.com/jellyfin/jellyfin-web/releases">
<img alt="Current Release" src="https://img.shields.io/github/release/jellyfin/jellyfin-web.svg"/>
</a>
<a href="https://translate.jellyfin.org/projects/jellyfin/jellyfin-web/?utm_source=widget">
<img src="https://translate.jellyfin.org/widgets/jellyfin/-/jellyfin-web/svg-badge.svg" alt="Translation Status"/>
</a>
<br/>
<a href="https://opencollective.com/jellyfin">
<img alt="Donate" src="https://img.shields.io/opencollective/all/jellyfin.svg?label=backers"/>
</a>
<a href="https://features.jellyfin.org">
<img alt="Feature Requests" src="https://img.shields.io/badge/fider-vote%20on%20features-success.svg"/>
</a>
<a href="https://matrix.to/#/+jellyfin:matrix.org">
<img alt="Chat on Matrix" src="https://img.shields.io/matrix/jellyfin:matrix.org.svg?logo=matrix"/>
</a>
<a href="https://www.reddit.com/r/jellyfin">
<img alt="Join our Subreddit" src="https://img.shields.io/badge/reddit-r%2Fjellyfin-%23FF5700.svg"/>
</a>
</p>

Jellyfin Web is the frontend used for most of the clients available for end users, such as desktop browsers, Android, and iOS. We welcome all contributions and pull requests! If you have a larger feature in mind please open an issue so we can discuss the implementation before you start. Translations can be improved very easily from our <a href="https://translate.jellyfin.org/projects/jellyfin/jellyfin-web">Weblate</a> instance. Look through the following graphic to see if your native language could use some work!

<a href="https://translate.jellyfin.org/engage/jellyfin/?utm_source=widget">
<img src="https://translate.jellyfin.org/widgets/jellyfin/-/jellyfin-web/multi-auto.svg" alt="Detailed Translation Status"/>
</a>

## Build Process

### Dependencies

- [Node.js](https://nodejs.org/en/download)
- npm (included in Node.js)

### Getting Started

1. Clone or download this repository.

   ```sh
   git clone https://github.com/jellyfin/jellyfin-web.git
   cd jellyfin-web
   ```

2. Install build dependencies in the project directory.

   ```sh
   npm install
   ```

3. Run the web client with webpack for local development.

   ```sh
   npm start
   ```

4. Build the client with sourcemaps available.

   ```sh
   npm run build:development
   ```

Review the [Contributing Guide](./CONTRIBUTING.md) for more information on our process and tech stack.
