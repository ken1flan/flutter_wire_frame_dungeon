import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_wire_frame_dungeon/dungeon_view.dart';
import 'package:flutter_wire_frame_dungeon/exploration.dart';
import 'package:flutter_wire_frame_dungeon/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('初期画面に固定マップと初期プレイヤーを表示する', (tester) async {
    await tester.pumpWidget(const MyApp());

    final view = tester.widget<DungeonView>(find.byType(DungeonView));
    expect(view.map, same(DungeonMap.fixed));
    expect(view.player, same(PlayerState.initial));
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
