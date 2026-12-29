import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_wire_frame_dungeon/exploration.dart';
import 'package:flutter_wire_frame_dungeon/game_state.dart';

void main() {
  GameState encounter() =>
      GameState.initial.moveForward().turnRight().moveForward();

  AttackResult attack(GameState state) => state.executeTurn([
    for (final member in state.party)
      if (member.isAlive) CombatAction.attack else null,
  ]);

  PartyMemberState member({int experience = 0, int? hp}) {
    final progression = PlayerProgression.fromExperience(experience);
    return PartyMemberState(
      progression: progression,
      hp: hp ?? progression.maxHp,
    );
  }

  GameState battle({
    List<PartyMemberState>? party,
    int enemyHp = GameState.maxEnemyHp,
  }) => GameState.inBattle(
    player: const PlayerState(
      position: GameState.enemyPosition,
      facing: Direction.south,
    ),
    enemyHp: enemyHp,
    party: party ?? GameState.initialParty,
  );

  test('敵のマスへ進入すると遭遇し、戦闘中は移動・旋回できない', () {
    final state = encounter();

    expect(state.player.position, const GridPosition(2, 2));
    expect(state.player.facing, Direction.south);
    expect(state.inBattle, isTrue);
    expect(state.party, hasLength(2));
    expect(state.party.map((member) => member.hp), [10, 10]);
    expect(state.enemyHp, 12);
    expect(state.moveForward, throwsStateError);
    expect(state.turnLeft, throwsStateError);
    expect(state.turnRight, throwsStateError);
  });

  test('キャンプで個人の傷薬を任意の生存者に使用する', () {
    final before = GameState.exploration(
      party: [
        PartyMemberState(
          progression: member().progression,
          hp: 7,
          healingItems: 3,
        ),
        member(hp: 4),
      ],
    );

    final used = before.useHealingItem(sourceIndex: 0, targetIndex: 1);

    expect(used.party.map((partyMember) => partyMember.hp), [7, 9]);
    expect(used.party.map((partyMember) => partyMember.healingItems), [2, 3]);
  });

  test('戦闘中の傷薬使用は個人所持を減らし敵の反撃を受ける', () {
    final state = battle(party: [member(hp: 6), member(hp: 6)]);

    final result = state.executeTurn(
      [CombatAction.useItem, CombatAction.attack],
      itemTargets: [1, null],
    );

    expect(result.healingAmountByMember, [4, 0]);
    expect(result.healingTargetByMember, [1, null]);
    expect(result.partyAfter.map((partyMember) => partyMember.hp), [2, 10]);
    expect(result.partyAfter.map((partyMember) => partyMember.healingItems), [
      2,
      3,
    ]);
    expect(result.counterTargetIndex, 0);
    expect(result.counterDamage, 4);
  });

  test('安全な拠点状態を保存形式へ変換して復元できる', () {
    var state = GameState.initial.turnLeft().moveForward().turnRight();
    for (var i = 0; i < 3; i++) {
      state = state.moveForward();
    }
    state = state.turnRight();
    for (var i = 0; i < 4; i++) {
      state = state.moveForward();
    }

    expect(state.hasReturned, isTrue);
    final restored = GameState.fromJson(state.toJson());
    expect(restored.hasReturned, isTrue);
    expect(restored.player.position, PlayerState.initial.position);
    expect(restored.player.facing, PlayerState.initial.facing);
    expect(restored.party.map((member) => member.hp), [10, 10]);
    expect(restored.party.map((member) => member.progression.experience), [
      0,
      0,
    ]);
    expect(restored.enemyDefeated, isFalse);
  });

  test('戦闘不能後の入口復帰状態を保存形式へ変換して復元できる', () {
    final defeated = attack(
      battle(
        party: [member(experience: 30, hp: 1), member(experience: 10, hp: 0)],
      ),
    );

    final restored = GameState.fromJson(defeated.state.toJson());
    expect(restored.player.position, PlayerState.initial.position);
    expect(restored.player.facing, PlayerState.initial.facing);
    expect(restored.inBattle, isFalse);
    expect(restored.enemyDefeated, isFalse);
    expect(restored.party.map((member) => member.hp), [14, 12]);
    expect(restored.party.map((member) => member.progression.experience), [
      30,
      10,
    ]);
  });

  test('傷薬の個人所持数を保存形式へ変換して復元できる', () {
    final state = GameState.exploration(
      party: [
        PartyMemberState(
          progression: PlayerProgression.initial,
          hp: 8,
          healingItems: 1,
        ),
        PartyMemberState.initial,
      ],
    );

    final restored = GameState.fromJson(state.toJson());

    expect(restored.party.map((member) => member.healingItems), [1, 3]);
  });

  test('壁に阻まれた移動や旋回では遭遇せず、探索中の攻撃を拒否する', () {
    final beforeWall = GameState.initial.turnRight().moveForward().turnLeft();
    expect(beforeWall.player.position, const GridPosition(1, 2));
    expect(beforeWall.player.facing, Direction.east);
    expect(beforeWall.inBattle, isFalse);
    expect(beforeWall.moveForward(), same(beforeWall));
    expect(beforeWall.inBattle, isFalse);
    expect(() => attack(beforeWall), throwsStateError);
  });

  test('敵を倒さなくても出口へ到達し、帰還・再出発で各人を回復する', () {
    expect(DungeonMap.fixed.isWalkable(DungeonMap.exitPosition), isTrue);

    var state = GameState.initial.turnLeft().moveForward().turnRight();
    for (var i = 0; i < 3; i++) {
      state = state.moveForward();
      expect(state.inBattle, isFalse);
      expect(state.hasReturned, isFalse);
    }
    state = state.turnRight();
    for (var i = 0; i < 4; i++) {
      state = state.moveForward();
    }

    expect(state.hasReturned, isTrue);
    expect(state.player, PlayerState.initial);
    expect(state.party.map((member) => member.hp), [10, 10]);
    expect(state.enemyDefeated, isFalse);
    expect(state.moveForward, throwsStateError);
    expect(state.turnLeft, throwsStateError);
    expect(state.turnRight, throwsStateError);

    final restarted = state.restart();
    expect(restarted.party.map((member) => member.hp), [10, 10]);
    expect(restarted.enemyDefeated, isFalse);
  });

  test('生存者全員が固定順で攻撃し、敵の反撃は1回だけ', () {
    final firstTurn = attack(encounter());

    expect(firstTurn.outcome, CombatOutcome.ongoing);
    expect(firstTurn.attackDamageByMember, [5, 5]);
    expect(firstTurn.enemyHpAfter, 2);
    expect(firstTurn.counterTargetIndex, 0);
    expect(firstTurn.counterDamage, 4);
    expect(firstTurn.partyAfter.map((member) => member.hp), [6, 10]);
    expect(firstTurn.state.enemyHp, 2);

    final victory = attack(firstTurn.state);
    expect(victory.outcome, CombatOutcome.victory);
    expect(victory.attackDamageByMember, [2, 0]);
    expect(victory.enemyHpAfter, 0);
    expect(victory.counterTargetIndex, isNull);
    expect(victory.partyAfter.map((member) => member.hp), [6, 10]);
    expect(victory.experienceGainedByMember, [10, 10]);
    expect(victory.leveledUpByMember, [true, true]);
    expect(victory.state.party.map((member) => member.progression.experience), [
      10,
      10,
    ]);
    expect(victory.state.party.map((member) => member.progression.level), [
      2,
      2,
    ]);
    expect(victory.state.party.map((member) => member.maxHp), [12, 12]);
    expect(victory.state.enemyDefeated, isTrue);
    expect(victory.state.enemyHp, isNull);
    expect(() => attack(victory.state), throwsStateError);

    final revisit = victory.state
        .moveForward()
        .turnRight()
        .turnRight()
        .moveForward();
    expect(revisit.player.position, GameState.enemyPosition);
    expect(revisit.inBattle, isFalse);
    expect(revisit.party.map((member) => member.hp), [6, 10]);
  });

  test('個人KO後は生存者が戦い、勝利経験値は生存者だけに付与する', () {
    final firstTurn = attack(battle(party: [member(hp: 3), member()]));

    expect(firstTurn.outcome, CombatOutcome.ongoing);
    expect(firstTurn.attackDamageByMember, [5, 5]);
    expect(firstTurn.partyAfter.map((member) => member.hp), [0, 10]);
    expect(firstTurn.counterTargetIndex, 0);

    final victory = attack(firstTurn.state);
    expect(victory.outcome, CombatOutcome.victory);
    expect(victory.attackDamageByMember, [0, 2]);
    expect(victory.partyAfter.map((member) => member.hp), [0, 10]);
    expect(victory.experienceGainedByMember, [0, 10]);
    expect(victory.state.party.map((member) => member.progression.experience), [
      0,
      10,
    ]);
  });

  test('先頭がKO済みなら次の生存者が攻撃と反撃を受ける', () {
    final turn = attack(battle(party: [member(hp: 0), member()]));

    expect(turn.outcome, CombatOutcome.ongoing);
    expect(turn.attackDamageByMember, [0, 5]);
    expect(turn.counterTargetIndex, 1);
    expect(turn.partyAfter.map((member) => member.hp), [0, 6]);
  });

  test('全滅時は入口に戻して全回復し、個人ごとの成長を保持する', () {
    final defeated = attack(
      battle(
        party: [member(experience: 30, hp: 1), member(experience: 10, hp: 0)],
      ),
    );

    expect(defeated.outcome, CombatOutcome.defeat);
    expect(defeated.partyAfter.map((member) => member.hp), [0, 0]);
    expect(defeated.enemyHpAfter, 7);
    expect(defeated.state.player, PlayerState.initial);
    expect(defeated.state.party.map((member) => member.hp), [14, 12]);
    expect(
      defeated.state.party.map((member) => member.progression.experience),
      [30, 10],
    );
    expect(defeated.state.inBattle, isFalse);
    expect(defeated.state.enemyDefeated, isFalse);

    final again = defeated.state.moveForward().turnRight().moveForward();
    expect(again.enemyHp, 12);
    expect(again.party.map((member) => member.progression.experience), [
      30,
      10,
    ]);
  });

  test('累積経験値の閾値に従い各人のレベルと最大HPが増える', () {
    for (final (exp, level, maxHp) in [
      (0, 1, 10),
      (9, 1, 10),
      (10, 2, 12),
      (29, 2, 12),
      (30, 3, 14),
      (59, 3, 14),
      (60, 4, 16),
      (99, 4, 16),
      (100, 5, 18),
      (150, 6, 20),
    ]) {
      final progression = PlayerProgression.fromExperience(exp);
      expect(progression.experience, exp);
      expect(progression.level, level);
      expect(progression.maxHp, maxHp);
      expect(member(experience: exp).maxHp, maxHp);
    }
    expect(() => PlayerProgression.fromExperience(-1), throwsArgumentError);
  });

  test('勝利・帰還・再出発を繰り返して両人の成長を保持する', () {
    var state = GameState.initial;
    for (var victoryCount = 1; victoryCount <= 6; victoryCount++) {
      state = state.moveForward().turnRight().moveForward();
      expect(state.inBattle, isTrue);
      while (state.inBattle) {
        state = attack(state).state;
      }
      expect(state.party.map((member) => member.progression.experience), [
        victoryCount * 10,
        victoryCount * 10,
      ]);

      state = state.turnLeft().moveForward().moveForward().turnRight();
      state = state.moveForward().moveForward();
      expect(state.hasReturned, isTrue);

      final progressions = state.party
          .map((member) => member.progression)
          .toList();
      state = state.restart();
      expect(state.party.map((member) => member.progression), progressions);
      expect(
        state.party.map((member) => member.hp),
        state.party.map((member) => member.maxHp),
      );
      expect(state.enemyDefeated, isFalse);
    }
    expect(state.party.map((member) => member.progression.level), [4, 4]);
    expect(state.party.map((member) => member.maxHp), [16, 16]);
    expect(GameState.initial.party.map((member) => member.progression.level), [
      1,
      1,
    ]);
    expect(GameState.initial.party.map((member) => member.hp), [10, 10]);
  });

  test('戦闘状態には敵の位置・有効なHP・生存者が必要', () {
    const player = PlayerState(
      position: GridPosition(2, 2),
      facing: Direction.south,
    );
    expect(
      () => GameState.inBattle(player: PlayerState.initial, enemyHp: 12),
      throwsArgumentError,
    );
    for (final hp in [-1, 11]) {
      expect(
        () => battle(
          party: [
            member(hp: hp),
            member(),
          ],
        ),
        throwsArgumentError,
      );
    }
    for (final hp in [0, 13]) {
      expect(
        () => GameState.inBattle(player: player, enemyHp: hp),
        throwsArgumentError,
      );
    }
    expect(
      () => battle(party: [member(hp: 0), member(hp: 0)]),
      throwsArgumentError,
    );
  });

  test('攻撃と待機は個別に実行され、全員待機でも敵が反撃する', () {
    final mixed = encounter().executeTurn([
      CombatAction.wait,
      CombatAction.attack,
    ]);
    expect(mixed.actionsPerformed, [CombatAction.wait, CombatAction.attack]);
    expect(mixed.attackDamageByMember, [0, 5]);
    expect(mixed.enemyHpAfter, 7);
    expect(mixed.partyAfter.map((member) => member.hp), [6, 10]);

    final waiting = mixed.state.executeTurn([
      CombatAction.wait,
      CombatAction.wait,
    ]);
    expect(waiting.actionsPerformed, [CombatAction.wait, CombatAction.wait]);
    expect(waiting.enemyHpAfter, 7);
    expect(waiting.partyAfter.map((member) => member.hp), [2, 10]);
    expect(waiting.counterTargetIndex, 0);
  });

  test('敵を倒したら残りの待機も実行されず、戦闘不能者には行動が不要', () {
    final victory = battle(enemyHp: 5)
        .executeTurn([CombatAction.attack, CombatAction.wait]);
    expect(victory.outcome, CombatOutcome.victory);
    expect(victory.actionsPerformed, [CombatAction.attack, null]);
    expect(victory.counterTargetIndex, isNull);

    final turn = battle(party: [member(hp: 0), member()])
        .executeTurn([null, CombatAction.wait]);
    expect(turn.actionsPerformed, [null, CombatAction.wait]);
    expect(turn.counterTargetIndex, 1);
    expect(turn.partyAfter.map((member) => member.hp), [0, 6]);
  });

  test('各生存者に行動が必要で、戦闘不能者には指定できない', () {
    final state = battle(party: [member(hp: 0), member()]);
    expect(() => state.executeTurn([]), throwsArgumentError);
    expect(() => state.executeTurn([null, null]), throwsArgumentError);
    expect(
      () => state.executeTurn([CombatAction.wait, CombatAction.attack]),
      throwsArgumentError,
    );
  });
}
