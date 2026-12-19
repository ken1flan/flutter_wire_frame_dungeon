import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_wire_frame_dungeon/exploration.dart';

void main() {
  group('DungeonMap', () {
    test('fixed map has a walkable start position', () {
      expect(DungeonMap.fixed.isWalkable(DungeonMap.startPosition), isTrue);
    });

    test('initial player faces a walkable tile', () {
      final player = PlayerState.initial;

      expect(player.position, DungeonMap.startPosition);
      expect(DungeonMap.fixed.isWalkable(player.position), isTrue);
      expect(
        DungeonMap.fixed.isWalkable(player.position.step(player.facing)),
        isTrue,
      );
    });

    test('positions outside the map are not walkable', () {
      final map = DungeonMap([
        [DungeonTile.floor, DungeonTile.floor],
        [DungeonTile.floor, DungeonTile.floor],
      ]);

      expect(map.isWalkable(const GridPosition(-1, 0)), isFalse);
      expect(map.isWalkable(const GridPosition(0, 2)), isFalse);
    });

    test('rejects empty or non-rectangular maps', () {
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

    test('moves one tile in every facing direction', () {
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

    test('turns left and right while preserving position', () {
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

    test('does not move into a wall or beyond the map', () {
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
