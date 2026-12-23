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

  Direction get opposite => switch (this) {
    north => south,
    east => west,
    south => north,
    west => east,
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

final class DungeonCell {
  DungeonCell({required this.isWalkable, Set<Direction> walls = const {}})
    : walls = Set.unmodifiable(walls);

  final bool isWalkable;
  final Set<Direction> walls;

  bool hasWall(Direction direction) => walls.contains(direction);
}

DungeonCell _floorCell({Set<Direction> walls = const {}}) =>
    DungeonCell(isWalkable: true, walls: walls);

final class DungeonMap {
  DungeonMap(List<List<DungeonCell>> cells)
    : _cells = List.unmodifiable(
        cells.map((row) => List<DungeonCell>.unmodifiable(row)),
      ) {
    if (_cells.isEmpty || _cells.first.isEmpty) {
      throw ArgumentError.value(cells, 'cells', 'Map must not be empty.');
    }

    final width = _cells.first.length;
    if (_cells.any((row) => row.length != width)) {
      throw ArgumentError.value(
        cells,
        'cells',
        'Map rows must have equal width.',
      );
    }
  }

  static final fixed = DungeonMap([
    [_floorCell(), _floorCell(), _floorCell(), _floorCell(), _floorCell()],
    [
      _floorCell(),
      _floorCell(),
      _floorCell(),
      _floorCell(walls: {Direction.west}),
      _floorCell(),
    ],
    [
      _floorCell(),
      _floorCell(walls: {Direction.east}),
      _floorCell(walls: {Direction.west}),
      _floorCell(walls: {Direction.south}),
      _floorCell(),
    ],
    [
      _floorCell(),
      _floorCell(),
      _floorCell(walls: {Direction.south}),
      _floorCell(walls: {Direction.north}),
      _floorCell(),
    ],
    [
      _floorCell(),
      _floorCell(),
      _floorCell(walls: {Direction.north}),
      _floorCell(),
      _floorCell(),
    ],
  ]);

  static const startPosition = GridPosition(1, 1);
  static const exitPosition = GridPosition(4, 4);

  final List<List<DungeonCell>> _cells;

  int get width => _cells.first.length;
  int get height => _cells.length;

  bool isWalkable(GridPosition position) =>
      position.x >= 0 &&
      position.x < width &&
      position.y >= 0 &&
      position.y < height &&
      _cells[position.y][position.x].isWalkable;

  bool hasWall(GridPosition position, Direction direction) {
    if (!isWalkable(position)) {
      return true;
    }

    final destination = position.step(direction);
    if (!isWalkable(destination)) {
      return true;
    }

    final cell = _cells[position.y][position.x];
    final adjacentCell = _cells[destination.y][destination.x];
    // Either cell can declare a shared wall; it blocks movement both ways.
    return cell.hasWall(direction) || adjacentCell.hasWall(direction.opposite);
  }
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
    if (map.hasWall(position, facing)) {
      return this;
    }

    return PlayerState(position: position.step(facing), facing: facing);
  }
}
