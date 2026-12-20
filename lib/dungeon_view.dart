import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'exploration.dart';

class DungeonView extends StatelessWidget {
  const DungeonView({super.key, required this.map, required this.player});

  final DungeonMap map;
  final PlayerState player;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: CustomPaint(
        painter: DungeonPainter(map: map, player: player),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class DungeonPainter extends CustomPainter {
  DungeonPainter({required this.map, required this.player});

  final DungeonMap map;
  final PlayerState player;

  static const _viewDepth = 4;
  static const _nearPlane = 0.05;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final walls = <_Wall>[];
    final seen = <String>{};
    var rowPosition = player.position;

    for (var depth = 0; depth < _viewDepth; depth++) {
      for (var side = -1; side <= 1; side++) {
        final position = switch (side) {
          -1 => rowPosition.step(player.facing.turnLeft()),
          1 => rowPosition.step(player.facing.turnRight()),
          _ => rowPosition,
        };
        if (!map.isWalkable(position)) continue;

        final left = side - 0.5;
        final right = side + 0.5;
        final near = depth - 0.5;
        final far = depth + 0.5;
        final edges = [
          (player.facing, _Wall(left, far, right, far)),
          (player.facing.opposite, _Wall(left, near, right, near)),
          (player.facing.turnLeft(), _Wall(left, near, left, far)),
          (player.facing.turnRight(), _Wall(right, near, right, far)),
        ];
        for (final (direction, wall) in edges) {
          if (map.hasWall(position, direction) && seen.add(wall.key)) {
            walls.add(wall);
          }
        }
      }
      rowPosition = rowPosition.step(player.facing);
    }

    walls.sort((a, b) {
      final depth = a.nearDepth.compareTo(b.nearDepth);
      if (depth != 0) return depth;
      if (a.isFront != b.isFront) return a.isFront ? -1 : 1;
      return a.lateralDistance.compareTo(b.lateralDistance);
    });

    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final focalLength = math.min(size.width, size.height) * 0.4;

    Offset project(double x, double height, double depth) => Offset(
      size.width / 2 + x * focalLength / depth,
      size.height / 2 - height * focalLength / depth,
    );

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final wall in walls) {
      if (wall.z1 < _nearPlane && wall.z2 < _nearPlane) continue;

      final z1 = math.max(wall.z1, _nearPlane);
      final z2 = math.max(wall.z2, _nearPlane);
      final topLeft = project(wall.x1, 0.5, z1);
      final bottomLeft = project(wall.x1, -0.5, z1);
      final topRight = project(wall.x2, 0.5, z2);
      final bottomRight = project(wall.x2, -0.5, z2);
      final face = Path()
        ..moveTo(topLeft.dx, topLeft.dy)
        ..lineTo(topRight.dx, topRight.dy)
        ..lineTo(bottomRight.dx, bottomRight.dy)
        ..lineTo(bottomLeft.dx, bottomLeft.dy)
        ..close();

      canvas.drawLine(topLeft, topRight, paint);
      canvas.drawLine(bottomLeft, bottomRight, paint);
      if (wall.z1 >= _nearPlane) {
        canvas.drawLine(topLeft, bottomLeft, paint);
      }
      if (wall.z2 >= _nearPlane) {
        canvas.drawLine(topRight, bottomRight, paint);
      }
      // Remove opaque wall faces from the area available to farther walls.
      final outsideFace = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addPath(face, Offset.zero);
      canvas.clipPath(outsideFace, doAntiAlias: false);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DungeonPainter oldDelegate) =>
      oldDelegate.map != map ||
      oldDelegate.player.position != player.position ||
      oldDelegate.player.facing != player.facing;
}

class _Wall {
  const _Wall(this.x1, this.z1, this.x2, this.z2);

  final double x1;
  final double z1;
  final double x2;
  final double z2;

  String get key => '$x1,$z1:$x2,$z2';
  double get nearDepth => math.min(z1, z2);
  bool get isFront => z1 == z2;
  double get lateralDistance => math.min(x1.abs(), x2.abs());
}
