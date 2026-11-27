import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/export_session/domain/export_artifact.dart';
import 'package:mbsketch/features/export_session/domain/export_delivery_result.dart';
import 'package:mbsketch/infrastructure/export_cancellation.dart';
import 'package:mbsketch/infrastructure/file_picker_memory.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _Picker extends FilePickerPlatform {
  int saves = 0;
  Object? failure;
  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    saves++;
    expect(fileName, 'video.mp4');
    expect(bytes, [1, 2, 3]);
    if (failure != null) throw failure!;
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Picker picker;
  setUp(() {
    final previousPicker = FilePickerPlatform.instance;
    final previousPreferences = SharedPreferencesAsyncPlatform.instance;
    picker = _Picker();
    FilePickerPlatform.instance = picker;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() {
      FilePickerPlatform.instance = previousPicker;
      SharedPreferencesAsyncPlatform.instance = previousPreferences;
    });
  });

  test(
    'browser normal return means download initiation; native null means cancel',
    () async {
      final artifact = MemoryExportArtifact(Uint8List.fromList([1, 2, 3]));
      final memory = FilePickerMemory();
      final result = await memory.saveArtifact(
        fileName: 'video.mp4',
        artifact: artifact,
        mimeType: 'video/mp4',
        format: 'mp4',
      );
      expect(
        result.kind,
        kIsWeb
            ? ExportDeliveryKind.downloadStarted
            : ExportDeliveryKind.cancelled,
      );
      expect(await memory.lastExportFormat(), kIsWeb ? 'mp4' : null);
      expect(artifact.bytes, [
        1,
        2,
        3,
      ], reason: 'Delivery borrows bytes; the session releases them.');
      await artifact.dispose();
      expect(artifact.bytes, isNull);
    },
  );

  test('failed browser/native handoff preserves the transport error', () async {
    final failure = StateError('platform handoff failed');
    picker.failure = failure;
    final artifact = MemoryExportArtifact(Uint8List.fromList([1, 2, 3]));
    await expectLater(
      FilePickerMemory().saveArtifact(
        fileName: 'video.mp4',
        artifact: artifact,
        mimeType: 'video/mp4',
      ),
      throwsA(same(failure)),
    );
    await artifact.dispose();
  });

  test(
    'cancelled attempt cannot open a platform save/download operation',
    () async {
      final cancellation = ExportCancellation()..cancel();
      final artifact = MemoryExportArtifact(Uint8List.fromList([1, 2, 3]));
      await expectLater(
        FilePickerMemory().saveArtifact(
          fileName: 'video.mp4',
          artifact: artifact,
          mimeType: 'video/mp4',
          cancellation: cancellation,
        ),
        throwsA(isA<ExportCancelled>()),
      );
      expect(picker.saves, 0);
      await artifact.dispose();
    },
  );
}
