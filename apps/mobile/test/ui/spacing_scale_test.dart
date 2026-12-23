import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Gaps and insets step 2, 4, 8, 12, 16, 24, 32, 40. Corners are 24 for cards
/// and sheets, 16 for fields and tiles, 12 or less for small parts, 999 for
/// pills. Drawn artwork and debug screens are exempt.
const _gaps = {0, 1, 2, 4, 8, 12, 16, 24, 32, 40};
const _corners = {2, 3, 4, 8, 12, 16, 24, 40, 999};
const _exempt = [
  '/debug/',
  '/ledger/',
  'illustrations',
  'mascot',
  'splash_screen',
  'logo_paths',
];

void main() {
  test('every gap, inset and corner in lib/ui sits on the shared scale', () {
    final gap = RegExp(
      r'SizedBox\(\s*(?:height|width): [\d.]+,?\s*\)'
      r'|EdgeInsets\.\w+\((?:[^()]|\([^()]*\))*\)'
      r'|(?:spacing|runSpacing): [\d.]+',
    );
    final corner = RegExp(r'Radius\.circular\(([\d.]+)\)');
    final number = RegExp(r'(?<![\w.])\d+(?:\.\d+)?');
    final offScale = <String>[];

    for (final file in Directory('lib/ui').listSync(recursive: true)) {
      final path = file.path.replaceAll(r'\', '/');
      if (file is! File || !path.endsWith('.dart')) continue;
      if (_exempt.any(path.contains)) continue;
      final source = file.readAsStringSync();
      void report(Match match) => offScale.add(
        '$path:${'\n'.allMatches(source.substring(0, match.start)).length + 1} '
        '${match[0]!.replaceAll(RegExp(r'\s+'), ' ')}',
      );

      for (final match in gap.allMatches(source)) {
        final values = number
            .allMatches(match[0]!)
            .map((m) => double.parse(m[0]!));
        // 48 and up is a component's size, not a gap.
        if (values.any((v) => v < 48 && !_gaps.contains(v))) report(match);
      }
      for (final match in corner.allMatches(source)) {
        if (!_corners.contains(double.parse(match[1]!))) report(match);
      }
    }
    expect(offScale, isEmpty, reason: offScale.join('\n'));
  });
}
