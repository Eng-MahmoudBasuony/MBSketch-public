import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/library_graphic_validator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'validator accepts renderable SVG and rejects missing or malformed data',
    () async {
      final artworks = ArtworkStore();
      final validator = LibraryGraphicValidator(artworks);
      try {
        expect(
          await validator.isValid(
            Graphic(
              name: 'valid',
              svg: '<svg width="20" height="10"><path d="M0 0H20V10Z"/></svg>',
            ),
          ),
          isTrue,
        );
        expect(await validator.isValid(Graphic(name: 'empty')), isFalse);
        expect(
          await validator.isValid(Graphic(name: 'broken', svg: '<svg><')),
          isFalse,
        );
      } finally {
        await artworks.dispose();
      }
    },
  );
}
