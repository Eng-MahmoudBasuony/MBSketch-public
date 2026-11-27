import 'package:flutter_test/flutter_test.dart';

import 'support/review_storyboard_budget.dart';

void main() {
  test('four boards prove the upper bound without changing the proposal', () {
    final boards = List.generate(4, (i) => {'key': '$i', 'prompt': 'Original'});
    final proposal = {'boards': boards};
    final before = boards.map((b) => Map.of(b)).toList();
    final audit = reviewStoryboardImageBudget(proposal, 4);
    expect(audit['withinProvenUpperBound'], true);
    expect(audit['originalImageUpperBound'], 4);
    expect(proposal['boards'], same(boards));
    expect(boards, before);
  });

  test('five boards stop spending without claiming five illustrations', () {
    final audit = reviewStoryboardImageBudget({
      'boards': List.generate(5, (i) => {'key': '$i'}),
    }, 4);
    expect(audit['withinProvenUpperBound'], false);
    expect(audit['illustrationCountClassified'], false);
    expect(audit['planModified'], false);
  });
}
