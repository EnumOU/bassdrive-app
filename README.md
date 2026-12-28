<img src="assets/icon/icon.png" width="80" height="80" alt="">

# Bassdrive Radio

Listen to Bassdrive live or explore the drum and bass archive. The player runs on Android, iPhone, iPad, macOS, Windows, Linux and the web.

[Listen on the web](https://radio.maido.io/) · [Bassdrive](https://www.bassdrive.com/)

## Finding a show

The schedule shows current and upcoming broadcasts in your time zone. Tap a show to open its archive, or use **Latest** to see new episodes across the week. Follow shows for quick access, save favourite episodes and resume a set from the place you stopped listening.

On supported devices, keep episodes for offline listening and use the system media controls. Optional sync uses a personal recovery phrase. Keep it private and out of bug reports.

## Feedback

[Send feedback privately](https://enum.ee/feedback.html?app=bassdrive) · [Support our work](https://enum.ee/contribute.html)

Choose **Send feedback** in Settings or the Mac Help menu to open the form in your browser. Leave out passwords, recovery phrases and other sensitive information.

**Donate** in the sidebar or on the live Radio screen opens PayPal for a donation directly to Bassdrive. **Support our work** goes to Enum for developing the player.

## Build from source

Use Flutter 3.47.8 and the SDK for the platform you want to run. The project includes a [mise configuration](mise.toml) for Flutter. Apple builds require Xcode and CocoaPods. The Android project uses Java 17 and NDK 28.2.13676358.

```sh
flutter pub get --enforce-lockfile
flutter devices
flutter run -d chrome
```

Replace `chrome` with another available device ID to run a native build. For an iOS device, select your own development team and app identifier in Xcode. CarPlay on a physical device requires a provisioning profile with CarPlay Audio. The Mac updater remains inactive when no feed is configured.

## Tests

```sh
flutter analyze
flutter test
node --experimental-strip-types --test test/sw.test.ts
```

The service worker test uses Node.js 22.6 or later. It checks offline access and cache preservation during upgrades.

## Project structure

[lib](lib) contains the Flutter interface and playback, storage and sync services. Native integrations live in the platform directories. The [web client](web) includes an offline service worker. [Tests](test) use local fixtures.

## License

The project retains its [MIT license](LICENSE). The bundled Big Shoulders and Instrument Sans fonts each include a SIL Open Font License in [assets/google_fonts](assets/google_fonts). The [Bassdrive logo](https://www.bassdrive.com/), including the equalizer used on the app icons and sleeves, remains the property of its owner. The MIT license does not grant rights to the station’s branding, streams or recordings.
