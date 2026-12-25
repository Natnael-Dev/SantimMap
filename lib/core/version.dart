import 'dart:ffi' show Abi;

/// The same as in pubspec.yaml; a test compares them.
const appVersion = '1.2.0';

/// The web page that compares this version with the newest one. The app has no
/// internet permission, so the browser does the asking. What follows the # stays
/// in the browser and is never sent to a server.
String updatePage({required bool am, String version = appVersion}) =>
    'https://natnael-dev.github.io/SantimMap/update/#v=$version&file=${Abi.current() == Abi.androidArm ? 'arm32' : 'arm64'}&lang=${am ? 'am' : 'en'}';
