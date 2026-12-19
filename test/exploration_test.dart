import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_wire_frame_dungeon/exploration.dart';

void main() {
  group('DungeonMap', () {
    test('固定マップの開始位置は通行可能', () {
      expect(DungeonMap.fixed.isWalkable(DungeonMap.startPosition), isTrue);
    });

    test('初期プレイヤーは通行可能なマスを向く', () {
      final player = PlayerState.initial;

      expect(player.position, DungeonMap.startPosition);
      expect(DungeonMap.fixed.isWalkable(player.position), isTrue);
      expect(
        DungeonMap.fixed.isWalkable(player.position.step(player.facing)),
        isTrue,
      );
    });

    test('マップ外の座標は通行不可', () {
      final map = DungeonMap([
        [DungeonTile.floor, DungeonTile.floor],
        [DungeonTile.floor, DungeonTile.floor],
      ]);

      expect(map.isWalkable(const GridPosition(-1, 0)), isFalse);
      expect(map.isWalkable(const GridPosition(0, 2)), isFalse);
    });

    test('空または矩形でないマップを拒否する', () {
      expect(() => DungeonMap([]), throwsArgumentError);
      expect(
        () => DungeonMap([
          [DungeonTile.floor],
          [DungeonTile.floor, DungeonTile.wall],
        ]),
        throwsArgumentError,
      );
    });
  });

  group('PlayerState', () {
    final openMap = DungeonMap([
      [
        DungeonTile.wall,
        DungeonTile.wall,
        DungeonTile.wall,
        DungeonTile.wall,
        DungeonTile.wall,
      ],
      [
        DungeonTile.wall,
        DungeonTile.floor,
        DungeonTile.floor,
        DungeonTile.floor,
        DungeonTile.wall,
      ],
      [
        DungeonTile.wall,
        DungeonTile.floor,
        DungeonTile.floor,
        DungeonTile.floor,
        DungeonTile.wall,
      ],
      [
        DungeonTile.wall,
        DungeonTile.floor,
        DungeonTile.floor,
        DungeonTile.floor,
        DungeonTile.wall,
      ],
      [
        DungeonTile.wall,
        DungeonTile.wall,
        DungeonTile.wall,
        DungeonTile.wall,
        DungeonTile.wall,
      ],
    ]);

    test('向いている各方向へ1マス移動する', () {
      const start = GridPosition(2, 2);
      final expectedPositions = {
        Direction.north: const GridPosition(2, 1),
        Direction.east: const GridPosition(3, 2),
        Direction.south: const GridPosition(2, 3),
        Direction.west: const GridPosition(1, 2),
      };

      for (final entry in expectedPositions.entries) {
        final player = PlayerState(position: start, facing: entry.key);

        expect(player.moveForward(openMap).position, entry.value);
      }
    });

    test('位置を保って左右に旋回する', () {
      const position = GridPosition(2, 2);
      const expectedLeft = {
        Direction.north: Direction.west,
        Direction.west: Direction.south,
        Direction.south: Direction.east,
        Direction.east: Direction.north,
      };
      const expectedRight = {
        Direction.north: Direction.east,
        Direction.east: Direction.south,
        Direction.south: Direction.west,
        Direction.west: Direction.north,
      };

      for (final direction in Direction.values) {
        final player = PlayerState(position: position, facing: direction);

        expect(player.turnLeft().facing, expectedLeft[direction]);
        expect(player.turnLeft().position, position);
        expect(player.turnRight().facing, expectedRight[direction]);
        expect(player.turnRight().position, position);
      }
    });

    test('壁やマップ外へは移動しない', () {
      final wallAhead = PlayerState(
        position: const GridPosition(3, 1),
        facing: Direction.south,
      );
      final atEdge = PlayerState(
        position: const GridPosition(0, 1),
        facing: Direction.west,
      );
      final edgeMap = DungeonMap([
        [DungeonTile.floor, DungeonTile.floor],
        [DungeonTile.floor, DungeonTile.floor],
      ]);

      expect(
        wallAhead.moveForward(DungeonMap.fixed).position,
        wallAhead.position,
      );
      expect(atEdge.moveForward(edgeMap).position, atEdge.position);
    });
  });
}
