import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_profiles/domain/design_profile.dart';
import 'package:mbsketch/features/design_profiles/application/design_profiles_cubit.dart';
import 'package:mbsketch/features/design_profiles/infrastructure/design_profiles_store.dart';
import 'package:mbsketch/features/design_profiles/infrastructure/design_profiles_store_io.dart';
import 'package:mbsketch/features/script_studio/domain/studio_design.dart';

Uint8List profilePng() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGPQKFn2HwAETAJCh5qHyAAAAABJRU5ErkJggg==',
);
DesignProfile profile({String id = 'profile', String name = 'Profile'}) =>
    DesignProfile(
      id: id,
      name: name,
      direction: 'Thin ink',
      design: const StudioDesign(style: sketchStudioStyle),
      references: [
        DesignReference(
          name: 'شخصية',
          note: 'Line treatment',
          png: profilePng(),
        ),
      ],
    );

class MemoryProfiles implements DesignProfilesStore {
  List<DesignProfile> values = [];
  bool failRead = false, failWrite = false;
  Completer<void>? gate;
  int writes = 0;
  @override
  Future<List<DesignProfile>> read() async {
    await gate?.future;
    if (failRead) throw StateError('read');
    return values;
  }

  @override
  Future<void> write(List<DesignProfile> profiles) async {
    writes++;
    await gate?.future;
    if (failWrite) throw StateError('write');
    values = profiles;
  }
}

void main() {
  test('portable immutable references round trip with fonts and checksum, without paths', () {
    final bytes = profilePng();
    final reference = DesignReference(name: 'مرجع', png: bytes);
    final p = DesignProfile(id: 'a', name: 'شرح', references: [reference]);
    bytes[0] = 0;
    expect(reference.png[0], 137);
    expect(() => reference.png[0] = 0, throwsUnsupportedError);
    expect(() => p.references.clear(), throwsUnsupportedError);
    final saved = jsonEncode(p.toJson());
    expect(
      jsonEncode(DesignProfile.fromJson(jsonDecode(saved)).toJson()),
      saved,
    );
    expect(saved, isNot(contains('/Users/')));
    final corrupt = reference.toJson()..['sha256'] = 'bad';
    expect(() => DesignReference.fromJson(corrupt), throwsFormatException);
  });
  test('identity follows reference content, note, direction and order, not profile name', () {
    final p = profile();
    expect(p.copyWith(name: 'Renamed').artworkKey, p.artworkKey);
    expect(p.copyWith(direction: 'Different').artworkKey, isNot(p.artworkKey));
    expect(
      p
          .copyWith(
            references: [
              DesignReference(
                name: 'Another',
                note: 'Other',
                png: profilePng(),
              ),
            ],
          )
          .artworkKey,
      isNot(p.artworkKey),
    );
    expect(
      DesignProfile(id: 'old', name: 'Old').artworkKey,
      classicStudioStyle,
    );
  });
  test('validation rejects duplicate, oversized, invalid images and unknown versions', () {
    final p = profile();
    expect(
      () => p.copyWith(references: [...p.references, ...p.references]),
      throwsFormatException,
    );
    expect(() => p.copyWith(name: ''), throwsFormatException);
    expect(
      () => DesignReference(name: 'invalid', png: Uint8List(32)),
      throwsFormatException,
    );
    expect(
      () => DesignProfile.fromJson(p.toJson()..['version'] = 99),
      throwsFormatException,
    );
    expect(
      () => validateDesignCatalog([p, p.copyWith(name: 'Duplicate')]),
      throwsFormatException,
    );
    expect(
      () => validateDesignCatalog([p, profile(id: 'second', name: 'PROFILE')]),
      throwsFormatException,
    );
  });
  test('store round trips and corrupt catalog refuses load without rewriting source', () async {
    final root = await Directory.systemTemp.createTemp('design-profiles-');
    addTearDown(() => root.delete(recursive: true));
    final file = File('${root.path}/catalog.json');
    final store = FileDesignProfilesStore(file);
    expect(await store.read(), isEmpty);
    await store.write([profile()]);
    final snapshot = (await store.read()).single;
    await store.write([]);
    expect(snapshot.references.single.png, profilePng());
    await file.writeAsString('{broken');
    final c = DesignProfilesCubit(store);
    await c.load();
    expect(c.state.failed, true);
    expect(await c.save(profile()), false);
    expect(await file.readAsString(), '{broken');
    await c.close();
    expect(await root.list().length, 1);
  });
  test('load races, write failures, retry and catalog deletion preserve independent snapshots', () async {
    final store = MemoryProfiles()
      ..values = [profile()]
      ..gate = Completer<void>();
    final c = DesignProfilesCubit(store);
    final loading = c.load();
    expect(await c.save(profile(id: 'new', name: 'New')), false);
    store.gate!.complete();
    await loading;
    final snapshot = c.state.profiles.single;
    store.gate = null;
    store.failWrite = true;
    expect(await c.remove(snapshot.id), false);
    expect(c.state.profiles.single, snapshot);
    store.failWrite = false;
    expect(await c.remove(snapshot.id), true);
    expect(c.state.profiles, isEmpty);
    expect(snapshot.references.single.png, profilePng());
    expect(await c.save(profile()), true);
    expect(store.values.length, 1);
    await c.close();
  });
  test('overlapping writes are rejected and close waits for owned outstanding operation', () async {
    final store = MemoryProfiles();
    final c = DesignProfilesCubit(store);
    await c.load();
    store.gate = Completer<void>();
    final saving = c.save(profile());
    expect(await c.save(profile(id: 'second', name: 'Second')), false);
    var closed = false;
    final closing = c.close().then((_) => closed = true);
    expect(closed, false);
    store.gate!.complete();
    expect(await saving, true);
    await closing;
    expect(store.values.single.id, 'profile');
    expect(store.writes, 1);
  });
}
