/// Builds and checks the two release files. It publishes nothing and never
/// reads the key: Gradle does that, from android/key.properties.
///
///   dart run tool/release.dart
///
/// It stops when anything is wrong, above all when the key is not the one that
/// signed the versions people already have. Those people could not update.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// The certificate of every published version since 1.1.0. It is public.
const signer = '2373cf16cfdd127759605db437a2d12754275b68a2e5cafe81a23dcebcea9a91';
const appId = 'app.santimmap';
const abis = {'armeabi-v7a': ('arm32', 1000), 'arm64-v8a': ('arm64', 2000)};

Never stop(String why) {
  stderr.writeln('\nSTOPPED: $why\nNothing was published.');
  exit(1);
}

Future<String> run(String cmd, List<String> args, {bool show = false}) async {
  stdout.writeln('> ${[cmd.split(RegExp(r'[\\/]')).last, ...args].join(' ')}');
  final p = await Process.start(cmd, args, runInShell: Platform.isWindows);
  final out = StringBuffer();
  await Future.wait([
    for (final s in [p.stdout, p.stderr])
      s.transform(const Utf8Decoder(allowMalformed: true)).forEach((x) {
        out.write(x);
        if (show) stdout.write(x);
      }),
  ]);
  if (await p.exitCode != 0) stop('$cmd ${args.first} failed.\n$out');
  return '$out';
}

/// apksigner and aapt2 come with the Android SDK that Flutter already uses.
String sdkTool(String name) {
  final local = File('android/local.properties');
  final line = local.existsSync() ? local.readAsLinesSync().where((l) => l.startsWith('sdk.dir=')).firstOrNull : null;
  final sdk = line?.substring(8).replaceAll(r'\:', ':').replaceAll(r'\\', r'\') ?? Platform.environment['ANDROID_HOME'] ?? Platform.environment['ANDROID_SDK_ROOT'];
  final tools = sdk == null ? null : Directory('$sdk/build-tools');
  if (tools == null || !tools.existsSync()) stop('No Android SDK build-tools found. Set ANDROID_HOME.');
  final all = tools.listSync().whereType<Directory>().map((d) => d.path).toList()..sort();
  final end = !Platform.isWindows
      ? ''
      : name == 'apksigner'
      ? '.bat'
      : '.exe';
  return all.map((d) => '$d/$name$end').lastWhere((f) => File(f).existsSync(), orElse: () => stop('$name is not in ${tools.path}.'));
}

Future<void> main() async {
  final version = RegExp(r'^version: (\d+\.\d+\.\d+)\+(\d+)$', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync()) ?? stop('No version in pubspec.yaml.');
  final name = version[1]!, code = int.parse(version[2]!);
  if (!File('android/key.properties').existsSync()) stop('android/key.properties is missing. Use the key that signed 1.1.0. Never make a new one for a release.');
  if ((await run('git', ['status', '--porcelain'])).trim().isNotEmpty) stop('There are changes that are not committed.');
  if ((await run('git', ['ls-remote', '--tags', 'origin', 'refs/tags/v$name'])).trim().isNotEmpty) stop('v$name exists already. Raise the version.');
  // Android refuses a number that is not higher than the one people have.
  await run('git', ['fetch', '--tags', 'origin']);
  for (final tag in (await run('git', ['tag', '--list', 'v*'])).trim().split('\n').map((t) => t.trim()).where((t) => t.isNotEmpty)) {
    final had = RegExp(r'^version: \S+\+(\d+)', multiLine: true).firstMatch(await run('git', ['show', '$tag:pubspec.yaml']))?[1];
    if (had != null && int.parse(had) >= code) stop('$tag has number $had already. The number after + in pubspec.yaml must be higher than $had.');
  }
  final commit = (await run('git', ['rev-parse', 'HEAD'])).trim();

  await run('flutter', ['pub', 'get', '--enforce-lockfile']);
  await run('dart', ['format', '--output=none', '--set-exit-if-changed', 'lib', 'test', 'tool']);
  await run('flutter', ['analyze']);
  await run('flutter', ['test'], show: true);
  // One file for each kind of phone. A single file for all would carry a lower
  // version number than the ones people have, and Android would refuse it.
  await run('flutter', ['build', 'apk', '--release', '--split-per-abi', '--target-platform', 'android-arm,android-arm64'], show: true);

  final signerTool = sdkTool('apksigner'), aapt = sdkTool('aapt2');
  final out = Directory('dist/v$name');
  if (out.existsSync()) stop('${out.path} exists already. Look at it and remove it first.');
  final sums = StringBuffer(), ready = <(File, String)>[];
  for (final MapEntry(key: abi, value: (short, base)) in abis.entries) {
    final apk = File('build/app/outputs/flutter-apk/app-$abi-release.apk');
    if (!apk.existsSync()) stop('${apk.path} was not built.');
    final certs = {
      for (final m in RegExp(r'certificate SHA-256 digest: ([0-9a-f]{64})').allMatches(await run(signerTool, ['verify', '--verbose', '--print-certs', apk.path]))) m[1],
    };
    if (certs.length != 1 || certs.single != signer) stop('$short is signed with another key: $certs.\nPeople who have SantimMap could not update.');
    final about = await run(aapt, ['dump', 'badging', apk.path]);
    if (!about.contains("package: name='$appId' versionCode='${base + code}' versionName='$name'")) stop('$short has the wrong name or version:\n${about.split('\n').first}');
    if (about.contains('application-debuggable')) stop('$short can be debugged.');
    final net = RegExp(r'android\.permission\.(INTERNET|ACCESS_NETWORK_STATE)').firstMatch(about);
    if (net != null) stop('$short asks for ${net[0]}.');
    final sum = sha256.convert(apk.readAsBytesSync()), file = 'SantimMap-$name-$short.apk';
    sums.write('$sum  $file\n');
    ready.add((apk, file));
  }
  out.createSync(recursive: true);
  for (final (apk, file) in ready) {
    apk.copySync('${out.path}/$file');
  }
  File('${out.path}/SHA256SUMS.txt').writeAsStringSync('$sums');
  final again = await run('git', ['rev-parse', 'HEAD']);
  if (again.trim() != commit) stop('The commit changed while building.');

  stdout.writeln(
    '''

READY in ${out.path}, from commit $commit
$sums
Install the arm64 file over the old version on a phone first. Then publish:

gh release create v$name ${ready.map((r) => '${out.path}/${r.$2}').join(' ')} ${out.path}/SHA256SUMS.txt --target $commit --title "SantimMap $name" --notes-file docs/releases/$name.md''',
  );
}
