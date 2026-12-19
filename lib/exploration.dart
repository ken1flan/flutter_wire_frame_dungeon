enum DungeonTile { wall, floor }

enum Direction {
  north,
  east,
  south,
  west;

  Direction turnLeft() => switch (this) {
    north => west,
    west => south,
    south => east,
    east => north,
  };

  Direction turnRight() => switch (this) {
    north => east,
    east => south,
    south => west,
    west => north,
  };
}

final class GridPosition {
  const GridPosition(this.x, this.y);

  final int x;
  final int y;

  GridPosition step(Direction direction) => switch (direction) {
    Direction.north => GridPosition(x, y - 1),
    Direction.east => GridPosition(x + 1, y),
    Direction.south => GridPosition(x, y + 1),
    Direction.west => GridPosition(x - 1, y),
  };

  @override
  bool operator ==(Object other) =>
      other is GridPosition && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

final class DungeonMap {
  DungeonMap(List<List<DungeonTile>> tiles)
    : _tiles = List.unmodifiable(
        tiles.map((row) => List<DungeonTile>.unmodifiable(row)),
      ) {
    if (_tiles.isEmpty || _tiles.first.isEmpty) {
      throw ArgumentError.value(tiles, 'tiles', 'Map must not be empty.');
    }

    final width = _tiles.first.length;
    if (_tiles.any((row) => row.length != width)) {
      throw ArgumentError.value(
        tiles,
        'tiles',
        'Map rows must have equal width.',
      );
    }
  }

  static final fixed = DungeonMap([
    [
      DungeonTile.wall,
      DungeonTile.wall,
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
      DungeonTile.floor,
      DungeonTile.floor,
      DungeonTile.wall,
    ],
    [
      DungeonTile.wall,
      DungeonTile.floor,
      DungeonTile.floor,
      DungeonTile.wall,
      DungeonTile.floor,
      DungeonTile.floor,
      DungeonTile.wall,
    ],
    [
      DungeonTile.wall,
      DungeonTile.floor,
      DungeonTile.floor,
      DungeonTile.floor,
      DungeonTile.floor,
      DungeonTile.floor,
      DungeonTile.wall,
    ],
    [
      DungeonTile.wall,
      DungeonTile.floor,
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
      DungeonTile.wall,
      DungeonTile.wall,
    ],
  ]);

  static const startPosition = GridPosition(1, 1);

  final List<List<DungeonTile>> _tiles;

  int get width => _tiles.first.length;
  int get height => _tiles.length;

  bool isWalkable(GridPosition position) =>
      position.x >= 0 &&
      position.x < width &&
      position.y >= 0 &&
      position.y < height &&
      _tiles[position.y][position.x] == DungeonTile.floor;
}

final class PlayerState {
  const PlayerState({required this.position, required this.facing});

  static const initial = PlayerState(
    position: DungeonMap.startPosition,
    facing: Direction.east,
  );

  final GridPosition position;
  final Direction facing;

  PlayerState turnLeft() =>
      PlayerState(position: position, facing: facing.turnLeft());

  PlayerState turnRight() =>
      PlayerState(position: position, facing: facing.turnRight());

  PlayerState moveForward(DungeonMap map) {
    final nextPosition = position.step(facing);
    if (!map.isWalkable(nextPosition)) {
      return this;
    }

    return PlayerState(position: nextPosition, facing: facing);
  }
}
