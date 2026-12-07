import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

class ReaderPaperMesh {
  ReaderPaperMesh({
    required this.outline,
    required this.positions,
    required this.uv,
    required this.normals,
    required this.indices,
  });

  factory ReaderPaperMesh.empty() => ReaderPaperMesh(
    outline: Path(),
    positions: Float32List(0),
    uv: Float32List(0),
    normals: Float32List(0),
    indices: Uint16List(0),
  );

  final Path outline;
  final Float32List positions;
  final Float32List uv;
  final Float32List normals;
  final Uint16List indices;
}

class ReaderPaperGeometry {
  ReaderPaperGeometry({
    required this.size,
    required this.gap,
    required double progress,
    required double touchY,
  }) : progress = progress.clamp(0.0, 1.0),
       touchY = touchY.clamp(0.0, 1.0) {
    if (size.width <= 0 || size.height <= 0) {
      sheet = Path();
      front = ReaderPaperMesh.empty();
      frontInk = ReaderPaperMesh.empty();
      back = ReaderPaperMesh.empty();
      backInk = ReaderPaperMesh.empty();
      lift = 0;
      return;
    }
    final p = this.progress;
    lift = math.sin(p * math.pi).clamp(0.0, 1.0);
    final w = size.width;
    final h = size.height;
    final foldX = w * (1.0 - p);
    final rect = Rect.fromLTWH(0, 0, foldX.clamp(0.0, w), h);
    sheet = Path()..addRect(rect);
    front = _quad(rect, w, h, 1.0);
    frontInk = front;
    final backWidth = (w * p * 0.25).clamp(0.0, w);
    final backRect = Rect.fromLTWH(
      (foldX - backWidth).clamp(0.0, w),
      0,
      backWidth,
      h,
    );
    back = _quad(backRect, w, h, 0.85);
    backInk = back;
  }

  final Size size;
  final double gap;
  final double progress;
  final double touchY;
  late final Path sheet;
  late final ReaderPaperMesh front;
  late final ReaderPaperMesh frontInk;
  late final ReaderPaperMesh back;
  late final ReaderPaperMesh backInk;
  late final double lift;

  static ReaderPaperMesh _quad(Rect rect, double w, double h, double normal) {
    if (rect.width <= 0.01 || rect.height <= 0.01) {
      return ReaderPaperMesh.empty();
    }
    final outline = Path()..addRect(rect);
    final positions = Float32List.fromList([
      rect.left, rect.top,
      rect.right, rect.top,
      rect.right, rect.bottom,
      rect.left, rect.bottom,
    ]);
    final uv = Float32List.fromList([
      rect.left.clamp(0.0, w), rect.top.clamp(0.0, h),
      rect.right.clamp(0.0, w), rect.top.clamp(0.0, h),
      rect.right.clamp(0.0, w), rect.bottom.clamp(0.0, h),
      rect.left.clamp(0.0, w), rect.bottom.clamp(0.0, h),
    ]);
    final normals = Float32List.fromList([normal, normal, normal, normal]);
    final indices = Uint16List.fromList([0, 1, 2, 0, 2, 3]);
    return ReaderPaperMesh(
      outline: outline,
      positions: positions,
      uv: uv,
      normals: normals,
      indices: indices,
    );
  }
}
