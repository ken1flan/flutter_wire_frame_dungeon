import 'exploration.dart';

enum CombatOutcome { ongoing, victory, defeat }

enum CombatAction { attack, wait, useItem }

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

final class PartyMemberState {
  const PartyMemberState({
    required this.progression,
    required this.hp,
    this.healingItems = 3,
  });

  static const initial = PartyMemberState(
    progression: PlayerProgression.initial,
    hp: GameState.initialPlayerMaxHp,
    healingItems: 3,
  );

  final PlayerProgression progression;
  final int hp;
  final int healingItems;

  int get maxHp => progression.maxHp;
  bool get isAlive => hp > 0;
}

final class AttackResult {
  AttackResult({
    required this.state,
    required this.outcome,
    required List<PartyMemberState> partyAfter,
    required List<CombatAction?> actionsPerformed,
    required List<int> attackDamageByMember,
    required List<int> healingAmountByMember,
    required List<int?> healingTargetByMember,
    required List<int> experienceGainedByMember,
    required List<bool> leveledUpByMember,
    required this.enemyHpAfter,
    required this.counterTargetIndex,
    required this.counterDamage,
  }) : partyAfter = List.unmodifiable(partyAfter),
       actionsPerformed = List.unmodifiable(actionsPerformed),
       attackDamageByMember = List.unmodifiable(attackDamageByMember),
       healingAmountByMember = List.unmodifiable(healingAmountByMember),
       healingTargetByMember = List.unmodifiable(healingTargetByMember),
       experienceGainedByMember = List.unmodifiable(experienceGainedByMember),
       leveledUpByMember = List.unmodifiable(leveledUpByMember);

  final GameState state;
  final CombatOutcome outcome;

  /// Party status at the end of the battle turn, before a defeat reset.
  final List<PartyMemberState> partyAfter;
  final List<CombatAction?> actionsPerformed;
  final List<int> attackDamageByMember;
  final List<int> healingAmountByMember;
  final List<int?> healingTargetByMember;
  final List<int> experienceGainedByMember;
  final List<bool> leveledUpByMember;
  final int enemyHpAfter;
  final int? counterTargetIndex;
  final int counterDamage;

  int get experienceGained =>
      experienceGainedByMember.fold(0, (total, gained) => total + gained);

  bool get leveledUp => leveledUpByMember.any((leveledUp) => leveledUp);
}

final class GameState {
  GameState._({
    required this.player,
    required List<PartyMemberState> party,
    required this.enemyHp,
    required this.enemyDefeated,
    required this.hasReturned,
  }) : party = List.unmodifiable(party);

  factory GameState.inBattle({
    required PlayerState player,
    required int enemyHp,
    List<PartyMemberState> party = initialParty,
  }) {
    if (player.position != enemyPosition) {
      throw ArgumentError.value(
        player.position,
        'player',
        'Must be on the enemy position.',
      );
    }
    if (party.length != 2 || party.every((member) => !member.isAlive)) {
      throw ArgumentError.value(
        party,
        'party',
        'Must contain exactly two members and at least one living member.',
      );
    }
    for (final member in party) {
      if (member.hp < 0 || member.hp > member.maxHp) {
        throw ArgumentError.value(
          member.hp,
          'party',
          'Each member HP must be between 0 and ${member.maxHp}.',
        );
      }
      if (member.healingItems < 0) {
        throw ArgumentError.value(
          member.healingItems,
          'party',
          'Each member must have a non-negative healing item count.',
        );
      }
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
      party: party,
      enemyHp: enemyHp,
      enemyDefeated: false,
      hasReturned: false,
    );
  }

  factory GameState.exploration({
    PlayerState player = PlayerState.initial,
    List<PartyMemberState> party = initialParty,
  }) {
    if (party.length != 2 || party.every((member) => !member.isAlive)) {
      throw ArgumentError.value(
        party,
        'party',
        'Must contain exactly two members and at least one living member.',
      );
    }
    for (final member in party) {
      if (member.hp < 0 ||
          member.hp > member.maxHp ||
          member.healingItems < 0) {
        throw ArgumentError.value(
          member,
          'party',
          'Each member must have valid HP and healing item count.',
        );
      }
    }
    if (!DungeonMap.fixed.isWalkable(player.position)) {
      throw ArgumentError.value(
        player,
        'player',
        'Must be on a walkable position.',
      );
    }
    return GameState._(
      player: player,
      party: party,
      enemyHp: null,
      enemyDefeated: false,
      hasReturned: false,
    );
  }

  static const initialPlayerMaxHp = 10;
  static const playerDamage = 5;
  static const maxEnemyHp = 12;
  static const enemyDamage = 4;
  static const enemyPosition = GridPosition(2, 2);
  static const initialParty = [
    PartyMemberState.initial,
    PartyMemberState.initial,
  ];

  static final initial = GameState._(
    player: PlayerState.initial,
    party: initialParty,
    enemyHp: null,
    enemyDefeated: false,
    hasReturned: false,
  );

  Map<String, Object> toJson() => {
    'version': 1,
    'playerX': player.position.x,
    'playerY': player.position.y,
    'facing': player.facing.name,
    'party': [
      for (final member in party)
        {
          'experience': member.progression.experience,
          'hp': member.hp,
          'healingItems': member.healingItems,
        },
    ],
    'enemyDefeated': enemyDefeated,
    'hasReturned': hasReturned,
  };

  factory GameState.fromJson(Map<String, Object?> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unsupported save version.');
    }
    final playerX = json['playerX'];
    final playerY = json['playerY'];
    final facingName = json['facing'];
    final partyJson = json['party'];
    final enemyDefeated = json['enemyDefeated'];
    final hasReturned = json['hasReturned'];
    if (playerX is! int ||
        playerY is! int ||
        facingName is! String ||
        partyJson is! List ||
        partyJson.length != 2 ||
        enemyDefeated is! bool ||
        hasReturned is! bool) {
      throw const FormatException('Invalid saved game state.');
    }

    final facing = switch (facingName) {
      'north' => Direction.north,
      'east' => Direction.east,
      'south' => Direction.south,
      'west' => Direction.west,
      _ => null,
    };
    if (facing == null) {
      throw const FormatException('Invalid saved facing.');
    }

    final party = <PartyMemberState>[];
    for (final item in partyJson) {
      if (item is! Map) {
        throw const FormatException('Invalid saved party.');
      }
      final experience = item['experience'];
      final hp = item['hp'];
      final healingItems = item['healingItems'] ?? 3;
      if (experience is! int || hp is! int) {
        throw const FormatException('Invalid saved party member.');
      }
      if (healingItems is! int || healingItems < 0) {
        throw const FormatException('Invalid saved healing item count.');
      }
      party.add(
        PartyMemberState(
          progression: PlayerProgression.fromExperience(experience),
          hp: hp,
          healingItems: healingItems,
        ),
      );
    }

    final player = PlayerState(
      position: GridPosition(playerX, playerY),
      facing: facing,
    );
    final state = GameState._(
      player: player,
      party: party,
      enemyHp: null,
      enemyDefeated: enemyDefeated,
      hasReturned: hasReturned,
    );
    if (!DungeonMap.fixed.isWalkable(player.position) ||
        party.any((member) => member.hp < 0 || member.hp > member.maxHp)) {
      throw const FormatException('Saved game state is out of range.');
    }
    return state;
  }

  final PlayerState player;
  final List<PartyMemberState> party;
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
        party: party,
        enemyHp: null,
        enemyDefeated: enemyDefeated,
        hasReturned: true,
      );
    }

    return GameState._(
      player: moved,
      party: party,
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

  GameState useHealingItem({
    required int sourceIndex,
    required int targetIndex,
  }) {
    _requireExploration();
    if (sourceIndex < 0 ||
        sourceIndex >= party.length ||
        targetIndex < 0 ||
        targetIndex >= party.length) {
      throw ArgumentError.value(
        [sourceIndex, targetIndex],
        'item indexes',
        'Must identify party members.',
      );
    }
    final source = party[sourceIndex];
    final target = party[targetIndex];
    if (!source.isAlive || source.healingItems < 1) {
      throw StateError('The healing item cannot be used.');
    }
    if (!target.isAlive) {
      throw StateError('The target is defeated.');
    }

    final updatedParty = List<PartyMemberState>.of(party);
    updatedParty[sourceIndex] = PartyMemberState(
      progression: source.progression,
      hp: source.hp,
      healingItems: source.healingItems - 1,
    );
    final healedHp = target.hp + 5;
    updatedParty[targetIndex] = PartyMemberState(
      progression: target.progression,
      hp: healedHp > target.maxHp ? target.maxHp : healedHp,
      healingItems: targetIndex == sourceIndex
          ? source.healingItems - 1
          : target.healingItems,
    );
    return GameState._(
      player: player,
      party: updatedParty,
      enemyHp: enemyHp,
      enemyDefeated: enemyDefeated,
      hasReturned: hasReturned,
    );
  }

  AttackResult executeTurn(
    List<CombatAction?> actions, {
    List<int?>? itemTargets,
  }) {
    final currentEnemyHp = enemyHp;
    if (currentEnemyHp == null) {
      throw StateError('Cannot execute a turn outside battle.');
    }
    if (actions.length != party.length ||
        List.generate(
          party.length,
          (index) => index,
        ).any((index) => party[index].isAlive != (actions[index] != null))) {
      throw ArgumentError.value(
        actions,
        'actions',
        'Each living member must have an action and each KO member must not.',
      );
    }
    final resolvedItemTargets =
        itemTargets ?? List<int?>.filled(party.length, null);
    if (resolvedItemTargets.length != party.length) {
      throw ArgumentError.value(
        resolvedItemTargets,
        'itemTargets',
        'Each action must have a matching item target slot.',
      );
    }

    var remainingEnemyHp = currentEnemyHp;
    final remainingParty = List<PartyMemberState>.of(party);
    final attackDamageByMember = List<int>.filled(party.length, 0);
    final healingAmountByMember = List<int>.filled(party.length, 0);
    final healingTargetByMember = List<int?>.filled(party.length, null);
    final actionsPerformed = List<CombatAction?>.filled(party.length, null);

    for (var index = 0; index < party.length; index++) {
      final action = actions[index];
      if (action == null) continue;
      actionsPerformed[index] = action;
      if (action == CombatAction.wait) continue;
      if (action == CombatAction.useItem) {
        final source = remainingParty[index];
        if (source.healingItems < 1) {
          throw StateError('The healing item cannot be used.');
        }
        final targetIndex = resolvedItemTargets[index];
        if (targetIndex == null ||
            targetIndex < 0 ||
            targetIndex >= remainingParty.length ||
            !remainingParty[targetIndex].isAlive) {
          throw ArgumentError.value(
            targetIndex,
            'itemTargets',
            'The healing item target must be a living party member.',
          );
        }
        final target = remainingParty[targetIndex];
        final healedHp = target.hp + 5;
        final nextHp = healedHp > target.maxHp ? target.maxHp : healedHp;
        healingAmountByMember[index] = nextHp - target.hp;
        healingTargetByMember[index] = targetIndex;
        remainingParty[index] = PartyMemberState(
          progression: source.progression,
          hp: source.hp,
          healingItems: source.healingItems - 1,
        );
        remainingParty[targetIndex] = PartyMemberState(
          progression: target.progression,
          hp: nextHp,
          healingItems: targetIndex == index
              ? source.healingItems - 1
              : target.healingItems,
        );
        continue;
      }

      final damage = remainingEnemyHp < playerDamage
          ? remainingEnemyHp
          : playerDamage;
      remainingEnemyHp -= damage;
      attackDamageByMember[index] = damage;
      if (remainingEnemyHp == 0) break;
    }

    var counterTargetIndex = -1;
    var counterDamage = 0;
    if (remainingEnemyHp > 0) {
      counterTargetIndex = remainingParty.indexWhere(
        (member) => member.isAlive,
      );
      if (counterTargetIndex >= 0) {
        final target = remainingParty[counterTargetIndex];
        counterDamage = target.hp < enemyDamage ? target.hp : enemyDamage;
        remainingParty[counterTargetIndex] = PartyMemberState(
          progression: target.progression,
          hp: target.hp - counterDamage,
          healingItems: target.healingItems,
        );
      }
    }

    final experienceGainedByMember = List<int>.filled(party.length, 0);
    final leveledUpByMember = List<bool>.filled(party.length, false);
    final outcome = remainingEnemyHp == 0
        ? CombatOutcome.victory
        : remainingParty.every((member) => !member.isAlive)
        ? CombatOutcome.defeat
        : CombatOutcome.ongoing;

    if (outcome == CombatOutcome.victory) {
      for (var index = 0; index < remainingParty.length; index++) {
        final member = remainingParty[index];
        if (!member.isAlive) continue;

        final progression = member.progression.afterVictory();
        remainingParty[index] = PartyMemberState(
          progression: progression,
          hp: member.hp,
          healingItems: member.healingItems,
        );
        experienceGainedByMember[index] = PlayerProgression.victoryExperience;
        leveledUpByMember[index] = progression.level > member.progression.level;
      }
    }

    final nextState = switch (outcome) {
      CombatOutcome.victory => GameState._(
        player: player,
        party: remainingParty,
        enemyHp: null,
        enemyDefeated: true,
        hasReturned: false,
      ),
      CombatOutcome.defeat => _resetExploration(),
      CombatOutcome.ongoing => GameState._(
        player: player,
        party: remainingParty,
        enemyHp: remainingEnemyHp,
        enemyDefeated: false,
        hasReturned: false,
      ),
    };

    return AttackResult(
      state: nextState,
      outcome: outcome,
      partyAfter: remainingParty,
      actionsPerformed: actionsPerformed,
      attackDamageByMember: attackDamageByMember,
      healingAmountByMember: healingAmountByMember,
      healingTargetByMember: healingTargetByMember,
      experienceGainedByMember: experienceGainedByMember,
      leveledUpByMember: leveledUpByMember,
      enemyHpAfter: remainingEnemyHp,
      counterTargetIndex: counterTargetIndex < 0 ? null : counterTargetIndex,
      counterDamage: counterDamage,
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
    party: [
      for (final member in party)
        PartyMemberState(
          progression: member.progression,
          hp: member.maxHp,
          healingItems: member.healingItems,
        ),
    ],
    enemyHp: null,
    enemyDefeated: false,
    hasReturned: false,
  );

  GameState _withPlayer(PlayerState nextPlayer) => GameState._(
    player: nextPlayer,
    party: party,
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
