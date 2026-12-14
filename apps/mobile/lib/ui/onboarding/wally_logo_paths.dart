import 'dart:ui';

/// Canonical vector contours for the layered Wally mascot mark.
abstract final class WallyLogoPaths {
  static const double baseWidth = 255.74;
  static const double baseHeight = 240.74;
  static const Offset leftEyeCenter = Offset(51.31, 121.69);
  static const Offset rightEyeCenter = Offset(76.82, 119.70);
  static const Offset mascotCenter = Offset(63.98, 113.25);

  static const List<Offset> _card1Pts = [
    Offset(70.22, 0.40),
    Offset(183.33, 0.00),
    Offset(199.12, 2.62),
    Offset(216.62, 10.88),
    Offset(226.01, 17.87),
    Offset(234.33, 26.89),
    Offset(241.99, 38.42),
    Offset(245.87, 47.82),
    Offset(249.03, 61.91),
    Offset(248.97, 98.65),
    Offset(247.58, 98.65),
    Offset(246.44, 92.24),
    Offset(241.73, 83.27),
    Offset(237.69, 78.57),
    Offset(228.57, 71.18),
    Offset(223.87, 68.37),
    Offset(217.04, 65.81),
    Offset(193.14, 63.57),
    Offset(188.87, 62.34),
    Offset(167.96, 61.27),
    Offset(164.12, 60.21),
    Offset(134.24, 58.01),
    Offset(130.83, 56.79),
    Offset(111.62, 55.88),
    Offset(94.98, 53.37),
    Offset(76.20, 52.46),
    Offset(58.70, 49.95),
    Offset(40.77, 50.01),
    Offset(30.53, 53.61),
    Offset(26.26, 56.23),
    Offset(18.58, 62.41),
    Offset(15.03, 66.61),
    Offset(11.56, 71.74),
    Offset(8.11, 81.99),
    Offset(6.62, 82.61),
    Offset(6.22, 63.20),
    Offset(9.24, 48.67),
    Offset(13.68, 38.42),
    Offset(20.93, 27.31),
    Offset(29.41, 17.92),
    Offset(41.62, 9.18),
    Offset(56.99, 2.60),
    Offset(61.26, 1.32),
  ];

  static const List<Offset> _card2Pts = [
    Offset(41.21, 43.96),
    Offset(50.18, 43.56),
    Offset(67.68, 44.87),
    Offset(82.19, 46.89),
    Offset(149.20, 52.99),
    Offset(154.33, 54.21),
    Offset(161.15, 54.01),
    Offset(168.84, 55.36),
    Offset(199.14, 57.69),
    Offset(216.22, 59.82),
    Offset(225.18, 62.55),
    Offset(234.61, 68.31),
    Offset(240.55, 74.03),
    Offset(245.87, 81.55),
    Offset(249.88, 91.38),
    Offset(251.33, 101.20),
    Offset(251.22, 147.92),
    Offset(244.52, 134.09),
    Offset(238.41, 127.31),
    Offset(232.44, 122.29),
    Offset(225.18, 118.34),
    Offset(214.94, 115.35),
    Offset(200.00, 115.30),
    Offset(51.46, 129.94),
    Offset(34.81, 132.44),
    Offset(23.71, 137.58),
    Offset(16.33, 143.49),
    Offset(9.26, 152.89),
    Offset(4.50, 164.98),
    Offset(4.13, 85.40),
    Offset(6.68, 73.01),
    Offset(11.56, 62.76),
    Offset(20.04, 53.36),
    Offset(30.46, 46.95),
  ];

  static const List<Offset> _mascotHeadPts = [
    Offset(62.20, 76.21),
    Offset(66.89, 76.44),
    Offset(70.49, 77.10),
    Offset(73.82, 78.08),
    Offset(79.66, 80.68),
    Offset(83.40, 82.93),
    Offset(86.63, 85.39),
    Offset(91.47, 89.99),
    Offset(94.33, 93.28),
    Offset(97.05, 97.09),
    Offset(100.66, 103.44),
    Offset(102.02, 106.43),
    Offset(103.39, 110.66),
    Offset(104.03, 114.24),
    Offset(104.41, 120.57),
    Offset(104.28, 125.17),
    Offset(103.39, 130.12),
    Offset(102.26, 133.25),
    Offset(100.52, 136.60),
    Offset(98.56, 139.09),
    Offset(96.69, 140.96),
    Offset(92.09, 144.17),
    Offset(86.73, 146.42),
    Offset(79.06, 148.43),
    Offset(70.24, 149.67),
    Offset(62.42, 150.30),
    Offset(51.50, 150.30),
    Offset(43.70, 149.28),
    Offset(39.21, 147.90),
    Offset(36.00, 146.42),
    Offset(33.37, 144.67),
    Offset(29.28, 140.54),
    Offset(27.04, 136.96),
    Offset(25.18, 131.98),
    Offset(24.41, 128.40),
    Offset(23.79, 123.31),
    Offset(23.54, 118.46),
    Offset(23.96, 114.48),
    Offset(24.56, 111.65),
    Offset(26.68, 105.16),
    Offset(30.28, 97.71),
    Offset(33.88, 92.24),
    Offset(36.59, 89.01),
    Offset(39.95, 85.64),
    Offset(45.29, 81.56),
    Offset(51.37, 78.46),
    Offset(55.72, 77.06),
    Offset(59.20, 76.44),
  ];

  static const List<Offset> _eyeLeftPts = [
    Offset(50.34, 110.14),
    Offset(51.87, 110.09),
    Offset(52.49, 110.23),
    Offset(53.98, 111.08),
    Offset(54.73, 111.84),
    Offset(55.37, 112.87),
    Offset(55.87, 115.23),
    Offset(56.02, 120.08),
    Offset(56.76, 127.03),
    Offset(56.74, 129.52),
    Offset(56.12, 131.14),
    Offset(55.22, 132.17),
    Offset(54.11, 132.90),
    Offset(52.49, 133.30),
    Offset(50.63, 133.03),
    Offset(49.51, 132.53),
    Offset(48.10, 131.26),
    Offset(47.50, 130.39),
    Offset(46.73, 128.03),
    Offset(46.11, 122.44),
    Offset(45.86, 115.35),
    Offset(46.26, 113.49),
    Offset(46.76, 112.50),
    Offset(47.99, 111.13),
    Offset(48.77, 110.61),
  ];

  static const List<Offset> _eyeRightPts = [
    Offset(75.42, 108.15),
    Offset(76.45, 108.10),
    Offset(78.19, 108.62),
    Offset(79.34, 109.39),
    Offset(80.05, 110.10),
    Offset(80.70, 111.13),
    Offset(81.07, 112.12),
    Offset(81.71, 115.85),
    Offset(82.33, 125.30),
    Offset(82.06, 127.28),
    Offset(81.32, 128.90),
    Offset(80.18, 130.19),
    Offset(78.44, 131.16),
    Offset(77.82, 131.31),
    Offset(75.58, 131.16),
    Offset(74.18, 130.39),
    Offset(73.07, 129.15),
    Offset(72.58, 128.03),
    Offset(72.31, 126.66),
    Offset(72.05, 120.70),
    Offset(71.31, 113.99),
    Offset(71.31, 112.37),
    Offset(71.83, 110.63),
    Offset(72.43, 109.76),
    Offset(73.84, 108.62),
  ];

  static const List<Offset> _card3Pts = [
    Offset(209.49, 110.85),
    Offset(220.70, 112.10),
    Offset(228.38, 114.81),
    Offset(234.36, 117.81),
    Offset(241.56, 123.66),
    Offset(247.46, 130.50),
    Offset(251.74, 138.18),
    Offset(255.74, 153.56),
    Offset(255.72, 169.36),
    Offset(254.44, 178.33),
    Offset(251.86, 189.12),
    Offset(247.03, 200.54),
    Offset(238.93, 212.93),
    Offset(231.31, 221.04),
    Offset(220.77, 229.16),
    Offset(210.45, 234.60),
    Offset(197.33, 238.98),
    Offset(184.84, 240.74),
    Offset(70.03, 240.74),
    Offset(59.36, 239.44),
    Offset(42.04, 233.43),
    Offset(28.20, 224.76),
    Offset(20.56, 218.05),
    Offset(15.52, 212.08),
    Offset(6.12, 196.70),
    Offset(2.16, 185.70),
    Offset(0.00, 176.20),
    Offset(0.01, 165.95),
    Offset(1.31, 159.86),
    Offset(5.57, 149.92),
    Offset(9.84, 143.79),
    Offset(16.67, 137.03),
    Offset(26.49, 131.04),
    Offset(32.36, 128.79),
    Offset(41.86, 127.05),
    Offset(53.38, 126.60),
    Offset(55.09, 125.77),
  ];

  static Path card1Path() => _smoothClosedPath(_card1Pts);
  static Path card2Path() => _smoothClosedPath(_card2Pts);
  static Path mascotHeadPath() => _smoothClosedPath(_mascotHeadPts);
  static Path eyeLeftPath() => _smoothClosedPath(_eyeLeftPts);
  static Path eyeRightPath() => _smoothClosedPath(_eyeRightPts);
  static Path card3Path() => _smoothClosedPath(_card3Pts);

  static Path _smoothClosedPath(List<Offset> pts) {
    final n = pts.length;
    final isSharp = List<bool>.filled(n, false);
    for (var i = 0; i < n; i++) {
      final prev = pts[(i - 1 + n) % n];
      final curr = pts[i];
      final next = pts[(i + 1) % n];
      final v1 = curr - prev;
      final v2 = next - curr;
      final l1 = v1.distance;
      final l2 = v2.distance;
      if (l1 < 1e-6 || l2 < 1e-6) {
        isSharp[i] = true;
      } else {
        final dot = (v1.dx * v2.dx + v1.dy * v2.dy) / (l1 * l2);
        isSharp[i] = dot < 0.72;
      }
    }
    final mids = List<Offset>.generate(
      n,
      (i) => (pts[i] + pts[(i + 1) % n]) * 0.5,
      growable: false,
    );
    final path = Path();
    final start = isSharp[0] ? pts[0] : mids[0];
    path.moveTo(start.dx, start.dy);
    for (var i = 1; i <= n; i++) {
      final idx = i % n;
      if (isSharp[idx]) {
        path.lineTo(pts[idx].dx, pts[idx].dy);
      } else {
        final m = mids[idx];
        path.quadraticBezierTo(pts[idx].dx, pts[idx].dy, m.dx, m.dy);
      }
    }
    path.close();
    return path;
  }
}
