import 'dart:typed_data';
import 'dart:ui';

import '../../core/algorithms/wla37.dart';

/// Anatomical front-view silhouette on the 358×420 figure grid, in the style
/// of InBody's segmental analysis: one continuous outline (≈7.5 heads tall,
/// arms slightly abducted) cut into the five BIA segments along the shoulder,
/// inguinal, wrist and ankle lines. Built from the viewer-left half and
/// mirrored, so both sides match exactly.
class BodyShapes {
  BodyShapes._(this.sex);
  final Sex sex;

  static const cx = 179.0;

  static final _cache = <Sex, BodyShapes>{};
  static BodyShapes of(Sex sex) => _cache.putIfAbsent(sex, () => BodyShapes._(sex).._build());

  late final Path trunk, rightArm, leftArm, rightLeg, leftLeg;
  late final Path head, hair, neck, hands, feet;

  /// Long hair sits behind the head; short hair is a cap drawn over it.
  bool get hairBehind => !_male;

  /// Where leader lines touch each segment (subject's right = viewer's left).
  late final Offset armAnchorRight, armAnchorLeft, trunkAnchor, legAnchorRight, legAnchorLeft;

  bool get _male => sex == Sex.male;

  static Float64List _mirror() => Float64List.fromList([-1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 2 * cx, 0, 0, 1]);

  // Viewer-left half of the outline, from under the jaw down the neck, out
  // along the arm and hand, back up to the armpit, down the torso and leg,
  // around the foot and up the inner leg to the crotch.
  static const _maleHalf = [
    [Offset(169.5, 66), Offset(168.5, 72), Offset(167, 77)], // neck
    [Offset(160, 81), Offset(150, 83), Offset(140, 86)], // trapezius
    [Offset(128, 88), Offset(121, 96), Offset(120, 110)], // deltoid
    [Offset(118, 128), Offset(114, 148), Offset(111, 168)], // upper arm → elbow
    [Offset(109, 180), Offset(105, 198), Offset(103, 220)], // forearm → wrist
    [Offset(98, 234), Offset(98, 252), Offset(102, 262)], // hand
    [Offset(105, 268), Offset(113, 268), Offset(115, 262)], // fingertips
    [Offset(117, 250), Offset(116, 236), Offset(114, 222)], // inner hand → wrist
    [Offset(118, 200), Offset(125, 184), Offset(129, 170)], // inner forearm → elbow
    [Offset(133, 152), Offset(137, 132), Offset(143, 116)], // biceps → armpit
    [Offset(144, 134), Offset(147, 152), Offset(150, 170)], // ribcage → waist
    [Offset(152, 184), Offset(146, 200), Offset(144, 214)], // hip
    [Offset(142, 240), Offset(146, 272), Offset(150, 300)], // outer thigh
    [Offset(150, 312), Offset(148, 322), Offset(149, 332)], // knee
    [Offset(145, 350), Offset(150, 372), Offset(156, 388)], // calf → ankle
    [Offset(157, 394), Offset(152, 398), Offset(152, 402)], // heel
    [Offset(152, 407), Offset(166, 408), Offset(173, 405)], // sole
    [Offset(174, 398), Offset(172, 392), Offset(172, 386)], // inner ankle
    [Offset(175, 372), Offset(174, 350), Offset(172, 336)], // inner calf
    [Offset(171, 326), Offset(172, 318), Offset(172, 310)], // inner knee
    [Offset(173, 280), Offset(176, 256), Offset(179, 238)], // inner thigh → crotch
  ];

  static const _femaleHalf = [
    [Offset(170.5, 68), Offset(170, 73), Offset(169, 78)],
    [Offset(162, 82), Offset(154, 84), Offset(145, 88)],
    [Offset(134, 90), Offset(128, 98), Offset(127, 110)],
    [Offset(125, 128), Offset(121, 148), Offset(117, 168)],
    [Offset(115, 182), Offset(111, 200), Offset(108, 220)],
    [Offset(104, 234), Offset(105, 250), Offset(108, 259)],
    [Offset(111, 265), Offset(117, 265), Offset(119, 259)],
    [Offset(121, 248), Offset(120, 234), Offset(118, 220)],
    [Offset(121, 202), Offset(127, 186), Offset(132, 170)],
    [Offset(136, 152), Offset(140, 130), Offset(146, 116)],
    [Offset(146, 132), Offset(150, 150), Offset(156, 168)], // bust → narrow waist
    [Offset(158, 182), Offset(144, 198), Offset(140, 218)], // wide hip
    [Offset(138, 244), Offset(143, 274), Offset(149, 302)],
    [Offset(151, 312), Offset(150, 322), Offset(151, 332)],
    [Offset(147, 350), Offset(152, 372), Offset(158, 388)],
    [Offset(159, 394), Offset(156, 399), Offset(156, 402)],
    [Offset(156, 407), Offset(168, 408), Offset(174, 405)],
    [Offset(175, 398), Offset(173, 392), Offset(173, 386)],
    [Offset(176, 370), Offset(175, 350), Offset(173, 336)],
    [Offset(172, 326), Offset(173, 318), Offset(173, 310)],
    [Offset(174, 282), Offset(177, 258), Offset(179, 242)],
  ];

  void _build() {
    final m = _male;
    final body = _symmetric(start: Offset(m ? 170 : 171, m ? 60 : 62), left: m ? _maleHalf : _femaleHalf);

    // Cut lines (viewer-left side; mirrored for the other side).
    final shoulder = Offset(m ? 140 : 145, m ? 86 : 88);
    final armpit = Offset(m ? 143 : 146, 116);
    final wrist = Offset(m ? 128 : 130, m ? 224 : 222);
    final hip = Offset(m ? 138 : 135, m ? 206 : 208);
    final crotchY = m ? 236.0 : 240.0;
    const ankleY = 388.0;

    Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);
    Path both(Path p) => Path()
      ..addPath(p, Offset.zero)
      ..addPath(p.transform(_mirror()), Offset.zero);
    Path clip(Path region) => Path.combine(PathOperation.intersect, body, region);

    final armRegion = poly([const Offset(0, 60), Offset(shoulder.dx, 60), shoulder, armpit, wrist, Offset(0, wrist.dy)]);
    final handRegion = poly([Offset(0, wrist.dy), wrist, Offset(wrist.dx + 2, 300), const Offset(0, 300)]);
    final legRegion = poly([hip, Offset(cx, crotchY), const Offset(cx, ankleY), Offset(hip.dx, ankleY)]);
    final footRegion = poly([Offset(hip.dx, ankleY), const Offset(cx, ankleY), const Offset(cx, 420), Offset(hip.dx, 420)]);
    final neckRegion = Path()..addRect(const Rect.fromLTRB(150, 0, 208, 80));

    rightArm = clip(armRegion);
    leftArm = rightArm.transform(_mirror());
    rightLeg = clip(legRegion);
    leftLeg = rightLeg.transform(_mirror());
    hands = clip(both(handRegion));
    feet = clip(both(footRegion));
    neck = clip(neckRegion);
    final cuts = Path()
      ..addPath(both(armRegion), Offset.zero)
      ..addPath(both(handRegion), Offset.zero)
      ..addPath(both(legRegion), Offset.zero)
      ..addPath(both(footRegion), Offset.zero)
      ..addPath(neckRegion, Offset.zero);
    trunk = Path.combine(PathOperation.difference, body, cuts);

    // Head: an ovoid narrowing to the jaw, ≈1/7.5 of standing height.
    final hw = m ? 19.5 : 18.0;
    final top = m ? 17.0 : 18.0, chin = m ? 68.0 : 68.0;
    head = Path()
      ..moveTo(cx, top)
      ..cubicTo(cx + hw * 0.62, top, cx + hw, top + 10, cx + hw, top + 23)
      ..cubicTo(cx + hw, top + 36, cx + hw * 0.55, chin - 2, cx, chin)
      ..cubicTo(cx - hw * 0.55, chin - 2, cx - hw, top + 36, cx - hw, top + 23)
      ..cubicTo(cx - hw, top + 10, cx - hw * 0.62, top, cx, top)
      ..close();
    hair = m
        ? (Path()
            ..moveTo(cx - hw - 0.5, top + 22)
            ..cubicTo(cx - hw - 2, top + 5, cx - 9, top - 3, cx, top - 3)
            ..cubicTo(cx + 9, top - 3, cx + hw + 2, top + 5, cx + hw + 0.5, top + 22)
            ..cubicTo(cx + hw - 3, top + 12, cx + 8, top + 8, cx, top + 8)
            ..cubicTo(cx - 8, top + 8, cx - hw + 3, top + 12, cx - hw - 0.5, top + 22)
            ..close())
        : (Path()
            // Shoulder-length hair, drawn behind head, neck and trunk.
            ..moveTo(cx - hw - 2, top + 24)
            ..cubicTo(cx - hw - 3, top - 4, cx + hw + 3, top - 4, cx + hw + 2, top + 24)
            ..cubicTo(cx + hw + 2, top + 44, cx + hw + 5, top + 58, cx + hw + 9, top + 70)
            ..cubicTo(cx + hw, top + 74, cx + 10, top + 70, cx + 8, top + 62)
            ..lineTo(cx - 8, top + 62)
            ..cubicTo(cx - 10, top + 70, cx - hw, top + 74, cx - hw - 9, top + 70)
            ..cubicTo(cx - hw - 5, top + 58, cx - hw - 2, top + 44, cx - hw - 2, top + 24)
            ..close());

    armAnchorRight = Offset(m ? 127 : 132, 128);
    armAnchorLeft = Offset(2 * cx - armAnchorRight.dx, 128);
    trunkAnchor = const Offset(192, 196);
    legAnchorRight = const Offset(161, 300);
    legAnchorLeft = Offset(2 * cx - legAnchorRight.dx, 300);
  }

  /// Closed outline from a left-half chain of cubic segments, mirrored to the right.
  static Path _symmetric({required Offset start, required List<List<Offset>> left}) {
    Offset mir(Offset p) => Offset(2 * cx - p.dx, p.dy);
    final p = Path()..moveTo(start.dx, start.dy);
    final points = <Offset>[start];
    for (final s in left) {
      p.cubicTo(s[0].dx, s[0].dy, s[1].dx, s[1].dy, s[2].dx, s[2].dy);
      points.add(s[2]);
    }
    // Walk back up the right side: reverse segments with swapped controls.
    for (var i = left.length - 1; i >= 0; i--) {
      final s = left[i];
      final end = mir(points[i]);
      final c1 = mir(s[1]), c2 = mir(s[0]);
      p.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
    }
    return p..close();
  }
}
