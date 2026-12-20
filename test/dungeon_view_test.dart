import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_wire_frame_dungeon/dungeon_view.dart';
import 'package:flutter_wire_frame_dungeon/exploration.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const center = GridPosition(3, 3);

  test('4方向で同じ相対配置なら同じ線を描く', () async {
    Uint8List? reference;
    for (final direction in Direction.values) {
      final ahead = center.step(direction);
      final left = center.step(direction.turnLeft());
      final map = _map({
        ahead: {direction},
        left: {direction},
      });
      final image = await _render(
        map,
        PlayerState(position: center, facing: direction),
      );
      if (reference == null) {
        reference = image;
      } else {
        expect(listEquals(image, reference), isTrue, reason: '$direction');
      }
    }
  });

  test('正面の壁と位置・向きの変化を描画に反映する', () async {
    final map = _map({
      center: {Direction.north},
    });
    const north = PlayerState(position: center, facing: Direction.north);
    final closed = await _render(map, north);
    final turned = await _render(map, north.turnRight());
    final moved = await _render(
      map,
      const PlayerState(position: GridPosition(3, 4), facing: Direction.north),
    );

    expect(listEquals(closed, turned), isFalse);
    expect(listEquals(closed, moved), isFalse);
    expect(_isLit(closed, 20, 100), isTrue);
    expect(_isLit(closed, 100, 100), isFalse);
  });

  test('左右の開口から隣接マスの壁が見え、側壁はそれを遮る', () async {
    const player = PlayerState(position: center, facing: Direction.north);
    final open = await _render(_map({}), player);
    for (final direction in [Direction.west, Direction.east]) {
      final neighbor = center.step(direction);
      final adjacentWall = await _render(
        _map({
          neighbor: {Direction.north},
        }),
        player,
      );
      final blocked = await _render(
        _map({
          center: {direction},
        }),
        player,
      );
      final blockedWithNeighbor = await _render(
        _map({
          center: {direction},
          neighbor: {Direction.north},
        }),
        player,
      );

      expect(listEquals(open, adjacentWall), isFalse, reason: '$direction');
      expect(
        _sameLitPixels(blocked, blockedWithNeighbor),
        isTrue,
        reason: '$direction',
      );
    }
  });

  test('正面の壁の後ろの線は見えない', () async {
    const player = PlayerState(position: center, facing: Direction.north);
    final ahead = center.step(Direction.north);
    final front = await _render(
      _map({
        center: {Direction.north},
      }),
      player,
    );
    final behind = await _render(
      _map({
        center: {Direction.north},
        ahead: {Direction.north},
      }),
      player,
    );

    expect(listEquals(front, behind), isTrue);
  });

  test('共有辺の片側の壁・通行不可マス・マップ端を壁として描く', () async {
    const player = PlayerState(position: center, facing: Direction.north);
    final ahead = center.step(Direction.north);
    final fromPlayer = await _render(
      _map({
        center: {Direction.north},
      }),
      player,
    );
    final fromNeighbor = await _render(
      _map({
        ahead: {Direction.south},
      }),
      player,
    );
    final unwalkable = await _render(_map({}, blocked: {ahead}), player);
    final edge = await _render(
      DungeonMap([List.generate(7, (_) => DungeonCell(isWalkable: true))]),
      const PlayerState(position: GridPosition(3, 0), facing: Direction.north),
    );

    expect(listEquals(fromPlayer, fromNeighbor), isTrue);
    expect(_sameLitPixels(fromPlayer, unwalkable), isTrue);
    expect(_isLit(edge, 100, 20), isTrue);
    expect(_isLit(edge, 100, 100), isFalse);
  });
}

DungeonMap _map(
  Map<GridPosition, Set<Direction>> walls, {
  Set<GridPosition> blocked = const {},
}) {
  return DungeonMap(
    List.generate(
      7,
      (y) => List.generate(7, (x) {
        final position = GridPosition(x, y);
        return DungeonCell(
          isWalkable: !blocked.contains(position),
          walls: walls[position] ?? const {},
        );
      }),
    ),
  );
}

Future<Uint8List> _render(DungeonMap map, PlayerState player) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawColor(Colors.black, BlendMode.src);
  DungeonPainter(map: map, player: player).paint(canvas, const Size(200, 200));
  final picture = recorder.endRecording();
  final image = await picture.toImage(200, 200);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return bytes!.buffer.asUint8List();
}

bool _isLit(Uint8List pixels, int x, int y) => pixels[(y * 200 + x) * 4] > 0;

bool _sameLitPixels(Uint8List a, Uint8List b) {
  for (var i = 0; i < a.length; i += 4) {
    if ((a[i] > 0) != (b[i] > 0)) return false;
  }
  return true;
}
