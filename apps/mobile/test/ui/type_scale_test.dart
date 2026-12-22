import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';

final _sizes = {12.0, 14.0, 16.0, 20.0, 24.0, 28.0, 34.0, 40.0};

/// Drawings, the splash wordmark and developer screens set their own type.
const _exempt = ['/debug/', '/ledger/', 'illustrations', 'splash_screen'];

void main() {
  for (final theme in [WallyTheme.light(), WallyTheme.dark()]) {
    test('${theme.brightness.name} text roles sit on the type scale', () {
      final t = theme.textTheme;
      for (final (role, style, size, weight) in [
        ('displaySmall', t.displaySmall, 40.0, FontWeight.w600),
        ('headlineLarge', t.headlineLarge, 34.0, FontWeight.w600),
        ('headlineMedium', t.headlineMedium, 28.0, FontWeight.w600),
        ('headlineSmall', t.headlineSmall, 24.0, FontWeight.w600),
        ('titleLarge', t.titleLarge, 20.0, FontWeight.w600),
        ('titleMedium', t.titleMedium, 16.0, FontWeight.w600),
        ('titleSmall', t.titleSmall, 14.0, FontWeight.w600),
        ('bodyLarge', t.bodyLarge, 16.0, FontWeight.w400),
        ('bodyMedium', t.bodyMedium, 14.0, FontWeight.w400),
        ('bodySmall', t.bodySmall, 12.0, FontWeight.w400),
        ('labelLarge', t.labelLarge, 14.0, FontWeight.w600),
      ]) {
        expect(style?.fontSize, size, reason: role);
        expect(style?.fontWeight, weight, reason: role);
        expect(style?.fontFamily, 'Montserrat', reason: role);
        // Montserrat is already wide: never open it up further.
        expect(style?.letterSpacing, lessThanOrEqualTo(0), reason: role);
      }
    });
  }

  test('screens use the scale, three weights and no spacing of their own', () {
    final problems = <String>[];
    final files = Directory('lib/ui')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final file in files) {
      final path = file.path.replaceAll(r'\', '/');
      if (_exempt.any(path.contains)) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final at = '$path:${i + 1} ${lines[i].trim()}';
        for (final m in RegExp(
          r'fontSize: (?:\w+ \? )?([\d.]+)(?: : ([\d.]+))?',
        ).allMatches(lines[i])) {
          for (final value in [m.group(1), m.group(2)].nonNulls) {
            if (!_sizes.contains(double.parse(value))) problems.add(at);
          }
        }
        if (RegExp(r'FontWeight\.(w[1237-9]00|bold)').hasMatch(lines[i])) {
          problems.add(at);
        }
        if (lines[i].contains('letterSpacing:') &&
            !path.endsWith('theme/wally_theme.dart')) {
          problems.add(at);
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
