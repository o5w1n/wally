import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  test('text boxes take their outline and fill from the theme', () {
    final own = <String>[
      for (final file in Directory('lib/ui').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.contains('theme'))
          if (RegExp(r'(Outline|Underline)InputBorder\(|fillColor:')
              .hasMatch(file.readAsStringSync()))
            file.path,
    ];
    expect(own, isEmpty);
  });

  for (final (name, theme, brand) in [
    ('light', WallyTheme.light(), WallyBrandPalette.light),
    ('dark', WallyTheme.dark(), WallyBrandPalette.dark),
  ]) {
    test('$name box edges and words stand out', () {
      final box = theme.inputDecorationTheme;
      for (final surface in [box.fillColor!, brand.raisedSurface, brand.page]) {
        for (final border in [
          box.enabledBorder!,
          box.focusedBorder!,
          box.errorBorder!,
        ]) {
          expect(
            _contrast(border.borderSide.color, surface),
            greaterThanOrEqualTo(3),
          );
        }
      }
      expect(
        _contrast(box.hintStyle!.color!, box.fillColor!),
        greaterThanOrEqualTo(4.5),
      );
    });
  }

  testWidgets('the label sits inside the box, not across its edge', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WallyTheme.light(),
        home: const Scaffold(
          body: Center(
            child: TextField(
              autofocus: true,
              decoration: InputDecoration(labelText: 'Category name'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final box = tester.getRect(find.byType(TextField));
    final label = tester.getRect(find.text('Category name'));
    expect(label.top, greaterThan(box.top + 2));
    expect(box.height, greaterThanOrEqualTo(48));
  });
}
