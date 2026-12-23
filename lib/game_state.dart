import 'exploration.dart';

enum CombatOutcome { ongoing, victory, defeat }

final class AttackResult {
  const AttackResult({
    required this.state,
    required this.outcome,
    required this.playerHpAfter,
    required this.enemyHpAfter,
  });

  final GameState state;
  final CombatOutcome outcome;

  /// HP after the attack and before any defeat reset.
  final int playerHpAfter;
  final int enemyHpAfter;
}

final class GameState {
  const GameState._({
    required this.player,
    required this.playerHp,
    required this.enemyHp,
    required this.enemyDefeated,
    required this.hasReturned,
  });

  factory GameState.inBattle({
    required PlayerState player,
    required int playerHp,
    required int enemyHp,
  }) {
    if (player.position != enemyPosition) {
      throw ArgumentError.value(
        player.position,
        'player',
        'Must be on the enemy position.',
      );
    }
    if (playerHp < 1 || playerHp > maxPlayerHp) {
      throw ArgumentError.value(
        playerHp,
        'playerHp',
        'Must be between 1 and $maxPlayerHp.',
      );
    }
    if (enemyHp < 1 || enemyHp > maxEnemyHp) {
      throw ArgumentError.value(
        enemyHp,
        'enemyHp',
        'Must be between 1 and $maxEnemyHp.',
      );
    }
    return GameState._(
      player: player,
      playerHp: playerHp,
      enemyHp: enemyHp,
      enemyDefeated: false,
      hasReturned: false,
    );
  }

  static const maxPlayerHp = 10;
  static const playerDamage = 5;
  static const maxEnemyHp = 12;
  static const enemyDamage = 4;
  static const enemyPosition = GridPosition(2, 2);

  static const initial = GameState._(
    player: PlayerState.initial,
    playerHp: maxPlayerHp,
    enemyHp: null,
    enemyDefeated: false,
    hasReturned: false,
  );

  final PlayerState player;
  final int playerHp;
  final int? enemyHp;
  final bool enemyDefeated;
  final bool hasReturned;

  bool get inBattle => enemyHp != null;

  GameState moveForward() {
    _requireExploration();
    final moved = player.moveForward(DungeonMap.fixed);
    if (identical(moved, player)) return this;

    if (moved.position == DungeonMap.exitPosition) {
      return GameState._(
        player: PlayerState.initial,
        playerHp: playerHp,
        enemyHp: null,
        enemyDefeated: enemyDefeated,
        hasReturned: true,
      );
    }

    return GameState._(
      player: moved,
      playerHp: playerHp,
      enemyHp: !enemyDefeated && moved.position == enemyPosition
          ? maxEnemyHp
          : null,
      enemyDefeated: enemyDefeated,
      hasReturned: false,
    );
  }

  GameState turnLeft() {
    _requireExploration();
    return _withPlayer(player.turnLeft());
  }

  GameState turnRight() {
    _requireExploration();
    return _withPlayer(player.turnRight());
  }

  AttackResult attack() {
    final currentEnemyHp = enemyHp;
    if (currentEnemyHp == null) {
      throw StateError('Cannot attack outside battle.');
    }

    final remainingEnemyHp = (currentEnemyHp - playerDamage).clamp(
      0,
      maxEnemyHp,
    );
    if (remainingEnemyHp == 0) {
      return AttackResult(
        state: GameState._(
          player: player,
          playerHp: playerHp,
          enemyHp: null,
          enemyDefeated: true,
          hasReturned: false,
        ),
        outcome: CombatOutcome.victory,
        playerHpAfter: playerHp,
        enemyHpAfter: 0,
      );
    }

    final remainingPlayerHp = (playerHp - enemyDamage).clamp(0, maxPlayerHp);
    if (remainingPlayerHp == 0) {
      return AttackResult(
        state: initial,
        outcome: CombatOutcome.defeat,
        playerHpAfter: 0,
        enemyHpAfter: remainingEnemyHp,
      );
    }

    return AttackResult(
      state: GameState._(
        player: player,
        playerHp: remainingPlayerHp,
        enemyHp: remainingEnemyHp,
        enemyDefeated: false,
        hasReturned: false,
      ),
      outcome: CombatOutcome.ongoing,
      playerHpAfter: remainingPlayerHp,
      enemyHpAfter: remainingEnemyHp,
    );
  }

  GameState _withPlayer(PlayerState nextPlayer) => GameState._(
    player: nextPlayer,
    playerHp: playerHp,
    enemyHp: null,
    enemyDefeated: enemyDefeated,
    hasReturned: false,
  );

  void _requireExploration() {
    if (inBattle) {
      throw StateError('Cannot move or turn during battle.');
    }
    if (hasReturned) {
      throw StateError('Cannot move or turn after returning.');
    }
  }
}
