/// QA-only upper bound: each unique board can require at most one original
/// image. Repairs remain subject to the separate actual RPC turn ceiling.
/// This never edits the plan or tells the model to produce fewer boards.
Map<String, Object> reviewStoryboardImageBudget(
  Map<String, dynamic> proposal,
  int limit,
) {
  if (limit <= 0) throw ArgumentError.value(limit, 'limit');
  final boards = proposal['boards'];
  if (boards is! List) throw const FormatException('Missing storyboard boards');
  return {
    'qaOnly': true,
    'boardCount': boards.length,
    'originalImageUpperBound': boards.length,
    'newImageTurnLimit': limit,
    'withinProvenUpperBound': boards.length <= limit,
    'illustrationCountClassified': false,
    'planModified': false,
  };
}
