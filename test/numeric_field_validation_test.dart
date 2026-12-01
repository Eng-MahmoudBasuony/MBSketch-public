import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';

void main() {
  for (final strict in [false, true]) {
    testWidgets(
      'numeric validation opt-in preserves legacy editing, strict=$strict',
      (tester) async {
        final values = <double>[], valid = <bool>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NumericField(
                label: 'Duration (s)',
                value: 1,
                onChanged: values.add,
                validator: (s) =>
                    (double.tryParse(s ?? '') ?? -1) < 0 ? 'Invalid' : null,
                onValidityChanged: strict ? valid.add : null,
              ),
            ),
          ),
        );
        await tester.enterText(find.byType(TextFormField), '-2');
        expect(values, strict ? isEmpty : [-2.0]);
        if (strict) expect(valid.last, false);
        await tester.enterText(find.byType(TextFormField), '3');
        expect(values.last, 3);
        if (strict) expect(valid.last, true);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
