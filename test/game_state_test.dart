import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_wire_frame_dungeon/exploration.dart';
import 'package:flutter_wire_frame_dungeon/game_state.dart';

void main() {
  GameState encounter() =>
      GameState.initial.moveForward().turnRight().moveForward();

  test('敵のマスへ進入すると遭遇し、戦闘中は移動・旋回できない', () {
    final state = encounter();

    expect(state.player.position, const GridPosition(2, 2));
    expect(state.player.facing, Direction.south);
    expect(state.inBattle, isTrue);
    expect(state.playerHp, 10);
    expect(state.enemyHp, 12);
    expect(state.moveForward, throwsStateError);
    expect(state.turnLeft, throwsStateError);
    expect(state.turnRight, throwsStateError);
  });

  test('壁に阻まれた移動や旋回では遭遇せず、探索中の攻撃を拒否する', () {
    final beforeWall = GameState.initial.turnRight().moveForward().turnLeft();
    expect(beforeWall.player.position, const GridPosition(1, 2));
    expect(beforeWall.player.facing, Direction.east);
    expect(beforeWall.inBattle, isFalse);
    expect(beforeWall.moveForward(), same(beforeWall));
    expect(beforeWall.inBattle, isFalse);
    expect(beforeWall.attack, throwsStateError);
  });

  test('敵を倒さなくても出口へ到達して帰還できる', () {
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
    expect(state.playerHp, GameState.initialPlayerMaxHp);
    expect(state.enemyDefeated, isFalse);
    expect(state.moveForward, throwsStateError);
    expect(state.turnLeft, throwsStateError);
    expect(state.turnRight, throwsStateError);
  });

  test('敵を倒した後も出口へ到達し、帰還待ちから操作できない', () {
    var state = GameState.initial.moveForward().turnRight().moveForward();
    for (var i = 0; i < 3; i++) {
      state = state.attack().state;
    }

    expect(state.enemyDefeated, isTrue);
    expect(state.playerHp, 2);
    state = state.turnLeft().moveForward().moveForward().turnRight();
    state = state.moveForward().moveForward();

    expect(state.hasReturned, isTrue);
    expect(state.player, PlayerState.initial);
    expect(state.playerHp, 2);
    expect(state.enemyDefeated, isTrue);
    expect(state.moveForward, throwsStateError);
    expect(state.turnLeft, throwsStateError);
    expect(state.turnRight, throwsStateError);
  });

  test('先攻と反撃の後、敵を倒すと反撃せず残HPを維持する', () {
    final first = encounter().attack();
    expect(first.outcome, CombatOutcome.ongoing);
    expect(first.playerHpAfter, 6);
    expect(first.enemyHpAfter, 7);
    expect(first.state.inBattle, isTrue);

    final second = first.state.attack();
    expect(second.outcome, CombatOutcome.ongoing);
    expect(second.playerHpAfter, 2);
    expect(second.enemyHpAfter, 2);

    final victory = second.state.attack();
    expect(victory.outcome, CombatOutcome.victory);
    expect(victory.playerHpAfter, 2);
    expect(victory.enemyHpAfter, 0);
    expect(victory.state.playerHp, 2);
    expect(victory.experienceGained, 10);
    expect(victory.leveledUp, isTrue);
    expect(victory.state.progression.experience, 10);
    expect(victory.state.progression.level, 2);
    expect(victory.state.maxPlayerHp, 12);
    expect(victory.state.player.position, const GridPosition(2, 2));
    expect(victory.state.player.facing, Direction.south);
    expect(victory.state.inBattle, isFalse);
    expect(victory.state.enemyHp, isNull);
    expect(victory.state.enemyDefeated, isTrue);
    expect(victory.state.attack, throwsStateError);

    final revisit = victory.state
        .moveForward()
        .turnRight()
        .turnRight()
        .moveForward();
    expect(revisit.player.position, const GridPosition(2, 2));
    expect(revisit.inBattle, isFalse);
    expect(revisit.playerHp, 2);
  });

  test('敗北時はHPを0で止め、初期状態に戻して敵を復活させる', () {
    final battle = GameState.inBattle(
      player: const PlayerState(
        position: GridPosition(2, 2),
        facing: Direction.west,
      ),
      playerHp: 3,
      enemyHp: 12,
    );

    final defeat = battle.attack();
    expect(defeat.outcome, CombatOutcome.defeat);
    expect(defeat.playerHpAfter, 0);
    expect(defeat.enemyHpAfter, 7);
    expect(defeat.state.player.position, DungeonMap.startPosition);
    expect(defeat.state.player.facing, Direction.east);
    expect(defeat.state.playerHp, 10);
    expect(defeat.state.inBattle, isFalse);
    expect(defeat.state.enemyDefeated, isFalse);

    final again = defeat.state.moveForward().turnRight().moveForward();
    expect(again.inBattle, isTrue);
    expect(again.enemyHp, 12);
  });

  test('戦闘状態には敵の位置と有効なHPが必要', () {
    const player = PlayerState(
      position: GridPosition(2, 2),
      facing: Direction.south,
    );
    expect(
      () => GameState.inBattle(
        player: PlayerState.initial,
        playerHp: 3,
        enemyHp: 12,
      ),
      throwsArgumentError,
    );
    for (final hp in [0, 11]) {
      expect(
        () => GameState.inBattle(player: player, playerHp: hp, enemyHp: 12),
        throwsArgumentError,
      );
    }
    for (final hp in [0, 13]) {
      expect(
        () => GameState.inBattle(player: player, playerHp: 3, enemyHp: hp),
        throwsArgumentError,
      );
    }
  });

  test('累積経験値の閾値に従いレベルと最大HPが増える', () {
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
    }
    expect(() => PlayerProgression.fromExperience(-1), throwsArgumentError);
  });

  test('複数回の勝利と帰還・再出発で成長を保持し新規状態は初期値', () {
    var state = GameState.initial;
    for (var victoryCount = 1; victoryCount <= 6; victoryCount++) {
      state = state.moveForward().turnRight().moveForward();
      expect(state.inBattle, isTrue);
      state = state.attack().state;
      state = state.attack().state;
      final hpBeforeVictory = state.playerHp;
      final victory = state.attack();
      state = victory.state;
      expect(victory.experienceGained, 10);
      expect(victory.leveledUp, [1, 3, 6].contains(victoryCount));
      expect(state.progression.experience, victoryCount * 10);
      expect(state.playerHp, hpBeforeVictory);
      expect(state.attack, throwsStateError);

      state = state.turnLeft().moveForward().moveForward().turnRight();
      state = state.moveForward().moveForward();
      expect(state.hasReturned, isTrue);
      expect(state.playerHp, hpBeforeVictory);
      final progress = state.progression;
      state = state.restart();
      expect(state.progression, same(progress));
      expect(state.playerHp, progress.maxHp);
      expect(state.enemyDefeated, isFalse);
    }
    expect(state.progression.level, 4);
    expect(state.maxPlayerHp, 16);
    expect(GameState.initial.progression.level, 1);
    expect(GameState.initial.progression.experience, 0);
    expect(GameState.initial.playerHp, 10);
    expect(state.restart, throwsStateError);
  });

  test('成長後の敗北では経験値を保ち最大HPまで回復して敵を復活させる', () {
    final progression = PlayerProgression.fromExperience(30);
    final battle = GameState.inBattle(
      player: const PlayerState(
        position: GridPosition(2, 2),
        facing: Direction.south,
      ),
      playerHp: 3,
      enemyHp: 12,
      progression: progression,
    );
    final defeat = battle.attack();
    expect(defeat.outcome, CombatOutcome.defeat);
    expect(defeat.experienceGained, 0);
    expect(defeat.leveledUp, isFalse);
    expect(defeat.state.progression, same(progression));
    expect(defeat.state.playerHp, 14);
    expect(defeat.state.player, PlayerState.initial);
    expect(defeat.state.enemyDefeated, isFalse);
    final again = defeat.state.moveForward().turnRight().moveForward();
    expect(again.enemyHp, 12);
    expect(again.progression.experience, 30);

    expect(
      () => GameState.inBattle(
        player: battle.player,
        playerHp: 15,
        enemyHp: 12,
        progression: progression,
      ),
      throwsArgumentError,
    );
    expect(
      GameState.inBattle(
        player: battle.player,
        playerHp: 14,
        enemyHp: 12,
        progression: progression,
      ).playerHp,
      14,
    );
  });
}
