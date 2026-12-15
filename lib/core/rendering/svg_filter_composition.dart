part of 'svg_paint.dart';

extension _SvgFilterComposition on SvgPaint {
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
