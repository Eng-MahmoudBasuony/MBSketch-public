import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/images/app_image.dart';

const _svg =
    '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="10">'
    '<rect width="20" height="10" fill="#1976d2"/></svg>';

// Controlled transport: no real network and no dependency on third-party
// failure reporting. The separate corrupt-raster test checks error ownership.
class _Client implements HttpClient {
  final requests = <String, String>{};
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _Request(requests);
  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Headers implements HttpHeaders {
  _Headers(this.values);
  final Map<String, String> values;
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name] = value.toString();
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) =>
      add(name, value);
  @override
  void forEach(void Function(String, List<String>) action) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Request implements HttpClientRequest {
  _Request(Map<String, String> requests) : headers = _Headers(requests);
  @override
  final HttpHeaders headers;
  @override
  Future<HttpClientResponse> close() async => _Response();
  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  final _data = utf8.encode(_svg);
  @override
  int get statusCode => 200;
  @override
  String get reasonPhrase => 'OK';
  @override
  int get contentLength => _data.length;
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => false;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  HttpHeaders get headers => _Headers({});
  @override
  List<RedirectInfo> get redirects => [];
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(_data).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Images extends CachingAssetBundle {
  _Images(this.png);
  final Uint8List png;
  @override
  Future<ByteData> load(String key) async {
    if (key == 'fixture.png') return ByteData.sublistView(png);
    if (key == 'fixture.svg') {
      return ByteData.sublistView(Uint8List.fromList(utf8.encode(_svg)));
    }
    return rootBundle.load(key);
  }
}

Widget _host(Widget child) => MaterialApp(
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: Center(child: child),
  ),
);

Future<void> _decoded(WidgetTester tester) async {
  // Codec/file/SVG work completes outside the fake clock. Bound the wait and
  // pump frames until decoded content or the caller error UI is present.
  for (var attempt = 0; attempt < 50; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
    final raster = find.byType(RawImage);
    if ((raster.evaluate().isNotEmpty &&
            tester.widget<RawImage>(raster).image != null) ||
        find.text('Retry image').evaluate().isNotEmpty ||
        find.text('Network unavailable').evaluate().isNotEmpty) {
      return;
    }
  }
  await tester.pumpAndSettle();
}

void main() {
  late ui.Image image;
  late Uint8List png;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final recorder = ui.PictureRecorder();
    Canvas(
      recorder,
    ).drawRect(const Rect.fromLTWH(0, 0, 20, 10), Paint()..color = Colors.blue);
    final picture = recorder.endRecording();
    image = await picture.toImage(20, 10);
    picture.dispose();
    png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
        .asUint8List();
  });
  tearDownAll(() => image.dispose());

  testWidgets('raster sources decode with native size, fit and semantics', (
    tester,
  ) async {
    final bundle = _Images(png);
    for (final child in [
      AppImage.memory(
        png,
        width: 80,
        height: 40,
        fit: BoxFit.cover,
        semanticLabel: 'Original artwork',
        matchTextDirection: true,
      ),
      AppImage.asset(
        'fixture.png',
        bundle: bundle,
        width: 80,
        height: 40,
        fit: BoxFit.cover,
        semanticLabel: 'Original artwork',
        matchTextDirection: true,
      ),
    ]) {
      await tester.pumpWidget(_host(child));
      await _decoded(tester);
      final raw = tester.widget<RawImage>(find.byType(RawImage));
      expect(raw.image, isNotNull);
      expect(tester.getSize(find.byType(Image)), const Size(80, 40));
      expect(raw.fit, BoxFit.cover);
      expect(raw.filterQuality, FilterQuality.medium);
      expect(raw.matchTextDirection, isTrue);
      expect(find.bySemanticsLabel('Original artwork'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('native file decode uses the same bytes and resize cache', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync(
      'mbsketch-image-test-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/image.png')..writeAsBytesSync(png);
    await tester.pumpWidget(
      _host(
        AppImage.file(
          file.path,
          width: 40,
          height: 20,
          cacheWidth: 10,
          cacheHeight: 5,
        ),
      ),
    );
    await _decoded(tester);
    final raw = tester.widget<RawImage>(find.byType(RawImage));
    expect(raw.image!.width, 10);
    expect(raw.image!.height, 5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('raw images stay owned by the caller after unmount', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(AppImage.raw(image: image, width: 80, height: 40)),
    );
    final raw = tester.widget<RawImage>(find.byType(RawImage));
    expect(identical(raw.image, image), isTrue);
    expect(raw.filterQuality, FilterQuality.low);
    await tester.pumpWidget(const SizedBox());
    expect(await tester.runAsync(() => image.toByteData()), isNotNull);
  });

  testWidgets('SVG asset, bytes and text retain color, RTL and accessibility', (
    tester,
  ) async {
    final bundle = _Images(png);
    const filter = ColorFilter.mode(Colors.teal, BlendMode.srcIn);
    for (final child in [
      AppImage.svgAsset(
        'fixture.svg',
        bundle: bundle,
        width: 80,
        height: 40,
        matchTextDirection: true,
        semanticsLabel: 'Vector artwork',
        colorFilter: filter,
      ),
      AppImage.svgMemory(
        Uint8List.fromList(utf8.encode(_svg)),
        width: 80,
        height: 40,
        matchTextDirection: true,
        semanticsLabel: 'Vector artwork',
        colorFilter: filter,
      ),
      const AppImage.svgString(
        _svg,
        width: 80,
        height: 40,
        matchTextDirection: true,
        semanticsLabel: 'Vector artwork',
        colorFilter: filter,
      ),
    ]) {
      await tester.pumpWidget(_host(child));
      await _decoded(tester);
      final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
      expect(svg.fit, BoxFit.contain);
      expect(svg.colorFilter, filter);
      expect(svg.matchTextDirection, isTrue);
      expect(find.bySemanticsLabel('Vector artwork'), findsOneWidget);
      expect(tester.getSize(find.byType(SvgPicture)), const Size(80, 40));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('broken raster data exposes the caller error UI', (tester) async {
    Object? receivedError;
    await tester.pumpWidget(
      _host(
        AppImage.memory(
          Uint8List.fromList([0, 1, 2]),
          errorBuilder: (_, error, _) {
            receivedError = error;
            return const Text('Retry image');
          },
        ),
      ),
    );
    await _decoded(tester);
    expect(receivedError, isNotNull);
    expect(find.text('Retry image'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'raster network failures retain headers and loading/error handlers',
    (tester) async {
      Object? receivedError;
      await tester.pumpWidget(
        _host(
          AppImage.network(
            'https://invalid.example/art.png',
            headers: const {'X-Test': 'preserved'},
            errorBuilder: (_, error, _) {
              receivedError = error;
              return const Text('Network unavailable');
            },
            loadingBuilder: (_, child, _) => child,
          ),
        ),
      );
      final native = tester.widget<Image>(find.byType(Image));
      expect((native.image as NetworkImage).headers, {'X-Test': 'preserved'});
      expect(native.loadingBuilder, isNotNull);
      await _decoded(tester);
      expect(receivedError, isNotNull);
      expect(find.text('Network unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SVG network transport receives headers and renders valid bytes',
    (tester) async {
      final client = _Client();
      await HttpOverrides.runZoned(() async {
        await tester.pumpWidget(
          _host(
            const AppImage.svgNetwork(
              'https://controlled.example/art.svg',
              headers: {'X-Test': 'preserved'},
              semanticsLabel: 'Network vector',
              width: 80,
              height: 40,
            ),
          ),
        );
        await _decoded(tester);
        expect(client.requests['X-Test'], 'preserved');
        expect(find.bySemanticsLabel('Network vector'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }, createHttpClient: (_) => client);
    },
  );
}
