<p align="center">
  <img src="assets/readme/banner.svg" alt="Aura Music" width="100%"/>
</p>
 
<p align="center">
  <img src="assets/readme/tagline.svg" alt="Aura Music tagline" width="80%"/>
</p>
 
<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white"/>
  <img alt="Dart 3.14+" src="https://img.shields.io/badge/Dart-3.14%2B-0175C2?style=for-the-badge&logo=dart&logoColor=white"/>
  <img alt="Android" src="https://img.shields.io/badge/Platform-Android-3DDC84?style=for-the-badge&logo=android&logoColor=white"/>
  <img alt="Offline" src="https://img.shields.io/badge/Works-Offline-8b5cf6?style=for-the-badge"/>
  <img alt="Streaming" src="https://img.shields.io/badge/Streaming-None-ec4899?style=for-the-badge"/>
</p>
 
<p align="center">
  <b>Aura Music</b> is an Android music player built with Flutter.<br/>
  It plays audio stored on your device and pairs playback controls with a dark interface,<br/>
  animated ambient backgrounds, and color themes.
</p>
 
<p align="center"><img src="assets/readme/divider.svg" width="100%" alt=""/></p>
 
## Contents
 
[Preview](#preview) · [Features](#features) · [Themes](#color-themes) · [How it works](#how-it-works) · [Requirements](#requirements) · [Run the app](#run-the-app) · [Tests](#run-tests) · [Project layout](#project-layout) · [Troubleshooting](#troubleshooting) · [FAQ](#faq) · [Contributing](#contributing)
 
---
 
## Preview
 
<table>
<tr>
<td width="42%" align="center">
  <img src="assets/readme/player.svg" alt="Animated Aura Music player mockup" width="300"/>
  <br/><sub>Illustrative mockup of the Listen screen</sub>
</td>
<td width="58%" valign="top">
 
### Three screens
 
| Screen | What you do there |
|---|---|
| **Listen** | See what is playing, seek, change volume, shuffle, repeat, skip |
| **Library** | Browse and search every track Aura Music found or you added |
| **Saved** | Open your favorites, kept across app restarts |
 
### Always in reach
 
- Notification controls
- Lock screen controls
- Headset button support
 
Each screen has its own animated ambient background that moves behind the interface.
 
</td>
</tr>
</table>
 
<p align="center"><img src="assets/readme/divider.svg" width="100%" alt=""/></p>
 
## Features
 
| | Feature | Details |
|:-:|---|---|
| 🎵 | **Local library discovery** | Finds audio tracks through Android's media library. |
| 📂 | **Add files manually** | Pick individual audio files with Android's system file picker. |
| 🎚️ | **Full playback control** | Queue, seek, volume, shuffle, repeat, previous and next. |
| 🔔 | **System integration** | Keep control from the Android notification, lock screen and headset buttons. |
| 🔍 | **Search** | Filter your library by typing. |
| ❤️ | **Favorites** | Saved across app restarts. |
| 🌌 | **Ambient backgrounds** | Animated backgrounds on the Listen, Library and Saved screens. |
| 🎨 | **Color themes** | Auto, Dream, Focus, Pulse, Golden and Nature. |
| ✈️ | **Offline by design** | No streaming and no background image downloads. |
 
<p align="center"><img src="assets/readme/divider.svg" width="100%" alt=""/></p>
 
## Color themes
 
<p align="center">
  <img src="assets/readme/themes.svg" alt="Aura Music color themes" width="100%"/>
</p>
 
Pick a theme yourself, or leave it on **Auto**.
 
> [!NOTE]
> **Auto** chooses a theme from simple keywords in a track's title or artist. It does **not** analyze the audio itself.
 
<p align="center"><img src="assets/readme/divider.svg" width="100%" alt=""/></p>
 
## How it works
 
A conceptual overview of how the pieces fit together:
 
```mermaid
flowchart LR
    A[Android media library] --> C[Track library]
    B[System file picker] --> C
    C --> D[Queue and player]
    D --> E[Notification, lock screen, headset]
    D --> F[Listen screen]
    C --> G[Library screen and search]
    H[(Favorites)] <--> I[Saved screen]
    G --> H
    F --> H
```
 
**Permissions.** On first launch, Android asks for permission to read audio files so Aura Music can discover tracks in the media library. If you deny it, nothing breaks: use the system file picker to add audio instead.
 
**Privacy.** Aura Music is a local player. It does not connect to Spotify, YouTube Music, or any other streaming service, and it does not download background images.
 
<p align="center"><img src="assets/readme/divider.svg" width="100%" alt=""/></p>
 
## Requirements
 
- Flutter SDK with Dart 3.14 or later
- Android Studio or Android SDK command-line tools
- An Android device or emulator
 
Check your setup first:
 
```shell
flutter doctor
```
 
## Run the app
 
From the project directory:
 
```shell
flutter pub get
flutter run
```
 
On first launch, grant the audio permission when Android asks. If permission is denied, use the system file picker to add audio instead.
 
### Build a release APK
 
```shell
flutter build apk --release
```
 
The APK is created at:
 
```text
build/app/outputs/flutter-apk/app-release.apk
```
 
## Run tests
 
```shell
flutter test
```
 
## Project layout
 
```text
lib/                  Flutter application and UI
assets/backgrounds/   Bundled ambient background artwork
android/              Android application configuration
test/                 Flutter tests
```
 
<p align="center"><img src="assets/readme/divider.svg" width="100%" alt=""/></p>
 
## Troubleshooting
 
<details>
<summary><b>No tracks show up in the Library</b></summary>
 
- Make sure you granted the audio permission. You can also enable it in Android Settings → Apps → Aura Music → Permissions.
- Confirm the files are audio files and are visible to Android's media library.
- Use the system file picker to add files directly.
 
</details>
 
<details>
<summary><b>I denied the permission by mistake</b></summary>
 
Open Android Settings → Apps → Aura Music → Permissions and allow audio access, or just add tracks with the system file picker.
 
</details>
 
<details>
<summary><b>Notification or lock screen controls are missing</b></summary>
 
Check that notifications are allowed for Aura Music in Android Settings, and that a track is currently loaded in the queue.
 
</details>
 
<details>
<summary><b><code>flutter pub get</code> or <code>flutter run</code> fails</b></summary>
 
Run `flutter doctor` and fix anything it reports, confirm your Dart version is 3.14 or later, then try:
 
```shell
flutter clean
flutter pub get
```
 
</details>
 
## FAQ
 
**Does Aura Music stream music?** No. It only plays audio stored on your device.
 
**Does it need internet?** No. It works fully offline.
 
**Does Auto theme listen to my music?** No. It only reads simple keywords in the title or artist.
 
**Is iOS supported?** The app is built for Android.
 
## Contributing
 
1. Fork the repository and create a branch for your change.
2. Run `flutter test` and make sure everything passes.
3. Open a pull request describing what you changed and why.
 
## License
 
Add your license here.
 
<p align="center"><img src="assets/readme/divider.svg" width="100%" alt=""/></p>
 
<p align="center">
  <sub>Aura Music is a local music player. It does not connect to Spotify, YouTube Music, or other streaming services.</sub>
</p>
 
