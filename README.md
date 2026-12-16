# Jellyfin VR

An independent fork of [Jellyfin Web](https://github.com/jellyfin/jellyfin-web) for headsets. The main client uses Jellyfin Web's own sign-in, libraries, themes, settings, players and server integration. Changes for headsets are isolated in the [theater module](src/components/playback/vrTheater.js), the layout manager and playback controls.

## Try the web client

1. Use Node 24 and npm 11 or later. Run `npm ci` and `npm run build:production`.
2. Serve the contents of `dist/` over HTTPS and connect to your Jellyfin server. Ensure the server allows the web client's origin. Avoid HTTP media on an HTTPS page.
3. Open `/?vr=1` to use the TV layout for this launch. Oculus Browser, Pico Browser and Wolvic select it automatically. Use `/?vr=0` to restore normal layout detection. Neither switch changes saved display settings.
4. Start a video in the local HTML player. On browsers with immersive WebXR support, choose **Enter VR theater** next to fullscreen. Select to pause or resume, and squeeze to return to the player. The screen anchors to the viewing direction at entry. Jellyfin's 3D metadata selects side-by-side or top/bottom packing.

Browsing and player settings stay in the headset browser panel. The immersive session presents the video texture. HTML overlays and separately rendered captions stay in the panel, so use burned-in subtitles when necessary. Protected streams and sources without CORS permission may prevent texture uploads. Physical headset validation is pending.

## Native builds

The [standalone OpenXR client](native/README.md) has Windows, Linux and Android build scripts. It retains the original Godot interface and does not yet embed the web client. Its build output is under `native/dist/`, separate from the web bundle.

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
npm test -- src/components/playback/vrTheater.test.js
npm run build:production
```

For a contribution to Jellyfin Web, start a topic branch at `upstream/master` and cherry-pick only the relevant web changes. Keep native packaging and fork documentation separate.

---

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
