import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A reviewed rendering environment selects one strict reference for each UI
/// image. Other references are never tried when the selected image differs.
class UiGoldenProfile {
  UiGoldenProfile._(
    this.id,
    this._references,
    this._referenceHashes,
    this._fontHashes,
  );

  final String id;
  final Map<String, String> _references, _referenceHashes, _fontHashes;

  factory UiGoldenProfile.select(
    Map<String, dynamic> manifest,
    Map<String, String> environment,
  ) {
    if (manifest['schemaVersion'] != 1) {
      throw const FormatException('Unsupported UI golden manifest schema.');
    }
    final renderer = _strings(manifest['renderer']);
    for (final key in const [
      'frameworkVersion',
      'frameworkRevision',
      'engineRevision',
      'engineContentHash',
      'dartSdkVersion',
    ]) {
      if (renderer[key] == null || renderer[key] != environment[key]) {
        throw StateError(
          'Unqualified UI golden renderer $key: ${environment[key]}',
        );
      }
    }
    final masters = manifest['masters'] as Map<String, dynamic>;
    if (masters.isEmpty) {
      throw const FormatException('UI golden masters must not be empty.');
    }
    final hashes = <String, String>{};
    Map<String, String> references(Object? records) {
      final result = <String, String>{};
      for (final entry in (records as Map<String, dynamic>).entries) {
        final record = _strings(entry.value);
        final path = record['path']!, hash = record['sha256']!;
        if (!RegExp(r'^[\w-]+\.png$').hasMatch(entry.key) ||
            path.split('/').last != entry.key ||
            !RegExp(r'^[A-Za-z0-9_-]+(?:/[A-Za-z0-9_-]+)*\.png$')
                .hasMatch(path) ||
            !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
          throw FormatException('Invalid UI golden reference: ${entry.key}');
        }
        if (hashes.containsKey(path) && hashes[path] != hash) {
          throw FormatException('Conflicting UI golden hashes: $path');
        }
        hashes[path] = hash;
        result[entry.key] = path;
      }
      return result;
    }

    final originalPaths = references(masters);
    if (originalPaths.entries.any((entry) => entry.key != entry.value)) {
      throw const FormatException(
        'UI golden masters must keep original paths.',
      );
    }
    final ids = <String>{};
    String? selectedId;
    Map<String, String>? selectedPaths;
    final fonts = _strings(manifest['fontAssets']);
    if (fonts.isEmpty ||
        fonts.values.any((hash) => !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash))) {
      throw const FormatException('UI golden font hashes must be declared.');
    }
    for (final value in manifest['profiles'] as List<dynamic>) {
      final profile = value as Map<String, dynamic>;
      final id = profile['id'] as String;
      if (id.isEmpty || !ids.add(id)) {
        throw const FormatException('UI golden profile IDs must be unique.');
      }
      final target = _strings(profile['environment']);
      if (target.length != 3 ||
          !target.keys.toSet().containsAll(const [
            'operatingSystem',
            'osVersion',
            'architecture',
          ])) {
        throw FormatException('Incomplete UI golden environment: $id');
      }
      final paths = references(profile['references']);
      if (paths.length != masters.length ||
          !paths.keys.toSet().containsAll(masters.keys)) {
        throw FormatException('UI golden profile must cover every master: $id');
      }
      if (target.entries.every(
        (entry) => environment[entry.key] == entry.value,
      )) {
        if (selectedId != null) {
          throw const FormatException('Ambiguous UI golden render profile.');
        }
        selectedId = id;
        selectedPaths = paths;
      }
    }
    if (selectedId == null) {
      throw StateError(
        'Unqualified UI golden environment: $environment. '
        'Requalify OS/SDK changes; supported profiles: ${ids.join(', ')}',
      );
    }
    return UiGoldenProfile._(
      selectedId,
      Map.unmodifiable(selectedPaths!),
      Map.unmodifiable(hashes),
      Map.unmodifiable(fonts),
    );
  }

  String referencePath(String relativeGolden) {
    final match = RegExp(r'^(\.\./)?goldens/([^/]+\.png)$')
        .firstMatch(relativeGolden);
    final path = match == null ? null : _references[match.group(2)];
    if (path == null) {
      throw ArgumentError.value(
        relativeGolden,
        'relativeGolden',
        'Unreviewed UI golden',
      );
    }
    return '${match!.group(1) ?? ''}goldens/$path';
  }

  /// Validate all reviewed references, including original masters. Replacing
  /// image bytes without changing their declared hash fails this check.
  Future<void> verifyReferenceFiles(Directory goldens) async {
    for (final entry in _referenceHashes.entries) {
      final file = File.fromUri(goldens.uri.resolve(entry.key));
      if (!await file.exists()) {
        throw StateError('Missing UI golden reference: ${file.path}');
      }
      if (sha256.convert(await file.readAsBytes()).toString() != entry.value) {
        throw StateError('Unreviewed UI golden bytes: ${file.path}');
      }
    }
  }

  Future<void> verifyFontAssets(AssetBundle bundle) async {
    for (final entry in _fontHashes.entries) {
      final data = await bundle.load(entry.key);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      if (sha256.convert(bytes).toString() != entry.value) {
        throw StateError('Unqualified UI golden font bytes: ${entry.key}');
      }
    }
  }
}

Map<String, String> _strings(Object? value) =>
    Map<String, String>.from(value as Map<String, dynamic>);

Future<void>? _initialization;
UiGoldenProfile? _profile;
Object? _profileError;
StackTrace? _profileErrorStack;

/// Cache the observed environment once per test process. No nested Flutter CLI
/// invocation is needed: the loaded Flutter package locates its SDK metadata.
/// Qualification errors are reported by each golden assertion so that unrelated
/// behavior tests remain runnable on hosts without a reviewed rendering profile.
Future<void> initializeUiGoldenProfile() =>
    _initialization ??= _prepareProfile();

Future<void> _prepareProfile() async {
  try {
    await _initialize();
  } catch (error, stack) {
    _profileError = error;
    _profileErrorStack = stack;
  }
}

/// Read the running VM target rather than the host CPU (which may use Rosetta).
String uiGoldenRuntimeArchitecture(String runtimeVersion) {
  final target = RegExp(r'\bon "macos_(arm64|x64)"$')
      .firstMatch(runtimeVersion.trim());
  if (target == null) {
    throw StateError('Unqualified UI golden Dart target: $runtimeVersion');
  }
  return target.group(1)!;
}

Future<void> _initialize() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb || !Platform.isMacOS) {
    throw StateError(
      'Unqualified UI golden OS: ${kIsWeb ? 'web' : Platform.operatingSystem}',
    );
  }
  final packageConfig = File('.dart_tool/package_config.json').absolute;
  final configuration =
      jsonDecode(await packageConfig.readAsString()) as Map<String, dynamic>;
  final flutterPackages = (configuration['packages'] as List<dynamic>).where(
    (value) => (value as Map<String, dynamic>)['name'] == 'flutter',
  );
  if (flutterPackages.length != 1) {
    throw StateError('Cannot locate the loaded Flutter SDK package.');
  }
  final flutter = Directory.fromUri(
    packageConfig.uri.resolve(
      (flutterPackages.single as Map<String, dynamic>)['rootUri'] as String,
    ),
  );
  final sdk = jsonDecode(
    await File.fromUri(
      flutter.uri.resolve('../../bin/cache/flutter.version.json'),
    ).readAsString(),
  ) as Map<String, dynamic>;
  if (!Platform.version.startsWith('${sdk['dartSdkVersion']} ')) {
    throw StateError('Running Dart VM does not match Flutter SDK metadata.');
  }
  final version = await Process.run('/usr/bin/sw_vers', ['-productVersion']);
  if (version.exitCode != 0) {
    throw StateError('Cannot read UI golden OS version: ${version.stderr}');
  }
  final environment = <String, String>{
    for (final key in const [
      'frameworkVersion',
      'frameworkRevision',
      'engineRevision',
      'engineContentHash',
      'dartSdkVersion',
    ])
      key: sdk[key] as String,
    'operatingSystem': Platform.operatingSystem,
    'osVersion': '${version.stdout}'.trim(),
    'architecture': uiGoldenRuntimeArchitecture(Platform.version),
  };
  final manifest = jsonDecode(
    await File('test/goldens/ui_render_profiles.json').readAsString(),
  ) as Map<String, dynamic>;
  final profile = UiGoldenProfile.select(manifest, environment);
  await profile.verifyReferenceFiles(Directory('test/goldens'));
  await profile.verifyFontAssets(rootBundle);
  _profile = profile;
}

Matcher matchesUiGoldenFile(String relativeGolden) {
  final error = _profileError;
  if (error != null) Error.throwWithStackTrace(error, _profileErrorStack!);
  final profile = _profile;
  if (profile == null) {
    throw StateError('Call initializeUiGoldenProfile in setUpAll first.');
  }
  return matchesGoldenFile(profile.referencePath(relativeGolden));
}
