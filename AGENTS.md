# Jellyfin VR development

The shipping targets are installable native OpenXR applications for Windows x64, Linux x64 and Android ARM64. Keep headset rendering, controller input and playback in the native client. WebXR, browser shortcuts and hosted front ends are outside the product direction.

This repository is a fork of jellyfin/jellyfin-web. Keep upstream changes easy to merge and contribute back. Reuse upstream UI data and behavior in the native renderer. The build-time bridge is native/sync-ui.cjs. Refresh native/upstream.gd after upstream theme or home section changes. The native runtime must work with just the installed app and a Jellyfin server.

See native/README.md for builds and tests. Distinguish native installation, simulated theater tests and physical headset validation when reporting results. Keep local signing keys, credentials and generated packages out of source control.
