// Subprocess fixture for real file-lock tests. No RPC, credentials or models.
import 'dart:io';

import 'package:mbsketch/features/video_director/domain/director_spend.dart';
import 'package:mbsketch/features/video_director/infrastructure/director_spend_io.dart';

Future<void> main(List<String> args) async {
  final repository = FileDirectorSpendRepository(Directory(args[0]));
  final identity = 'a' * 64;
  await repository.transact(
    identity,
    (r) =>
        r ??
        DirectorSpendRecord(
          identity: identity,
          account: 'b' * 64,
          model: 'model',
          limits: DirectorSpendLimits(text: 3),
        ),
  );
  for (var i = 0; i < 5; i++) {
    try {
      await repository.transact(
        identity,
        (r) => r!.reserve('${args[1]}-$i', DirectorSpendKind.text),
      );
    } on FormatException {
      /* This worker lost a bounded reservation race. */
    }
  }
}
