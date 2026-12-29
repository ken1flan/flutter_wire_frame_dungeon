import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_wire_frame_dungeon/dungeon_view.dart';
import 'package:flutter_wire_frame_dungeon/exploration.dart';
import 'package:flutter_wire_frame_dungeon/game_state.dart';
import 'package:flutter_wire_frame_dungeon/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('保存した拠点状態を起動時に再開できる', (tester) async {
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    var saved = GameState.initial.turnLeft().moveForward().turnRight();
    for (var i = 0; i < 3; i++) {
      saved = saved.moveForward();
    }
    saved = saved.turnRight();
    for (var i = 0; i < 4; i++) {
      saved = saved.moveForward();
    }
    SharedPreferences.setMockInitialValues({
      'wireframe_dungeon.save': jsonEncode(saved.toJson()),
    });

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('保存した冒険を再開しますか？'), findsOneWidget);
    expect(find.text('再開'), findsOneWidget);
    expect(find.text('最初から'), findsOneWidget);
    await tester.tap(find.text('再開'));
    await tester.pump();
    expect(find.text('保存した冒険を再開しますか？'), findsNothing);
    expect(find.text('再出発'), findsOneWidget);
  });

  testWidgets('キャンプとキーカンプで探索状態を保存する', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('キャンプ'));
    await tester.pump();
    expect(find.text('キャンプで保存した。'), findsOneWidget);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('wireframe_dungeon.save'), isNotNull);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.pump();
    expect(find.text('キャンプで保存した。'), findsOneWidget);
  });

  testWidgets('キャンプで個人の傷薬を任意の生存者に使用して保存する', (tester) async {
    final state = GameState.exploration(
      party: [
        PartyMemberState(
          progression: PlayerProgression.initial,
          hp: 8,
          healingItems: 3,
        ),
        PartyMemberState.initial,
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: ExplorationScreen(initialGameState: state)),
    );

    await tester.tap(find.text('キャンプ'));
    await tester.pump();
    expect(find.text('ストリングピッカー 傷薬'), findsOneWidget);
    await tester.tap(find.text('ガルド 傷薬'));
    await tester.pump();
    expect(find.text('ストリングピッカーへ'), findsOneWidget);
    await tester.tap(find.text('ガルドへ'));
    await tester.pump();

    expect(find.textContaining('ガルドを傷薬で'), findsOneWidget);
    expect(find.text('HP: 10 / 10'), findsOneWidget);
    expect(find.text('ガルド 傷薬: 2    ストリングピッカー 傷薬: 3'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    final saved = preferences.getString('wireframe_dungeon.save');
    expect(saved, contains('"healingItems":2'));
  });

  testWidgets('戦闘勝利時にパーティー状態を保存する', (tester) async {
    final battle = GameState.inBattle(
      player: const PlayerState(
        position: GameState.enemyPosition,
        facing: Direction.south,
      ),
      enemyHp: GameState.maxEnemyHp,
    );
    await tester.pumpWidget(
      MaterialApp(home: ExplorationScreen(initialGameState: battle)),
    );

    await tester.tap(find.text('攻撃'));
    await tester.pump();
    await tester.tap(find.text('攻撃'));
    await tester.pump();
    await tester.tap(find.text('攻撃'));
    await tester.pump();
    await tester.tap(find.text('攻撃'));
    await tester.pump();

    expect(find.textContaining('勝利！'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('wireframe_dungeon.save'), isNotNull);
  });

  testWidgets('戦闘中に傷薬を使用すると個人所持とHPを更新する', (tester) async {
    final battle = GameState.inBattle(
      player: const PlayerState(
        position: GameState.enemyPosition,
        facing: Direction.south,
      ),
      enemyHp: GameState.maxEnemyHp,
      party: [
        PartyMemberState(
          progression: PlayerProgression.initial,
          hp: 6,
          healingItems: 3,
        ),
        PartyMemberState.initial,
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: ExplorationScreen(initialGameState: battle)),
    );

    await tester.tap(find.text('傷薬'));
    await tester.pump();
    await tester.tap(find.text('ガルドへ'));
    await tester.pump();
    await tester.tap(find.text('待機'));
    await tester.pump();

    expect(find.text('HP: 6 / 10    敵 HP: 12 / 12'), findsOneWidget);
    expect(find.text('ガルド 傷薬: 2    ストリングピッカー 傷薬: 3'), findsOneWidget);
  });
  testWidgets('初期画面に固定マップと初期プレイヤーを表示する', (tester) async {
    await tester.pumpWidget(const MyApp());

    final view = tester.widget<DungeonView>(find.byType(DungeonView));
    expect(view.map, same(DungeonMap.fixed));
    expect(view.player, same(PlayerState.initial));
    expect(find.text('ガルド Lv: 1    EXP: 0'), findsOneWidget);
    expect(find.text('HP: 10 / 10'), findsOneWidget);
    expect(
      find.text('ストリングピッカー Lv: 1    EXP: 0    HP: 10 / 10'),
      findsOneWidget,
    );
    expect(find.text('0'), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (key, position, facing) in [
    (LogicalKeyboardKey.arrowUp, const GridPosition(2, 1), Direction.east),
    (LogicalKeyboardKey.keyW, const GridPosition(2, 1), Direction.east),
    (LogicalKeyboardKey.arrowLeft, const GridPosition(1, 1), Direction.north),
    (LogicalKeyboardKey.keyA, const GridPosition(1, 1), Direction.north),
    (LogicalKeyboardKey.arrowRight, const GridPosition(1, 1), Direction.south),
    (LogicalKeyboardKey.keyD, const GridPosition(1, 1), Direction.south),
  ]) {
    testWidgets('$key で探索して描画を更新する', (tester) async {
      await tester.pumpWidget(const MyApp());
      final original = _painter(tester);

      await tester.sendKeyEvent(key);
      await tester.pump();

      final updated = _painter(tester);
      expect(updated.player.position, position);
      expect(updated.player.facing, facing);
      expect(updated.shouldRepaint(original), isTrue);
    });
  }

  testWidgets('キーボードとボタンは同じ壁に阻まれ旋回後も操作できる', (tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(_player(tester).position, const GridPosition(2, 1));

    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.pump();
    expect(_player(tester).position, const GridPosition(2, 1));
    await tester.tap(find.text('前進'));
    await tester.pump();
    expect(_player(tester).position, const GridPosition(2, 1));

    await tester.tap(find.text('左旋回'));
    await tester.pump();
    expect(_player(tester).facing, Direction.north);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.pump();
    expect(_player(tester).facing, Direction.east);
    await tester.tap(find.text('右旋回'));
    await tester.pump();
    expect(_player(tester).facing, Direction.south);
    await tester.tap(find.text('前進'));
    await tester.pump();
    expect(_player(tester).position, const GridPosition(2, 2));
    expect(_painter(tester).player.position, const GridPosition(2, 2));
  });

  testWidgets('キーとボタンの長押しは操作を繰り返さない', (tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(_player(tester).facing, Direction.south);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('前進')),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(_player(tester).position, DungeonMap.startPosition);
    await gesture.up();
    await tester.pump();
    expect(_player(tester).position, const GridPosition(1, 2));
  });

  testWidgets('探索ボタンは Tab で選択し Space で操作できる', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(Focus.of(tester.element(find.text('左旋回'))).hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(_player(tester).facing, Direction.north);
  });

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(844, 390),
    const Size(1280, 720),
  ]) {
    testWidgets('$size で描画領域と操作ボタンを表示する', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      final hasInsets = size == const Size(390, 844);
      if (hasInsets) {
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(tester.view.resetPadding);
      }
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const MyApp());

      final viewRect = tester.getRect(find.byType(DungeonView));
      expect(viewRect.width, greaterThanOrEqualTo(200));
      expect(viewRect.height, greaterThanOrEqualTo(100));
      expect(viewRect.top, greaterThanOrEqualTo(hasInsets ? 24 : 0));
      for (final label in ['左旋回', '前進', '右旋回']) {
        final button = find.ancestor(
          of: find.text(label),
          matching: find.byType(ElevatedButton),
        );
        final rect = tester.getRect(button);
        expect(rect.width, greaterThanOrEqualTo(48));
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(size.width));
        expect(rect.top, greaterThanOrEqualTo(viewRect.bottom));
        expect(
          rect.bottom,
          lessThanOrEqualTo(size.height - (hasInsets ? 24 : 0)),
        );
      }

      await tester.tap(find.text('前進'));
      await tester.pump();
      expect(_player(tester).position, const GridPosition(2, 1));
      expect(tester.takeException(), isNull);
    });
  }

  for (final keyboard in [true, false]) {
    testWidgets('${keyboard ? 'キーボード' : 'タッチ'}で遭遇から勝利し探索を再開する', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(const MyApp());
      expect(find.text('HP: 10 / 10'), findsOneWidget);

      if (keyboard) {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      } else {
        await tester.tap(find.text('前進'));
        await tester.pump();
        await tester.tap(find.text('右旋回'));
        await tester.pump();
        await tester.tap(find.text('前進'));
      }
      await tester.pump();
      expect(find.text('敵が現れた！'), findsOneWidget);
      expect(find.bySemanticsLabel('敵のワイヤーフレーム'), findsOneWidget);
      semantics.dispose();
      expect(find.text('HP: 10 / 10    敵 HP: 12 / 12'), findsOneWidget);
      expect(
        find.text('ストリングピッカー Lv: 1    EXP: 0    HP: 10 / 10'),
        findsOneWidget,
      );
      expect(find.text('前進'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(_player(tester).position, const GridPosition(2, 2));
      expect(_player(tester).facing, Direction.south);

      if (keyboard) {
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
      } else {
        await tester.tap(find.text('攻撃'));
        await tester.pump();
        await tester.tap(find.text('攻撃'));
      }
      await tester.pump();
      expect(find.text('HP: 6 / 10    敵 HP: 2 / 12'), findsOneWidget);
      expect(find.textContaining('ガルドの攻撃: 5 ダメージ'), findsOneWidget);
      expect(find.textContaining('ストリングピッカーの攻撃: 5 ダメージ'), findsOneWidget);
      expect(find.textContaining('ガルドへの敵の反撃: 4 ダメージ'), findsOneWidget);

      // Switch input methods after the first attack.
      if (keyboard) {
        await tester.tap(find.text('攻撃'));
        await tester.pump();
        await tester.tap(find.text('攻撃'));
      } else {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      }
      await tester.pump();

      expect(find.textContaining('勝利！'), findsOneWidget);
      expect(find.textContaining('ガルド HP: 6 / 12'), findsOneWidget);
      expect(find.textContaining('EXP +10 Lv 2へ成長'), findsOneWidget);
      expect(find.text('ガルド Lv: 2    EXP: 10'), findsOneWidget);
      expect(find.textContaining('敵の反撃'), findsNothing);
      expect(find.text('攻撃'), findsNothing);
      expect(find.text('確認'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(_player(tester).position, const GridPosition(2, 2));
      expect(_player(tester).facing, Direction.south);

      if (keyboard) {
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
      } else {
        await tester.tap(find.text('確認'));
      }
      await tester.pump();
      expect(find.text('HP: 6 / 12'), findsOneWidget);
      expect(
        find.text('ストリングピッカー Lv: 2    EXP: 10    HP: 10 / 12'),
        findsOneWidget,
      );
      expect(find.text('前進'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(_player(tester).position, const GridPosition(2, 2));
      expect(find.text('攻撃'), findsNothing);
      expect(find.text('HP: 6 / 12'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final keyboard in [true, false]) {
    testWidgets('${keyboard ? 'キーボード' : 'タッチ'}で戦闘から帰還し再出発する', (tester) async {
      await tester.pumpWidget(const MyApp());

      Future<void> press(LogicalKeyboardKey key, String label) async {
        if (keyboard) {
          await tester.sendKeyEvent(key);
          await tester.pump();
        } else {
          await tester.tap(find.text(label));
          await tester.pump();
        }
      }

      await press(LogicalKeyboardKey.keyW, '前進');
      await press(LogicalKeyboardKey.keyD, '右旋回');
      await press(LogicalKeyboardKey.keyW, '前進');
      expect(find.text('敵が現れた！'), findsOneWidget);

      for (var i = 0; i < 4; i++) {
        await press(LogicalKeyboardKey.space, '攻撃');
      }
      expect(find.textContaining('勝利！'), findsOneWidget);
      await press(LogicalKeyboardKey.enter, '確認');

      await press(LogicalKeyboardKey.keyA, '左旋回');
      await press(LogicalKeyboardKey.keyW, '前進');
      await press(LogicalKeyboardKey.keyW, '前進');
      await press(LogicalKeyboardKey.keyD, '右旋回');
      await press(LogicalKeyboardKey.keyW, '前進');
      await press(LogicalKeyboardKey.keyW, '前進');

      expect(find.text('帰ってきた！\n再出発時にHPが全回復します。'), findsOneWidget);
      expect(find.byType(DungeonView), findsNothing);
      expect(find.text('HP: 6 / 12'), findsOneWidget);
      expect(find.text('ガルド Lv: 2    EXP: 10'), findsOneWidget);
      expect(
        find.text('ストリングピッカー Lv: 2    EXP: 10    HP: 10 / 12'),
        findsOneWidget,
      );
      expect(find.text('前進'), findsNothing);
      expect(find.text('攻撃'), findsNothing);

      if (keyboard) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
      } else {
        await tester.tap(find.text('再出発'));
      }
      await tester.pump();

      expect(find.text('帰ってきた！\n再出発時にHPが全回復します。'), findsNothing);
      expect(find.byType(DungeonView), findsOneWidget);
      expect(find.text('HP: 12 / 12'), findsOneWidget);
      expect(
        find.text('ストリングピッカー Lv: 2    EXP: 10    HP: 12 / 12'),
        findsOneWidget,
      );
      expect(find.text('ガルド Lv: 2    EXP: 10'), findsOneWidget);
      expect(_player(tester).position, DungeonMap.startPosition);
      expect(_player(tester).facing, Direction.east);
      await press(LogicalKeyboardKey.keyW, '前進');
      await press(LogicalKeyboardKey.keyD, '右旋回');
      await press(LogicalKeyboardKey.keyW, '前進');
      expect(find.text('HP: 12 / 12    敵 HP: 12 / 12'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('帰還完了時は Enter でも再出発できる', (tester) async {
    await tester.pumpWidget(const MyApp());
    await _reachExitWithoutCombat(tester);
    expect(find.text('再出発'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(find.text('帰ってきた！\n再出発時にHPが全回復します。'), findsNothing);
    expect(find.text('HP: 10 / 10'), findsOneWidget);
    expect(_player(tester).position, DungeonMap.startPosition);
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(844, 390),
    const Size(1280, 720),
  ]) {
    testWidgets('$size で拠点画面と再出発ボタンを表示する', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      final hasInsets = size == const Size(390, 844);
      if (hasInsets) {
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(tester.view.resetPadding);
      }
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const MyApp());
      await _reachExitWithoutCombat(tester);

      expect(find.byType(DungeonView), findsNothing);
      final returnMessage = tester.getRect(
        find.text('帰ってきた！\n再出発時にHPが全回復します。'),
      );
      final statusRect = tester.getRect(find.text('ガルド Lv: 1    EXP: 0'));
      final button = find.ancestor(
        of: find.text('再出発'),
        matching: find.byType(ElevatedButton),
      );
      final buttonRect = tester.getRect(button);
      expect(returnMessage.top, greaterThanOrEqualTo(hasInsets ? 24 : 0));
      expect(
        returnMessage.bottom,
        lessThanOrEqualTo(size.height - (hasInsets ? 24 : 0)),
      );
      expect(returnMessage.overlaps(statusRect), isFalse);
      expect(buttonRect.width, greaterThanOrEqualTo(48));
      expect(buttonRect.height, greaterThanOrEqualTo(48));
      expect(buttonRect.left, greaterThanOrEqualTo(0));
      expect(buttonRect.right, lessThanOrEqualTo(size.width));
      expect(
        buttonRect.bottom,
        lessThanOrEqualTo(size.height - (hasInsets ? 24 : 0)),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('敗北結果は戦闘時HPと復帰を示し、確認後に初期状態から再遭遇する', (tester) async {
    final battle = GameState.inBattle(
      player: const PlayerState(
        position: GridPosition(2, 2),
        facing: Direction.west,
      ),
      enemyHp: 12,
      party: const [
        PartyMemberState(progression: PlayerProgression.initial, hp: 3),
        PartyMemberState(progression: PlayerProgression.initial, hp: 0),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: ExplorationScreen(initialGameState: battle)),
    );
    await tester.tap(find.text('攻撃'));
    await tester.pump();

    expect(find.textContaining('敗北…'), findsOneWidget);
    expect(find.textContaining('ガルド HP: 0 / 10'), findsOneWidget);
    expect(find.textContaining('敵 HP: 7 / 12'), findsWidgets);
    expect(find.textContaining('ガルドへの敵の反撃: 3 ダメージ'), findsOneWidget);
    expect(find.textContaining('入口に戻り、HPが全回復し、敵が復活した。'), findsOneWidget);
    expect(_player(tester).position, DungeonMap.startPosition);
    expect(_player(tester).facing, Direction.east);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.pump();
    expect(_player(tester).position, DungeonMap.startPosition);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.text('HP: 10 / 10'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.pump();
    expect(find.text('HP: 10 / 10    敵 HP: 12 / 12'), findsOneWidget);
    expect(find.text('敵が現れた！'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('成長後の敗北では成長を保持し、新しいアプリは初期値になる', (tester) async {
    final battle = GameState.inBattle(
      player: const PlayerState(
        position: GridPosition(2, 2),
        facing: Direction.south,
      ),
      enemyHp: 12,
      party: [
        PartyMemberState(
          progression: PlayerProgression.fromExperience(30),
          hp: 3,
        ),
        PartyMemberState(
          progression: PlayerProgression.fromExperience(10),
          hp: 0,
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: ExplorationScreen(initialGameState: battle)),
    );
    expect(find.text('ガルド Lv: 3    EXP: 30'), findsOneWidget);
    expect(
      find.text('ストリングピッカー Lv: 2    EXP: 10    HP: 0 / 12'),
      findsOneWidget,
    );
    await tester.tap(find.text('攻撃'));
    await tester.pump();
    expect(find.textContaining('ガルド HP: 0 / 14'), findsOneWidget);
    expect(find.textContaining('EXP +10'), findsNothing);
    await tester.tap(find.text('確認'));
    await tester.pump();
    expect(find.text('ガルド Lv: 3    EXP: 30'), findsOneWidget);
    expect(find.text('HP: 14 / 14'), findsOneWidget);
    expect(
      find.text('ストリングピッカー Lv: 2    EXP: 10    HP: 12 / 12'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MyApp());
    expect(find.text('ガルド Lv: 1    EXP: 0'), findsOneWidget);
    expect(find.text('HP: 10 / 10'), findsOneWidget);
  });

  testWidgets('レベルが上がらない勝利でも経験値だけ表示する', (tester) async {
    final battle = GameState.inBattle(
      player: const PlayerState(
        position: GridPosition(2, 2),
        facing: Direction.south,
      ),
      enemyHp: 2,
      party: [
        PartyMemberState(
          progression: PlayerProgression.fromExperience(10),
          hp: 12,
        ),
        PartyMemberState(
          progression: PlayerProgression.fromExperience(10),
          hp: 12,
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: ExplorationScreen(initialGameState: battle)),
    );
    await tester.tap(find.text('攻撃'));
    await tester.pump();
    await tester.tap(find.text('攻撃'));
    await tester.pump();
    expect(find.text('ガルド Lv: 2    EXP: 20'), findsOneWidget);
    expect(
      find.text('ストリングピッカー Lv: 2    EXP: 20    HP: 12 / 12'),
      findsOneWidget,
    );
    expect(find.textContaining('EXP +10'), findsOneWidget);
    expect(find.textContaining('レベルアップ！'), findsNothing);
  });

  testWidgets('タッチで個別選択を戻して変更し、待機と攻撃を実行する', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.pump();

    expect(find.textContaining('ガルドの行動を選択'), findsOneWidget);
    await tester.tap(find.text('攻撃'));
    await tester.pump();
    expect(find.textContaining('ガルド: 攻撃'), findsOneWidget);
    expect(find.textContaining('ストリングピッカーの行動を選択'), findsOneWidget);
    expect(find.text('HP: 10 / 10    敵 HP: 12 / 12'), findsOneWidget);

    await tester.tap(find.text('戻る'));
    await tester.pump();
    expect(find.textContaining('ガルドの行動を選択'), findsOneWidget);
    await tester.tap(find.text('待機'));
    await tester.pump();
    await tester.tap(find.text('攻撃'));
    await tester.pump();

    expect(find.text('HP: 6 / 10    敵 HP: 7 / 12'), findsOneWidget);
    expect(find.textContaining('ガルドは待機した。'), findsOneWidget);
    expect(find.textContaining('ストリングピッカーの攻撃: 5 ダメージ'), findsOneWidget);
    expect(find.textContaining('ガルドの行動を選択'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('数字キーと Backspace で選択し、全員待機でも反撃される', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.pump();
    expect(find.textContaining('ガルド: 待機'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.pump();

    expect(find.text('HP: 6 / 10    敵 HP: 12 / 12'), findsOneWidget);
    expect(find.textContaining('ガルドは待機した。'), findsOneWidget);
    expect(find.textContaining('ストリングピッカーは待機した。'), findsOneWidget);
    expect(find.textContaining('ガルドへの敵の反撃: 4 ダメージ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('待機ボタンにフォーカスがあっても Space は攻撃を選ぶ', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.pump();

    Focus.of(tester.element(find.text('待機'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();

    expect(find.textContaining('ガルド: 攻撃'), findsOneWidget);
    expect(find.textContaining('ストリングピッカーの行動を選択'), findsOneWidget);
  });

  testWidgets('戦闘不能者を飛ばして生存者だけが行動を選ぶ', (tester) async {
    final battle = GameState.inBattle(
      player: const PlayerState(
        position: GridPosition(2, 2),
        facing: Direction.south,
      ),
      enemyHp: 12,
      party: const [
        PartyMemberState(progression: PlayerProgression.initial, hp: 0),
        PartyMemberState(progression: PlayerProgression.initial, hp: 10),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: ExplorationScreen(initialGameState: battle)),
    );
    expect(find.textContaining('ストリングピッカーの行動を選択'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.pump();
    expect(find.textContaining('ストリングピッカーは待機した。'), findsOneWidget);
    expect(find.textContaining('ストリングピッカーへの敵の反撃: 4 ダメージ'), findsOneWidget);
    expect(find.textContaining('ガルドは待機した。'), findsNothing);
  });

  testWidgets('反撃で戦闘不能になったメンバーは次の選択から飛ばされる', (tester) async {
    final battle = GameState.inBattle(
      player: const PlayerState(
        position: GridPosition(2, 2),
        facing: Direction.south,
      ),
      enemyHp: 12,
      party: const [
        PartyMemberState(progression: PlayerProgression.initial, hp: 3),
        PartyMemberState(progression: PlayerProgression.initial, hp: 10),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: ExplorationScreen(initialGameState: battle)),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.pump();
    expect(find.textContaining('ストリングピッカーの行動を選択'), findsOneWidget);
    expect(find.text('HP: 0 / 10    敵 HP: 2 / 12'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.textContaining('勝利！'), findsOneWidget);
    expect(find.textContaining('ストリングピッカーの攻撃: 2 ダメージ'), findsOneWidget);
    expect(find.textContaining('ガルドの攻撃:'), findsNothing);
  });

  testWidgets('攻撃キーのリピートと長押しは複数ターンを進めない', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(Focus.of(tester.element(find.text('攻撃'))).hasPrimaryFocus, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.text('HP: 10 / 10    敵 HP: 12 / 12'), findsOneWidget);
    expect(find.textContaining('ストリングピッカーの行動を選択'), findsOneWidget);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('攻撃')),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('HP: 10 / 10    敵 HP: 12 / 12'), findsOneWidget);
    await gesture.up();
    await tester.pump();
    expect(find.text('HP: 6 / 10    敵 HP: 2 / 12'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.textContaining('勝利！'), findsOneWidget);
    expect(find.text('HP: 6 / 12    敵 HP: 0 / 12'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.text('確認'), findsNothing);
    expect(find.text('前進'), findsOneWidget);
  });

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(844, 390),
    const Size(1280, 720),
  ]) {
    testWidgets('$size で戦闘と結果を表示し操作できる', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      final hasInsets = size == const Size(390, 844);
      if (hasInsets) {
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(tester.view.resetPadding);
      }
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const MyApp());
      await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
      await tester.pump();

      final viewRect = tester.getRect(find.byType(DungeonView));
      expect(viewRect.width, greaterThanOrEqualTo(200));
      expect(viewRect.height, greaterThanOrEqualTo(100));
      final selectionRect = tester.getRect(find.textContaining('ガルドの行動を選択'));
      expect(selectionRect.top, greaterThanOrEqualTo(viewRect.top));
      expect(selectionRect.bottom, lessThanOrEqualTo(viewRect.bottom));
      expect(
        selectionRect.overlaps(
          tester.getRect(find.text('ストリングピッカー Lv: 1    EXP: 0    HP: 10 / 10')),
        ),
        isFalse,
      );
      for (final label in ['攻撃', '待機', '戻る', '確認']) {
        if (label == '確認') {
          expect(find.bySemanticsLabel('敵のワイヤーフレーム'), findsOneWidget);
          semantics.dispose();
          for (var i = 0; i < 4; i++) {
            await tester.tap(find.text('攻撃'));
            await tester.pump();
          }
          expect(find.textContaining('勝利！'), findsOneWidget);
          final resultRect = tester.getRect(find.textContaining('勝利！'));
          for (final status in [
            'ガルド Lv: 2    EXP: 10',
            'HP: 6 / 12    敵 HP: 0 / 12',
            'ストリングピッカー Lv: 2    EXP: 10    HP: 10 / 12',
          ]) {
            expect(
              tester.getRect(find.text(status)).overlaps(resultRect),
              isFalse,
            );
          }
        }
        final button = find.ancestor(
          of: find.text(label),
          matching: find.byType(ElevatedButton),
        );
        final rect = tester.getRect(button);
        expect(rect.width, greaterThanOrEqualTo(48));
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(size.width));
        expect(rect.top, greaterThanOrEqualTo(viewRect.bottom));
        expect(
          rect.bottom,
          lessThanOrEqualTo(size.height - (hasInsets ? 24 : 0)),
        );
        if (label == '確認') {
          final resultRect = tester.getRect(find.textContaining('勝利！'));
          expect(resultRect.top, greaterThanOrEqualTo(viewRect.top));
          expect(resultRect.bottom, lessThanOrEqualTo(viewRect.bottom));
          await tester.tap(find.text('確認'));
          await tester.pump();
          expect(find.text('前進'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      }

      final battle = GameState.inBattle(
        player: const PlayerState(
          position: GridPosition(2, 2),
          facing: Direction.south,
        ),
        enemyHp: 12,
        party: const [
          PartyMemberState(progression: PlayerProgression.initial, hp: 3),
          PartyMemberState(progression: PlayerProgression.initial, hp: 0),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(home: ExplorationScreen(initialGameState: battle)),
      );
      await tester.tap(find.text('攻撃'));
      await tester.pump();
      final defeatRect = tester.getRect(find.textContaining('敗北…'));
      final defeatViewRect = tester.getRect(find.byType(DungeonView));
      expect(defeatRect.left, greaterThanOrEqualTo(defeatViewRect.left));
      expect(defeatRect.right, lessThanOrEqualTo(defeatViewRect.right));
      expect(defeatRect.top, greaterThanOrEqualTo(defeatViewRect.top));
      expect(defeatRect.bottom, lessThanOrEqualTo(defeatViewRect.bottom));
      expect(find.textContaining('敵が復活した。'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('位置・向きの更新と異なる画面サイズに対応する', (tester) async {
    const first = PlayerState(
      position: GridPosition(1, 1),
      facing: Direction.east,
    );
    final second = first.moveForward(DungeonMap.fixed).turnRight();

    Future<void> pumpView(PlayerState player, Size size) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox.fromSize(
              size: size,
              child: DungeonView(map: DungeonMap.fixed, player: player),
            ),
          ),
        ),
      );
    }

    await pumpView(first, const Size(300, 180));
    final original = _painter(tester);
    await pumpView(second, const Size(180, 300));
    final updated = _painter(tester);

    expect(updated.player.position, second.position);
    expect(updated.player.facing, second.facing);
    expect(updated.shouldRepaint(original), isTrue);
    expect(tester.takeException(), isNull);
  });
}

PlayerState _player(WidgetTester tester) =>
    tester.widget<DungeonView>(find.byType(DungeonView)).player;

Future<void> _reachExitWithoutCombat(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
  for (var i = 0; i < 3; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
  }
  await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
  for (var i = 0; i < 4; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
  }
  await tester.pump();
}

DungeonPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is CustomPaint && widget.painter is DungeonPainter,
              ),
            )
            .painter!
        as DungeonPainter;
