# ReelBeli

*Your time. Your cinema.*

ReelBeli is an Android app for the question that comes up before every movie night. What should I watch next, and where do I start if it's part of a series?

**Early prototype · Flutter · Android 12+ · MIT**

## Try the prototype

Switch between **Home**, **Search**, **Watchlist** and **History**. Each tab currently shows its name. The dark interface and tab navigation work on the Android 13 test device. Search and saving titles are still in development.

The prototype needs no account or API key.

## Roadmap

| Milestone | What you'll be able to do |
| --- | --- |
| Search | Find movies and TV series by title, year and type using TMDB. |
| Watch order | Explore a collection in release order and see story chronology separately when verified. |
| Personal library | Save a watchlist, ratings, notes and episode progress on your device with SQLite. |
| Backup | Export your library to JSON and restore it on another phone. |
| Recommendations | Get a short list of unwatched titles based on your taste, mood and available time. |

The plan is to keep tracking local and make Gemini optional. Before sending watch history to an external service, the app should show what would be shared and ask for permission.

## Run on Android

Use Git, Flutter, a compatible JDK and the Android SDK. The first successful debug build used Flutter 3.50.4, Dart 3.14.4, JDK 17, Android SDK 36 and NDK 28.2.13676358. See [Flutter's Android setup guide](https://docs.flutter.dev/platform-integration/android/setup).

Connect an Android 12 or newer phone with USB debugging enabled and approve your computer on the phone.

```sh
git clone https://github.com/neoKuldeep/ReelBeli.git
cd ReelBeli
flutter doctor -v
flutter pub get
flutter devices
flutter run
```

If Flutter asks which device to use, select the Android phone.

## Check a change

```sh
flutter analyze
flutter test
```

The widget test checks that the app opens on Home and switches between tabs. To report a bug, include the Android version, steps to reproduce and expected result in a [GitHub issue](https://github.com/neoKuldeep/ReelBeli/issues). Remove tokens and personal details from logs first.

## License

[MIT](LICENSE) · Copyright 2026 [Kuldeep Nath](https://github.com/neoKuldeep)
