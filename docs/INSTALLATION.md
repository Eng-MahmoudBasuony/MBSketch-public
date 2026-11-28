# Installation and platform guide

The [GitHub releases page](https://github.com/Eng-MahmoudBasuony/MBSketch-public/releases)
provides versioned source downloads. There are currently no official installers
or app-store downloads. To run the editor, download the source archive or
clone the repository and follow the instructions for your platform.

## Get the source

Install Flutter 3.47.9, then run:

```sh
git clone https://github.com/Eng-MahmoudBasuony/MBSketch-public.git
cd MBSketch-public
flutter pub get
flutter doctor
flutter devices
```

If you download an archive, extract it and run the Flutter commands from
the directory containing `pubspec.yaml`.

## macOS

macOS is the primary tested platform. Install Xcode and its command-line tools,
then install CMake with `brew install cmake`. The first native build downloads
a pinned OpenCV source tree. Run `flutter run -d macos` to open the editor or
`flutter build macos --release` to build an application bundle. The bundle is
written to `build/macos/Build/Products/Release/MBSketch.app`.

## Web

Install Chrome and run `flutter run -d chrome` to open the editor locally.
Use `flutter build web --release` to produce the site in `build/web/`.
Serve that directory through a web server to open the built version.
The web build has separate browser checks. Transparent ProRes MOV export uses
the native encoder.

## Windows, Linux, Android, and iOS

These targets have project files in the repository. The commands below are
for local evaluation. Runtime behavior and export support need further testing.

| Target | Setup | Run | Build |
| --- | --- | --- | --- |
| Windows | [Flutter Windows setup](https://docs.flutter.dev/platform-integration/windows/setup), including Visual Studio with Desktop development with C++ | `flutter run -d windows` | `flutter build windows --release` |
| Linux | [Flutter Linux setup](https://docs.flutter.dev/platform-integration/linux/setup), including the native toolchain and GTK development packages | `flutter run -d linux` | `flutter build linux --release` |
| Android | [Flutter Android setup](https://docs.flutter.dev/platform-integration/android/setup), Android SDK, and an emulator or connected device | `flutter run -d <device-id>` | `flutter build apk --debug` creates a locally installable test APK |
| iOS | [Flutter iOS setup](https://docs.flutter.dev/platform-integration/ios/setup) on a Mac, with Xcode and a simulator or configured device signing | `flutter run -d <device-id>` | `flutter build ios --simulator` builds for the simulator |

Use the ID reported by `flutter devices` for a mobile target. For Android,
with a device connected, use `flutter install --debug -d <device-id>` to
install the debug build. iOS installation on a physical device requires
signing through Xcode. The simulator build runs on the Mac.
