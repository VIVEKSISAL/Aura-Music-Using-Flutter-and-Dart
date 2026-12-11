<!-- Animated header (hosted service, always animates on GitHub) -->
<p align="center">
  <img src="https://capsule-render.vercel.app/api?type=waving&color=gradient&customColorList=12,20,24&height=200&section=header&text=Aura%20Music%20🎧&fontSize=58&fontColor=ffffff&animation=fadeIn&fontAlignY=38&desc=Dark%20•%20Ambient%20•%20Offline%20•%20Android&descAlignY=58&descSize=18" width="100%" alt="Aura Music header"/>
</p>
 
<!-- Animated GIF banner (stored in the repo) -->
<p align="center">
  <img src="assets/readme/banner.gif" alt="Aura Music animated banner" width="100%"/>
</p>
 
<!-- Typing animation -->
<p align="center">
  <img src="https://readme-typing-svg.demolab.com?font=Fira+Code&weight=600&size=22&pause=1200&color=A78BFA&center=true&vCenter=true&width=760&height=50&lines=🎵+Your+music.+Your+device.+No+internet+needed.;🌌+Animated+ambient+backgrounds+that+match+your+mood.;🔔+Control+playback+from+notification%2C+lock+screen+%26+headset.;🎨+Auto%2C+Dream%2C+Focus%2C+Pulse%2C+Golden+%26+Nature+themes." alt="Typing animation"/>
</p>
 
<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white"/>
  <img alt="Dart 3.14+" src="https://img.shields.io/badge/Dart-3.14%2B-0175C2?style=for-the-badge&logo=dart&logoColor=white"/>
  <img alt="Android" src="https://img.shields.io/badge/Platform-Android-3DDC84?style=for-the-badge&logo=android&logoColor=white"/>
  <img alt="Offline" src="https://img.shields.io/badge/Works-Offline-8b5cf6?style=for-the-badge"/>
  <img alt="No streaming" src="https://img.shields.io/badge/Streaming-None-ec4899?style=for-the-badge"/>
</p>
 
<p align="center">
  🎶 <b>Aura Music</b> is an Android music player built with Flutter. 🎶<br/>
  It plays audio stored on your device and pairs playback controls with a dark interface,<br/>
  animated ambient backgrounds, and color themes. ✨
</p>
 
<p align="center"><img src="assets/readme/divider.gif" width="100%" alt=""/></p>
 
## 📑 Contents
 
[👀 Preview](#-preview) · [✨ Features](#-features) · [🎨 Themes](#-color-themes) · [⚙️ How it works](#️-how-it-works) · [📋 Requirements](#-requirements) · [🚀 Run the app](#-run-the-app) · [🧪 Tests](#-run-tests) · [📁 Layout](#-project-layout) · [🛠️ Troubleshooting](#️-troubleshooting) · [❓ FAQ](#-faq) · [🤝 Contributing](#-contributing)
 
---
 
## 👀 Preview
 
<table>
<tr>
<td width="42%" align="center">
  <img src="assets/readme/player.gif" alt="Aura Music spinning vinyl player" width="300"/>
  <br/><sub>🎧 Illustrative Listen screen</sub>
</td>
<td width="58%" valign="top">
 
### 📱 Three screens
 
| Screen | What you do there |
|---|---|
| 🎧 **Listen** | See what is playing, seek, change volume, shuffle, repeat, skip |
| 📚 **Library** | Browse and search every track found or added |
| ❤️ **Saved** | Open your favorites, kept across app restarts |
 
### 🎛️ Always in reach
 
- 🔔 Notification controls
- 🔒 Lock screen controls
- 🎧 Headset button support
 
🌌 Each screen has its own animated ambient background.
 
</td>
</tr>
</table>
 
<p align="center"><img src="assets/readme/divider.gif" width="100%" alt=""/></p>
 
## ✨ Features
 
| | Feature | Details |
|:-:|---|---|
| 🎵 | **Local library discovery** | Finds audio tracks through Android's media library. |
| 📂 | **Add files manually** | Pick individual audio files with Android's system file picker. |
| 🎚️ | **Full playback control** | Queue, seek, volume, shuffle 🔀, repeat 🔁, previous ⏮️ and next ⏭️. |
| 🔔 | **System integration** | Keep control from the notification, lock screen and headset buttons. |
| 🔍 | **Search** | Filter your library by typing. |
| ❤️ | **Favorites** | Saved across app restarts. |
| 🌌 | **Ambient backgrounds** | Animated backgrounds on Listen, Library and Saved. |
| 🎨 | **Color themes** | Auto, Dream, Focus, Pulse, Golden and Nature. |
| ✈️ | **Offline by design** | No streaming and no background image downloads. |
 
<p align="center"><img src="assets/readme/divider.gif" width="100%" alt=""/></p>
 
## 🎨 Color themes
 
<p align="center">
  <img src="assets/readme/themes.gif" alt="Aura Music color themes" width="100%"/>
</p>
 
| Theme | Vibe |
|---|---|
| 🌈 **Auto** | Picks a theme from keywords in the title or artist |
| 💜 **Dream** | Soft, calm, ambient |
| 💙 **Focus** | Study, deep work |
| ❤️‍🔥 **Pulse** | Energy, workout |
| 💛 **Golden** | Warm, classic |
| 💚 **Nature** | Organic, acoustic |
 
> [!NOTE]
> 🤖 **Auto** chooses a theme from simple keywords in a track's title or artist. It does **not** analyze the audio itself.
 
<p align="center"><img src="assets/readme/divider.gif" width="100%" alt=""/></p>
 
## ⚙️ How it works
 
```mermaid
flowchart LR
    A[📱 Android media library] --> C[🎵 Track library]
    B[📂 System file picker] --> C
    C --> D[▶️ Queue and player]
    D --> E[🔔 Notification, lock screen, headset]
    D --> F[🎧 Listen screen]
    C --> G[📚 Library and search]
    H[(❤️ Favorites)] <--> I[Saved screen]
    G --> H
    F --> H
```
 
🔐 **Permissions.** On first launch, Android asks for permission to read audio files so Aura Music can discover tracks. If you deny it, use the system file picker to add audio instead.
 
🛡️ **Privacy.** Aura Music is a local player. It does not connect to Spotify, YouTube Music, or any other streaming service, and it does not download background images.
 
<p align="center"><img src="assets/readme/divider.gif" width="100%" alt=""/></p>
 
## 📋 Requirements
 
- 🎯 Flutter SDK with Dart 3.14 or later
- 🤖 Android Studio or Android SDK command-line tools
- 📱 An Android device or emulator
 
```shell
flutter doctor
```
 
## 🚀 Run the app
 
```shell
flutter pub get
flutter run
```
 
On first launch, grant the audio permission when Android asks. If permission is denied, use the system file picker to add audio instead.
 
### 📦 Build a release APK
 
```shell
flutter build apk --release
```
 
The APK is created at `build/app/outputs/flutter-apk/app-release.apk`.
 
## 🧪 Run tests
 
```shell
flutter test
```
 
## 📁 Project layout
 
```text
lib/                  Flutter application and UI
assets/backgrounds/   Bundled ambient background artwork
android/              Android application configuration
test/                 Flutter tests
```
 
<p align="center"><img src="assets/readme/divider.gif" width="100%" alt=""/></p>
 
## 🛠️ Troubleshooting
 
<details>
<summary>🔇 <b>No tracks show up in the Library</b></summary>
 
- Make sure you granted the audio permission (Android Settings → Apps → Aura Music → Permissions).
- Confirm the files are audio files visible to Android's media library.
- Or add files directly with the system file picker.
 
</details>
 
<details>
<summary>🚫 <b>I denied the permission by mistake</b></summary>
 
Allow audio access in Android Settings → Apps → Aura Music → Permissions, or just add tracks with the file picker.
 
</details>
 
<details>
<summary>🔕 <b>Notification or lock screen controls are missing</b></summary>
 
Check that notifications are allowed for Aura Music, and that a track is loaded in the queue.
 
</details>
 
<details>
<summary>💥 <b><code>flutter pub get</code> or <code>flutter run</code> fails</b></summary>
 
Run `flutter doctor`, confirm Dart 3.14 or later, then:
 
```shell
flutter clean
flutter pub get
```
 
</details>
 
## ❓ FAQ
 
- 🌐 **Does it stream music?** No. It only plays audio stored on your device.
- ✈️ **Does it need internet?** No. It works fully offline.
- 🧠 **Does Auto theme listen to my music?** No. It only reads keywords in the title or artist.
 
## 🤝 Contributing
 
1. 🍴 Fork the repository and create a branch.
2. 🧪 Run `flutter test` and make sure it passes.
3. 📬 Open a pull request describing your change.
 
## 📄 License
 
Add your license here.
 
<p align="center">
  <img src="https://capsule-render.vercel.app/api?type=waving&color=gradient&customColorList=12,20,24&height=120&section=footer" width="100%" alt=""/>
</p>
 
<p align="center"><sub>🎶 Aura Music is a local music player. It does not connect to Spotify, YouTube Music, or other streaming services.</sub></p>
 
