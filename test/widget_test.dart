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
    final original =
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (widget) =>
                        widget is CustomPaint &&
                        widget.painter is DungeonPainter,
                  ),
                )
                .painter!
            as DungeonPainter;
    await pumpView(second, const Size(180, 300));
    final updated =
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (widget) =>
                        widget is CustomPaint &&
                        widget.painter is DungeonPainter,
                  ),
                )
                .painter!
            as DungeonPainter;

    expect(updated.player.position, second.position);
    expect(updated.player.facing, second.facing);
    expect(updated.shouldRepaint(original), isTrue);
    expect(tester.takeException(), isNull);
  });
}
