import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/application/reviews/illustration_review.dart';
import 'package:mbsketch/features/reference_studio/domain/visual_content_contract.dart';

void main() {
  final fixture = jsonDecode(
    File('test/fixtures/director_visual_claims/grounding.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;
  final source = fixture['source'] as String;
  Map<String, dynamic> content(Map<String, dynamic> claim) => {
    'claims': [claim],
    'noClaimGraphicIds': ['frame'],
  };
  for (final row in fixture['cases'] as List) {
    test('content evidence: ${row['name']}', () {
      final claim = Map<String, dynamic>.from(row['claim'] as Map);
      final review = {
        'approved': true,
        'reviewedGraphicIds': ['card', 'frame'],
        'issues': <String>[],
        'content': content(claim),
      };
      if (row['expected'] == true) {
        validateDirectorIllustrationReview(review, {
          'card',
          'frame',
        }, authoritativeSource: source);
      } else {
        expect(
          () => validateDirectorIllustrationReview(review, {
            'card',
            'frame',
          }, authoritativeSource: source),
          throwsFormatException,
        );
      }
    });
  }
  test('invented source quotes and incomplete or contradictory coverage fail closed', () {
    final claim = Map<String, dynamic>.from(
      fixture['cases'][2]['claim'] as Map,
    );
    final before = jsonEncode(claim);
    final valid = content(claim);
    for (final invalid in [
      null,
      {...valid, 'noClaimGraphicIds': <String>[]},
      {
        ...valid,
        'noClaimGraphicIds': ['frame', 'frame'],
      },
      {
        ...valid,
        'noClaimGraphicIds': ['frame', 'card'],
      },
      content({...claim, 'graphicId': 'unknown'}),
      content({
        ...claim,
        'evidence': 'Only an AI brief says this publication exists.',
      }),
      content({...claim, 'evidence': '  '}),
      content({...claim, 'basis': 'unverified_guess'}),
      {
        ...valid,
        'claims': [claim, claim],
      },
    ]) {
      expect(
        hasGroundedDirectorVisualClaims(invalid, {'card', 'frame'}, source),
        false,
      );
    }
    expect(jsonEncode(claim), before);
  });
}
