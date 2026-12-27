import 'exploration.dart';

enum CombatOutcome { ongoing, victory, defeat }

final class PlayerProgression {
  const PlayerProgression._(this.experience, this.level);

  factory PlayerProgression.fromExperience(int experience) {
    if (experience < 0) {
      throw ArgumentError.value(
        experience,
        'experience',
        'Must not be negative.',
      );
    }
    var level = 1;
    while (experience >= 5 * (level + 1) * level) {
      level++;
    }
    return PlayerProgression._(experience, level);
  }

  static const initial = PlayerProgression._(0, 1);
  static const victoryExperience = 10;

  final int experience;
  final int level;

  int get maxHp => GameState.initialPlayerMaxHp + (level - 1) * 2;

  PlayerProgression afterVictory() =>
      PlayerProgression.fromExperience(experience + victoryExperience);
}

final class AttackResult {
  const AttackResult({
    required this.state,
    required this.outcome,
    required this.playerHpAfter,
    required this.enemyHpAfter,
    required this.experienceGained,
    required this.leveledUp,
  });

  final GameState state;
  final CombatOutcome outcome;

  /// HP after the attack and before any defeat reset.
  final int playerHpAfter;
  final int enemyHpAfter;
  final int experienceGained;
  final bool leveledUp;
}

final class GameState {
  const GameState._({
    required this.player,
    required this.progression,
    required this.playerHp,
    required this.enemyHp,
    required this.enemyDefeated,
    required this.hasReturned,
  });

  factory GameState.inBattle({
    required PlayerState player,
    required int playerHp,
    required int enemyHp,
    PlayerProgression progression = PlayerProgression.initial,
  }) {
    if (player.position != enemyPosition) {
      throw ArgumentError.value(
        player.position,
        'player',
        'Must be on the enemy position.',
      );
    }
    if (playerHp < 1 || playerHp > progression.maxHp) {
      throw ArgumentError.value(
        playerHp,
        'playerHp',
        'Must be between 1 and ${progression.maxHp}.',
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
      progression: progression,
      playerHp: playerHp,
      enemyHp: enemyHp,
      enemyDefeated: false,
      hasReturned: false,
    );
  }

  static const initialPlayerMaxHp = 10;
  static const playerDamage = 5;
  static const maxEnemyHp = 12;
  static const enemyDamage = 4;
  static const enemyPosition = GridPosition(2, 2);

  static const initial = GameState._(
    player: PlayerState.initial,
    progression: PlayerProgression.initial,
    playerHp: initialPlayerMaxHp,
    enemyHp: null,
    enemyDefeated: false,
    hasReturned: false,
  );

  final PlayerState player;
  final PlayerProgression progression;
  final int playerHp;
  final int? enemyHp;
  final bool enemyDefeated;
  final bool hasReturned;

  bool get inBattle => enemyHp != null;
  int get maxPlayerHp => progression.maxHp;

  GameState moveForward() {
    _requireExploration();
    final moved = player.moveForward(DungeonMap.fixed);
    if (identical(moved, player)) return this;

    if (moved.position == DungeonMap.exitPosition) {
      return GameState._(
        player: PlayerState.initial,
        progression: progression,
        playerHp: playerHp,
        enemyHp: null,
        enemyDefeated: enemyDefeated,
        hasReturned: true,
      );
    }

    return GameState._(
      player: moved,
      progression: progression,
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
      final nextProgression = progression.afterVictory();
      return AttackResult(
        state: GameState._(
          player: player,
          progression: nextProgression,
          playerHp: playerHp,
          enemyHp: null,
          enemyDefeated: true,
          hasReturned: false,
        ),
        outcome: CombatOutcome.victory,
        playerHpAfter: playerHp,
        enemyHpAfter: 0,
        experienceGained: PlayerProgression.victoryExperience,
        leveledUp: nextProgression.level > progression.level,
      );
    }

    final remainingPlayerHp = (playerHp - enemyDamage).clamp(0, maxPlayerHp);
    if (remainingPlayerHp == 0) {
      return AttackResult(
        state: _resetExploration(),
        outcome: CombatOutcome.defeat,
        playerHpAfter: 0,
        enemyHpAfter: remainingEnemyHp,
        experienceGained: 0,
        leveledUp: false,
      );
    }

    return AttackResult(
      state: GameState._(
        player: player,
        progression: progression,
        playerHp: remainingPlayerHp,
        enemyHp: remainingEnemyHp,
        enemyDefeated: false,
        hasReturned: false,
      ),
      outcome: CombatOutcome.ongoing,
      playerHpAfter: remainingPlayerHp,
      enemyHpAfter: remainingEnemyHp,
      experienceGained: 0,
      leveledUp: false,
    );
  }

  GameState restart() {
    if (!hasReturned) {
      throw StateError('Cannot restart before returning.');
    }
    return _resetExploration();
  }

  GameState _resetExploration() => GameState._(
    player: PlayerState.initial,
    progression: progression,
    playerHp: maxPlayerHp,
    enemyHp: null,
    enemyDefeated: false,
    hasReturned: false,
  );

  GameState _withPlayer(PlayerState nextPlayer) => GameState._(
    player: nextPlayer,
    progression: progression,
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
