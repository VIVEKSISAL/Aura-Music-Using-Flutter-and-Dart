# Aura Music

Aura Music is an Android music player built with Flutter. It plays audio stored on your device and pairs playback controls with a dark interface, animated ambient backgrounds, and color themes.

## Features

- Discover local audio tracks through Android's media library.
- Add individual audio files with Android's system file picker.
- Play and control a queue with seek, volume, shuffle, repeat, previous, and next.
- Continue controlling playback from the Android notification, lock screen, and headset buttons.
- Search the library and save favorites across app restarts.
- Switch between Listen, Library, and Saved screens with animated ambient backgrounds.
- Choose Auto, Dream, Focus, Pulse, Golden, or Nature color themes. Auto selects a theme from simple keywords in a track's title or artist; it does not analyze audio.
- Use the app offline. It does not stream music or download background images.

## Requirements

- Flutter SDK with Dart 3.14 or later.
- Android Studio or Android SDK command-line tools.
- An Android device or emulator.

## Run the app

From the project directory:

```shell
flutter pub get
flutter run
```

On first launch, Android asks for permission to read audio files so the app can discover tracks in the media library. If permission is denied, use the system file picker to add audio instead.

To build a release APK:

```shell
flutter build apk --release
```

The APK is created at `build/app/outputs/flutter-apk/app-release.apk`.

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

Aura Music is a local music player; it does not connect to Spotify, YouTube Music, or other streaming services.
