import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:xml/xml.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart'
    show isSupportedSvgPaintColor;

import 'svg_contours.dart';
import 'svg_style.dart';
import 'local_trace_svg.dart';

/// Resolves the same CSS cascade as animation before handing paint to the SVG
/// compiler (which understands inline declarations, but not stylesheets).
/// The persisted SVG is never rewritten. Unfiltered documents keep the existing
/// compiler; effects compose its vector pictures, without rasterizing artwork.
class SvgPaint {
  SvgPaint(String source, this.warnings)
    : document = XmlDocument.parse(source) {
    final styles = SvgStyles(document, warnings);
    void resolve(XmlElement element, Map<String, String> parent) {
      final values = styles.resolve(element, const {});
      for (final key in ['fill', 'stroke', 'color', 'stop-color']) {
        final value = values[key];
        final paintId = value == null
            ? null
            : RegExp(r'''^url\(\s*["']?#([^\s"')]+)["']?\s*\)$''')
                  .firstMatch(value)
                  ?.group(1);
        final knownServer =
            paintId != null &&
            document.descendants.whereType<XmlElement>().any(
              (e) =>
                  e.getAttribute('id') == paintId &&
                  [
                    'linearGradient',
                    'radialGradient',
                    'pattern',
                  ].contains(e.name.local),
            );
        if (value != null && !knownServer && !isSupportedSvgPaintColor(value)) {
          final attribute = element.getAttribute(key);
          final fallback =
              attribute != null && isSupportedSvgPaintColor(attribute)
              ? attribute
              : parent[key] ??
                    (key == 'color' || key == 'stop-color'
                        ? '#00000000'
                        : 'none');
          values[key] = fallback;
          warn(
            'Unresolved SVG $key: $value. Preserved available paint ($fallback) instead of defaulting to black.',
          );
        } else if (value != null && !knownServer) {
          values[key] = value.toLowerCase();
        }
      }
      for (final child in element.childElements.toList()) {
        resolve(child, {...parent, ...values});
      }
      element.removeAttribute('style');
      for (final entry in values.entries) {
        if (!['style', 'class', 'id'].contains(entry.key) &&
            !entry.key.contains(':') &&
            !element.attributes.any(
              (a) => a.name.local == entry.key && a.name.prefix != null,
            )) {
          element.setAttribute(entry.key, entry.value);
        }
      }
    }

    resolve(document.rootElement, const {});
    for (final style in document.findAllElements('style').toList()) {
      style.parent?.children.remove(style);
    }
  }

  final XmlDocument document;
  final Set<String> warnings;
  final List<ui.Picture> _temporary = [];
  XmlElement get root => document.rootElement;
  String get source => document.toXmlString();

  void warn(String message) {
    if (warnings.add(message)) debugPrint(message);
  }

  // Detailed local traces can exceed the codec's 16-bit paint/path IDs.
  // Batch only our flat filled-path format, preserving every path and its order.
  Future<({ui.Picture picture, ui.Size size})?> _tracedChunks() async {
    if (!{
      'vtracer-0.6.4',
      penTraceVersion,
    }.contains(root.getAttribute('data-mbsketch-trace'))) {
      return null;
    }
    final paths = root.childElements
        .where(
          (p) =>
              !(root.getAttribute('data-mbsketch-trace') == penTraceVersion &&
                  p.name.local == 'defs'),
        )
        .toList();
    if (paths.length < 20000 ||
        paths.any(
          (p) =>
              p.name.local != 'path' ||
              p.childElements.isNotEmpty ||
              p.attributes.any(
                (a) => !{
                  'd',
                  'fill',
                  'transform',
                  'fill-rule',
                  'fill-opacity',
                }.contains(a.name.local),
              ),
        )) {
      return null;
    }
    final width = double.tryParse(root.getAttribute('width') ?? ''),
        height = double.tryParse(root.getAttribute('height') ?? '');
    if (width == null || height == null || width <= 0 || height <= 0) {
      return null;
    }
    final recorder = ui.PictureRecorder(), pictures = <ui.Picture>[];
    final canvas = ui.Canvas(recorder);
    try {
      for (var i = 0; i < paths.length; i += 12000) {
        final chunk = XmlElement(
          root.name,
          root.attributes.map((a) => a.copy()),
          paths.skip(i).take(12000).map((p) => p.copy()),
        );
        final info = await vg.loadPicture(
          SvgStringLoader(chunk.toXmlString()),
          null,
        );
        pictures.add(info.picture);
        canvas.drawPicture(info.picture);
      }
      return (picture: recorder.endRecording(), size: ui.Size(width, height));
    } finally {
      if (recorder.isRecording) recorder.endRecording().dispose();
      for (final p in pictures) {
        p.dispose();
      }
    }
  }

  Future<({ui.Picture picture, ui.Size size})> load() async {
    final traced = await _tracedChunks();
    if (traced != null) return traced;
    for (final element in root.descendants.whereType<XmlElement>()) {
      if (element.getAttribute('filter') != null &&
          element.ancestors.whereType<XmlElement>().any(
            (e) => ['defs', 'symbol'].contains(e.name.local),
          )) {
        warn(
          'SVG filter inside a referenced definition is not supported. The effect was skipped and SourceGraphic was preserved.',
        );
      }
    }
    if (!root.descendants.whereType<XmlElement>().any(
          (e) => e.getAttribute('filter') != null,
        ) &&
        root.getAttribute('filter') == null) {
      final info = await vg.loadPicture(SvgStringLoader(source), null);
      return (picture: info.picture, size: info.size);
    }
    final base = await vg.loadPicture(
      SvgStringLoader(_withoutFilters(root).toXmlString()),
      null,
    );
    try {
      final result = await _node(root, isRoot: true);
      return (picture: result, size: ui.Size(_width, _height));
    } finally {
      base.picture.dispose();
      for (final picture in _temporary) {
        picture.dispose();
      }
      _temporary.clear();
    }
  }

  XmlElement _withoutFilters(XmlElement element) {
    final copy = element.copy();
    for (final e in [copy, ...copy.descendants.whereType<XmlElement>()]) {
      e.removeAttribute('filter');
    }
    return copy;
  }

  ui.Picture _record(void Function(ui.Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(ui.Canvas(recorder));
    final picture = recorder.endRecording();
    _temporary.add(picture);
    return picture;
  }

  String _standalone(XmlElement element, {XmlElement? context}) {
    final svg = XmlElement(XmlName.parts('svg'), [
      XmlAttribute(XmlName.parts('xmlns'), 'http://www.w3.org/2000/svg'),
      XmlAttribute(
        XmlName.parts('xlink', prefix: 'xmlns'),
        'http://www.w3.org/1999/xlink',
      ),
      XmlAttribute(XmlName.parts('width'), '$_viewWidth'),
      XmlAttribute(XmlName.parts('height'), '$_viewHeight'),
    ]);
    // Inherit at the wrapper, never bake inherited paint into definitions:
    // doing that would prevent <use fill="..."> from styling its instance.
    for (final ancestor
        in (context ?? element).ancestors
            .whereType<XmlElement>()
            .toList()
            .reversed) {
      for (final name in {
        ...SvgStyles.inherited,
        'color',
        'font-family',
        'font-size',
        'font-weight',
        'font-style',
        'text-anchor',
      }) {
        final value = ancestor.getAttribute(name);
        if (value != null) svg.setAttribute(name, value);
      }
    }
    for (final defs in root.findElements('defs')) {
      svg.children.add(_withoutFilters(defs));
    }
    svg.children.add(_withoutFilters(element));
    return svg.toXmlString();
  }

  double get _width {
    final view = SvgContours.numbers(root.getAttribute('viewBox'));
    return SvgContours.n(root, 'width', view.length == 4 ? view[2] : 300);
  }

  double get _height {
    final view = SvgContours.numbers(root.getAttribute('viewBox'));
    return SvgContours.n(root, 'height', view.length == 4 ? view[3] : 150);
  }

  double get _viewWidth {
    final view = SvgContours.numbers(root.getAttribute('viewBox'));
    return view.length == 4 ? view[2] : _width;
  }

  double get _viewHeight {
    final view = SvgContours.numbers(root.getAttribute('viewBox'));
    return view.length == 4 ? view[3] : _height;
  }

  Future<ui.Picture> _compile(XmlElement element, {XmlElement? context}) async {
    final info = await vg.loadPicture(
      SvgStringLoader(_standalone(element, context: context)),
      null,
      clipViewbox: false,
    );
    _temporary.add(info.picture);
    return info.picture;
  }

  bool _hasEffect(XmlElement e) =>
      e.getAttribute('filter') != null ||
      e.descendants.whereType<XmlElement>().any(
        (n) => n.getAttribute('filter') != null,
      );

  Future<ui.Picture> _node(XmlElement element, {bool isRoot = false}) async {
    final local = element.copy();
    local.removeAttribute('transform');
    local.removeAttribute('opacity');
    local.removeAttribute('filter');
    ui.Picture painted;
    final group =
        isRoot || element.name.local == 'g' || element.name.local == 'a';
    // Keep existing compiler semantics for masks, clips and nested viewports.
    // Until those effects can be composed together, skip only the filter.
    final complex =
        element.getAttribute('clip-path') != null ||
        element.getAttribute('mask') != null ||
        (!isRoot && element.name.local == 'svg');
    if (complex && _hasEffect(element)) {
      warn(
        'SVG filter with a clip, mask or nested viewport is not supported. '
        'The effect was skipped and SourceGraphic was preserved.',
      );
    }
    if (group && !complex) {
      final children = <ui.Picture>[];
      for (final child in element.childElements) {
        if ([
          'defs',
          'style',
          'metadata',
          'title',
          'desc',
        ].contains(child.name.local)) {
          continue;
        }
        children.add(
          _hasEffect(child) ? await _node(child) : await _compile(child),
        );
      }
      painted = _record((c) {
        if (element.getAttribute('display') == 'none') return;
        for (final child in children) {
          c.drawPicture(child);
        }
      });
    } else {
      painted = await _compile(local, context: element);
    }
    final reference = element.getAttribute('filter');
    if (reference != null && reference != 'none' && !complex) {
      final id = RegExp(r'''^url\(\s*["']?#([^\s"')]+)["']?\s*\)$''')
          .firstMatch(reference)
          ?.group(1);
      final definition = document
          .findAllElements('filter')
          .where((f) => f.getAttribute('id') == id)
          .firstOrNull;
      if (definition == null) {
        warn(
          'Unresolved SVG filter: $reference. The effect was skipped and SourceGraphic was preserved.',
        );
      } else {
        painted = _filter(painted, definition, local);
      }
    }
    final output = painted;
    final result = _record((canvas) {
      if (isRoot) {
        canvas.clipRect(ui.Rect.fromLTWH(0, 0, _width, _height));
        canvas.transform(SvgContours.viewport(root).storage);
      }
      canvas.transform(
        SvgContours.transform(element.getAttribute('transform')).storage,
      );
      final opacity =
          double.tryParse(element.getAttribute('opacity') ?? '1') ?? 1;
      if (opacity != 1) {
        canvas.saveLayer(
          null,
          ui.Paint()
            ..color = ui.Color.fromRGBO(255, 255, 255, opacity.clamp(0, 1)),
        );
      }
      canvas.drawPicture(output);
      if (opacity != 1) canvas.restore();
    });
    if (isRoot) _temporary.remove(result);
    return result;
  }

  ui.Picture _filter(ui.Picture source, XmlElement filter, XmlElement element) {
    try {
      const supported = {
        'feGaussianBlur',
        'feOffset',
        'feComponentTransfer',
        'feFuncA',
        'feMerge',
        'feMergeNode',
      };
      for (final primitive in filter.descendants.whereType<XmlElement>()) {
        if (!supported.contains(primitive.name.local)) {
          throw FormatException(
            'Unsupported SVG filter primitive: ${primitive.name.local}.',
          );
        }
        if ([
          'x',
          'y',
          'width',
          'height',
        ].any((a) => primitive.getAttribute(a) != null)) {
          throw FormatException(
            'Unsupported SVG filter primitive subregion: ${primitive.name.local}.',
          );
        }
      }
      ui.Rect? bounds;
      final geometryElement = element.name.local == 'svg'
          ? XmlElement(
              XmlName.parts('g'),
              [],
              element.children.map((e) => e.copy()).toList(),
            )
          : element;
      SvgContours.parse(
        _standalone(geometryElement),
        resolveSettledBounds: false,
        onBounds: (geometry, _) {
          bounds = bounds?.expandToInclude(geometry) ?? geometry;
        },
      );
      if (bounds == null || bounds!.isEmpty) return source;
      final box = bounds!;
      final objectUnits =
          (filter.getAttribute('filterUnits') ?? 'objectBoundingBox') ==
          'objectBoundingBox';
      if (![
        'objectBoundingBox',
        'userSpaceOnUse',
      ].contains(filter.getAttribute('filterUnits') ?? 'objectBoundingBox')) {
        throw const FormatException('Unsupported SVG filterUnits.');
      }
      double dimension(
        String name,
        double fallback,
        double extent,
        double origin,
      ) {
        final value = filter.getAttribute(name) ?? '${fallback * 100}%';
        final number =
            double.parse(value.replaceAll('%', '')) /
            (value.endsWith('%') ? 100 : 1);
        final view = SvgContours.numbers(root.getAttribute('viewBox'));
        final viewportExtent = ['x', 'width'].contains(name)
            ? (view.length == 4 ? view[2] : _width)
            : (view.length == 4 ? view[3] : _height);
        return (objectUnits ? origin : 0) +
            number *
                (objectUnits
                    ? extent
                    : value.endsWith('%')
                    ? viewportExtent
                    : 1);
      }

      final region = ui.Rect.fromLTWH(
        dimension('x', -.1, box.width, box.left),
        dimension('y', -.1, box.height, box.top),
        dimension('width', 1.2, box.width, 0),
        dimension('height', 1.2, box.height, 0),
      );
      final primitiveUnits =
          filter.getAttribute('primitiveUnits') ?? 'userSpaceOnUse';
      if (!region.isFinite || region.width <= 0 || region.height <= 0) {
        throw const FormatException('Invalid SVG filter region.');
      }
      if (!['objectBoundingBox', 'userSpaceOnUse'].contains(primitiveUnits)) {
        throw const FormatException('Unsupported SVG primitiveUnits.');
      }
      final sx = primitiveUnits == 'objectBoundingBox' ? box.width : 1.0;
      final sy = primitiveUnits == 'objectBoundingBox' ? box.height : 1.0;
      ui.Picture layer(ui.Picture input, ui.Paint paint) => _record((c) {
        c.clipRect(region);
        c.saveLayer(region, paint);
        c.drawPicture(input);
        c.restore();
      });
      ui.Picture linear(ui.Picture input) => layer(
        input,
        ui.Paint()..colorFilter = const ui.ColorFilter.srgbToLinearGamma(),
      );
      ui.Picture srgb(ui.Picture input) => layer(
        input,
        ui.Paint()..colorFilter = const ui.ColorFilter.linearToSrgbGamma(),
      );
      final results = <String, ui.Picture>{
        'SourceGraphic': source,
        'SourceAlpha': layer(
          source,
          ui.Paint()
            ..colorFilter = const ui.ColorFilter.matrix([
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              0,
              1,
              0,
            ]),
        ),
      };
      var previous = source;
      ui.Picture input(XmlElement e) {
        final name = e.getAttribute('in');
        if (name == null) return previous;
        final result = results[name];
        if (result == null) {
          throw FormatException('Unsupported SVG filter input: $name.');
        }
        return result;
      }

      for (final primitive in filter.childElements) {
        final from = input(primitive);
        final colorSpace =
            primitive.getAttribute('color-interpolation-filters') ??
            filter.getAttribute('color-interpolation-filters') ??
            root.getAttribute('color-interpolation-filters') ??
            'linearRGB';
        if (!['sRGB', 'linearRGB'].contains(colorSpace)) {
          throw FormatException(
            'Unsupported SVG filter color space: $colorSpace.',
          );
        }
        final useLinear = colorSpace == 'linearRGB';
        ui.Picture next;
        switch (primitive.name.local) {
          case 'feGaussianBlur':
            final sigma = SvgContours.numbers(
              primitive.getAttribute('stdDeviation') ?? '0',
            );
            if (sigma.isEmpty ||
                sigma.length > 2 ||
                sigma.any((n) => !n.isFinite || n < 0)) {
              throw const FormatException(
                'Invalid feGaussianBlur stdDeviation.',
              );
            }
            next = layer(
              useLinear ? linear(from) : from,
              ui.Paint()
                ..imageFilter = ui.ImageFilter.blur(
                  sigmaX: sigma[0] * sx,
                  sigmaY: sigma.last * sy,
                  tileMode: ui.TileMode.decal,
                ),
            );
            if (useLinear) next = srgb(next);
          case 'feOffset':
            next = _record((c) {
              c.clipRect(region);
              c.translate(
                SvgContours.n(primitive, 'dx') * sx,
                SvgContours.n(primitive, 'dy') * sy,
              );
              c.drawPicture(from);
            });
          case 'feComponentTransfer':
            final functions = primitive.childElements.toList();
            if (functions.any(
                  (e) =>
                      e.name.local != 'feFuncA' ||
                      !['identity', 'linear'].contains(e.getAttribute('type')),
                ) ||
                functions.length > 1) {
              throw const FormatException(
                'Unsupported SVG filter primitive: feFuncA transfer type.',
              );
            }
            final f = functions.firstOrNull;
            final slope = f == null || f.getAttribute('type') == 'identity'
                ? 1.0
                : SvgContours.n(f, 'slope', 1);
            final intercept = f == null || f.getAttribute('type') == 'identity'
                ? 0.0
                : SvgContours.n(f, 'intercept');
            next = layer(
              from,
              ui.Paint()
                ..colorFilter = ui.ColorFilter.matrix([
                  1,
                  0,
                  0,
                  0,
                  0,
                  0,
                  1,
                  0,
                  0,
                  0,
                  0,
                  0,
                  1,
                  0,
                  0,
                  0,
                  0,
                  0,
                  slope,
                  intercept * 255,
                ]),
            );
          case 'feMerge':
            final inputs = primitive.childElements.map((e) {
              if (e.name.local != 'feMergeNode') {
                throw const FormatException('Invalid feMerge child.');
              }
              final picture = input(e);
              return useLinear ? linear(picture) : picture;
            }).toList();
            next = _record((c) {
              c.clipRect(region);
              for (final picture in inputs) {
                c.drawPicture(picture);
              }
            });
            if (useLinear) next = srgb(next);
          default:
            throw FormatException(
              'Unsupported SVG filter primitive: ${primitive.name.local}.',
            );
        }
        previous = next;
        final name = primitive.getAttribute('result');
        if (name != null && !['SourceGraphic', 'SourceAlpha'].contains(name)) {
          results[name] = next;
        }
      }
      return _record((c) {
        c.clipRect(region);
        c.drawPicture(previous);
      });
    } on FormatException catch (error) {
      warn(
        '${error.message} The effect was skipped and SourceGraphic was preserved.',
      );
      return source;
    }
  }
}
