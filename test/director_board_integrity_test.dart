import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/contracts/reference_vectorizer.dart';
import 'package:mbsketch/features/video_director/domain/reviews/director_board_integrity.dart';

const _detail = '<path d="M29 29H35V35H29Z" fill="#2874a6"/>';
const _wholeColor =
    '<svg width="64" height="64" viewBox="0 0 64 64"><path d="M2 2H62V62H2Z" fill="white" stroke="black" stroke-width="2"/>$_detail</svg>';
const _missingColor =
    '<svg width="64" height="64" viewBox="0 0 64 64">$_detail</svg>';

final _whole = combineLocalTrace({'color': _wholeColor, 'pen': _wholeColor});
final _missing = combineLocalTrace({
  'color': _missingColor,
  'pen': _missingColor,
});

class IntegrityVectorizer implements ReferenceVectorizer {
  String result = _whole;
  int calls = 0;
  @override
  Future<String> trace(Uint8List bytes) async {
    calls++;
    return result;
  }
}

Future<String> _original() async {
  final recorder = PictureRecorder();
  // The recorder below owns precisely the approved test artwork.
  final target = Canvas(recorder);
  target.drawRect(
    const Rect.fromLTWH(2, 2, 60, 60),
    Paint()..color = const Color(0xffffffff),
  );
  target.drawRect(
    const Rect.fromLTWH(2, 2, 60, 60),
    Paint()
      ..color = const Color(0xff000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );
  target.drawRect(
    const Rect.fromLTWH(29, 29, 6, 6),
    Paint()..color = const Color(0xff2874a6),
  );
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(64, 64);
    try {
      return base64Encode(
        (await image.toByteData(format: ImageByteFormat.png))!.buffer
            .asUint8List(),
      );
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final background in [
    BoardBackground.quietPaper,
    BoardBackground.black,
    BoardBackground.transparent,
  ]) {
    test(
      'missing frame and enclosed white fill use intact approved artwork on $background',
      () async {
        final art = ArtworkStore(), vectorizer = IntegrityVectorizer();
        try {
          final board = ReferenceBoard(
            id: 'approved',
            title: 'Frame',
            prompt: 'Frame and detail',
            approved: true,
            image: await _original(),
          );
          final project = DoodleProject(
            settings: ProjectSettings(boardBackground: background),
          );
          final broken = board
              .copyWith(wholeSvg: _missing)
              .toScene(project.settings.size, 'reference');
          final checked = await DirectorBoardIntegrity(art, vectorizer).prepare(
            project: project,
            board: board,
            separated: broken,
            active: () => true,
          );
          expect(checked.intactFallback, true);
          expect(checked.missingInk, greaterThan(directorMissingInkLimit));
          expect(checked.scene.graphics.single.svg, _whole);
          expect(checked.scene.sourceJson, broken.sourceJson);
          expect(vectorizer.calls, 1);
          expect(
            board.wholeSvg,
            isNull,
            reason: 'Do not mutate the approved manual board',
          );
          final intact = await DirectorBoardIntegrity(art, vectorizer).prepare(
            project: project,
            board: board,
            separated: checked.scene,
            active: () => true,
          );
          expect(intact.intactFallback, false);
          expect(
            vectorizer.calls,
            1,
            reason: 'Do not re-convert intact artwork',
          );
        } finally {
          await art.dispose();
        }
      },
    );
  }
  test(
    'failed intact preparation or cancellation never approves damaged artwork',
    () async {
      final art = ArtworkStore(),
          vectorizer = IntegrityVectorizer()..result = _missing;
      try {
        final project = DoodleProject();
        final board = ReferenceBoard(
          title: 'Frame',
          prompt: 'Frame',
          approved: true,
          image: await _original(),
        );
        final broken = board
            .copyWith(wholeSvg: _missing)
            .toScene(project.settings.size, 'reference');
        final guard = DirectorBoardIntegrity(art, vectorizer);
        await expectLater(
          guard.prepare(
            project: project,
            board: board,
            separated: broken,
            active: () => true,
          ),
          throwsFormatException,
        );
        final calls = vectorizer.calls;
        await expectLater(
          guard.prepare(
            project: project,
            board: board,
            separated: broken,
            active: () => false,
          ),
          throwsFormatException,
        );
        expect(vectorizer.calls, calls);
        expect(broken.graphics.single.svg, _missing);
      } finally {
        await art.dispose();
      }
    },
  );
}
