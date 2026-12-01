import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';

import 'arb_catalog.dart';

/// Finds the owning field through its rendered, independently expected label.
/// Callers scope the result and require exactly one before editing it.
Finder numericFieldByLabel(String englishKey) => find.ancestor(
  of: find.byElementPredicate((element) {
    final widget = element.widget;
    return widget is TextField &&
        widget.decoration?.labelText == expectedUiText(element, englishKey);
  }),
  matching: find.byType(NumericField),
);
