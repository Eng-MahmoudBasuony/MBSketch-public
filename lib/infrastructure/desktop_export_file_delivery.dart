import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';

import '../features/export_session/domain/export_delivery_result.dart';
import 'export_cancellation.dart';

/// Selection does not create or truncate the target. A completed sibling copy
/// replaces the destination only after its source stream and flush succeed.
Future<({Uri? location, Object? cleanupError})> saveDesktopExportFile({
  required String sourcePath,
  required String fileName,
  required String mimeType,
  String? initialDirectory,
  ExportCancellation? cancellation,
}) async {
  cancellation?.check();
  if (Platform.isMacOS) {
    // NSSavePanel grants the selected file, not arbitrary parent-folder writes.
    // Foundation coordinates same-volume replacement under that lease.
    final result =
        await const MethodChannel('miguelruivo.flutter.plugins.filepicker')
            .invokeMapMethod<String, dynamic>('saveExportFile', {
              'sourcePath': sourcePath,
              'fileName': fileName,
              'fileType': mimeType,
              'initialDirectory': initialDirectory,
            });
    if (result == null) return (location: null, cleanupError: null);
    final path = result['path'];
    if (path is! String || path.isEmpty) {
      throw PlatformException(
        code: 'invalid_export_destination',
        message: 'Native export delivery returned no destination.',
      );
    }
    // The callback follows the native commit. Do not reinterpret a late cancel
    // as a failed save after the destination already exists.
    return (location: Uri.file(path), cleanupError: result['cleanupError']);
  }
  final extension = fileName.split('.').last;
  final path = (await FileSelectorPlatform.instance.getSaveLocation(
    options: SaveDialogOptions(
      suggestedName: fileName,
      initialDirectory: initialDirectory,
    ),
    acceptedTypeGroups: [
      XTypeGroup(extensions: [extension]),
    ],
  ))?.path;
  if (path == null) return (location: null, cleanupError: null);
  cancellation?.check();
  final source = File(sourcePath), destination = File(path);
  if (source.absolute.path == destination.absolute.path) {
    throw FileSystemException(
      'Choose a destination outside the temporary export.',
      path,
    );
  }
  final cleanupError = await copyExportFile(
    source: source,
    destination: destination,
    cancellation: cancellation,
    ownedSourceDirectory: source.parent,
  );
  return (location: Uri.file(path), cleanupError: cleanupError);
}

/// This contract uses only [File.openRead], not whole-file bytes. Keeping it
/// separate from the picker permits real filesystem/failure-boundary tests.
Future<Object?> copyExportFile({
  required File source,
  required File destination,
  ExportCancellation? cancellation,
  Directory? ownedSourceDirectory,
}) async {
  cancellation?.check();
  if (ownedSourceDirectory != null) {
    await _validateDestination(destination, ownedSourceDirectory);
  }
  final staging = await destination.parent.createTemp('.mbsketch-export-');
  Object? primaryError, cleanupError;
  StackTrace? primaryStack;
  try {
    final staged = File('${staging.path}/output');
    final sink = staged.openWrite();
    Object? transferError;
    try {
      await sink.addStream(
        source.openRead().map((chunk) {
          cancellation?.check();
          return chunk;
        }),
      );
      await sink.flush();
    } catch (error) {
      transferError = error;
      rethrow;
    } finally {
      try {
        await sink.close();
      } catch (_) {
        if (transferError == null) rethrow;
      }
    }
    cancellation?.check();
    await staged.rename(destination.path);
  } catch (error, stack) {
    primaryError = error;
    primaryStack = stack;
  } finally {
    try {
      await staging.delete(recursive: true);
    } catch (error) {
      cleanupError = error;
    }
  }
  if (primaryError != null) {
    if (cleanupError != null) {
      throw ExportDeliveryFailure(primaryError, cleanupError);
    }
    Error.throwWithStackTrace(primaryError, primaryStack!);
  }
  return cleanupError;
}

Future<void> _validateDestination(
  File destination,
  Directory ownedSourceDirectory,
) async {
  var root = await ownedSourceDirectory.resolveSymbolicLinks();
  final parent = await destination.parent.resolveSymbolicLinks();
  var path =
      '$parent${Platform.pathSeparator}${destination.uri.pathSegments.last}';
  if (await FileSystemEntity.type(destination.path, followLinks: false) !=
      FileSystemEntityType.notFound) {
    path = await destination.resolveSymbolicLinks();
  }
  if (Platform.isWindows) {
    root = root.toLowerCase();
    path = path.toLowerCase();
  }
  if (path == root || path.startsWith('$root${Platform.pathSeparator}')) {
    throw FileSystemException(
      'Choose a destination outside the temporary export.',
      destination.path,
    );
  }
}
