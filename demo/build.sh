#!/usr/bin/env bash
# Builds the real app for the landing page: lib/ as it is, plus demo.dart.
# Needs Flutter 3.38.10. Run it again after the app changes, then commit site/app.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
cp -r "$root"/{lib,assets,pubspec.yaml,pubspec.lock,LICENSE.md} "$work"
cp "$root/demo/demo.dart" "$work/lib/demo.dart"
cd "$work"

# One change per line; each must be found, or the build stops.
change() { grep -qF "$2" "$1" || { echo "demo/build.sh: not found in $1: $2" >&2; exit 1; }; F="$2" T="$3" perl -0pi -e 's/\Q$ENV{F}\E/$ENV{T}/g' "$1"; }
change lib/main.dart 'debugShowCheckedModeBanner: false,' 'debugShowCheckedModeBanner: false, scrollBehavior: const PhoneScroll(),'
change lib/main.dart "import 'core/ledger.dart';" "import 'core/ledger.dart'; import 'demo.dart' show PhoneScroll;"
change lib/main.dart 'dark: false, clear: store.glass))' 'dark: false, clear: store.glass)).copyWith(platform: TargetPlatform.android)'
change lib/main.dart 'dark: true, clear: store.glass))' 'dark: true, clear: store.glass)).copyWith(platform: TargetPlatform.android)'
# Text the app's fonts lack must not be fetched from Google.
change pubspec.yaml '    - family: Ethiopic' '    - family: Roboto
      fonts:
        - asset: assets/fonts/Instrument-400.ttf
    - family: Ethiopic'
# A browser cannot make the encrypted file, so the demo says that needs the phone.
cat > lib/core/backup.dart <<'D'
import 'dart:typed_data';
const minPassword = 8;
class WrongPassword implements Exception {}
Future<Uint8List> encryptBackup(Map<String, Object?> data, String password) async => Uint8List(0);
Future<Map<String, Object?>> decryptBackup(Uint8List file, String password) async => throw const FormatException();
D

flutter pub add sqflite_common_ffi_web:1.0.1+1 sqflite_common sqflite_common_ffi:2.3.5 sqlite3:2.8.0 >/dev/null
flutter create . --platforms web --project-name santimmap >/dev/null
flutter build web --release -t lib/demo.dart --no-web-resources-cdn --no-source-maps --pwa-strategy=none -O4

curl -fsSLo build/web/sqlite3.wasm https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-2.8.0/sqlite3.wasm
echo '2452f0228ea8a64918d22810eaa86a55d5a173e23077f1891681ea46794f00a1  build/web/sqlite3.wasm' | sha256sum -c -

out=$root/site/app
rm -rf "$out"; mkdir -p "$out/canvaskit/chromium"
cp -r build/web/{main.dart.js,flutter.js,sqlite3.wasm,assets} "$out"
cp build/web/canvaskit/canvaskit.{js,wasm} "$out/canvaskit"
cp build/web/canvaskit/chromium/canvaskit.{js,wasm} "$out/canvaskit/chromium"
grep -o '{"engineRevision.*}' build/web/flutter_bootstrap.js | head -1
du -sh "$out"
