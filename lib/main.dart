import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'dungeon_view.dart';
import 'exploration.dart';
import 'game_state.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wireframe Dungeon',
      home: const ExplorationScreen(),
    );
  }
}

enum _ExplorationAction { forward, turnLeft, turnRight }

class ExplorationScreen extends StatefulWidget {
  const ExplorationScreen({
    super.key,
    this.initialGameState = GameState.initial,
  });

  final GameState initialGameState;

  @override
  State<ExplorationScreen> createState() => _ExplorationScreenState();
}

class _ExplorationScreenState extends State<ExplorationScreen> {
  final _map = DungeonMap.fixed;
  late GameState _game;
  AttackResult? _result;
  String? _battleMessage;

  @override
  void initState() {
    super.initState();
    _game = widget.initialGameState;
    if (_game.inBattle) _battleMessage = '敵が現れた！';
  }

  void _perform(_ExplorationAction action) {
    if (_game.inBattle || _game.hasReturned || _result != null) return;
    setState(() {
      _game = switch (action) {
        _ExplorationAction.forward => _game.moveForward(),
        _ExplorationAction.turnLeft => _game.turnLeft(),
        _ExplorationAction.turnRight => _game.turnRight(),
      };
      if (_game.inBattle) _battleMessage = '敵が現れた！';
    });
  }

  void _attack() {
    if (!_game.inBattle || _result != null) return;
    setState(() {
      final previous = _game;
      final result = previous.attack();
      final playerDamage = previous.enemyHp! - result.enemyHpAfter;
      final enemyDamage = previous.playerHp - result.playerHpAfter;
      _battleMessage =
          'あなたの攻撃: $playerDamage ダメージ'
          '${enemyDamage > 0 ? '\n敵の反撃: $enemyDamage ダメージ' : ''}';
      _game = result.state;
      if (result.outcome != CombatOutcome.ongoing) _result = result;
    });
  }

  void _confirmResult() {
    if (_result == null) return;
    setState(() {
      _result = null;
      _battleMessage = null;
    });
  }

  void _restart() {
    if (!_game.hasReturned) return;
    setState(() {
      _game = _game.restart();
      _battleMessage = null;
    });
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.space ||
        event.logicalKey == LogicalKeyboardKey.enter) {
      if (_game.hasReturned) {
        if (event is KeyDownEvent) _restart();
        return KeyEventResult.handled;
      }
      if (_result == null && !_game.inBattle) return KeyEventResult.ignored;
      if (event is KeyDownEvent) {
        if (_result != null) {
          _confirmResult();
        } else if (_game.inBattle) {
          _attack();
        }
      }
      return KeyEventResult.handled;
    }

    final action = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp ||
      LogicalKeyboardKey.keyW => _ExplorationAction.forward,
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.keyA => _ExplorationAction.turnLeft,
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.keyD => _ExplorationAction.turnRight,
      _ => null,
    };
    if (action == null) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _perform(action);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final enemyHp = result?.enemyHpAfter ?? _game.enemyHp;
    final playerHp = result?.playerHpAfter ?? _game.playerHp;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Focus(
          autofocus: true,
          onKeyEvent: _handleKey,
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (!_game.hasReturned)
                      DungeonView(map: _map, player: _game.player),
                    if (_game.inBattle)
                      Center(
                        child: Semantics(
                          container: true,
                          label: '敵のワイヤーフレーム',
                          child: const SizedBox(
                            width: 100,
                            height: 100,
                            child: CustomPaint(painter: _EnemyPainter()),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: ColoredBox(
                        color: Colors.black,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            children: [
                              Text(
                                'Lv: ${_game.progression.level}    EXP: ${_game.progression.experience}',
                                style: const TextStyle(color: Colors.white),
                                textAlign: TextAlign.center,
                              ),
                              Text(
                                'HP: $playerHp / ${_game.maxPlayerHp}'
                                '${enemyHp != null ? '    敵 HP: $enemyHp / ${GameState.maxEnemyHp}' : ''}',
                                style: const TextStyle(color: Colors.white),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_game.inBattle)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: _messageBox(_battleMessage!),
                      ),
                    if (result != null)
                      Center(
                        child: _messageBox(
                          '${result.outcome == CombatOutcome.victory ? '勝利！' : '敗北…'}\n'
                          '戦闘終了時 HP: ${result.playerHpAfter} / ${_game.maxPlayerHp}'
                          '  敵 HP: ${result.enemyHpAfter} / ${GameState.maxEnemyHp}\n'
                          '$_battleMessage'
                          '${result.experienceGained > 0 ? '\nEXP ${result.experienceGained} 獲得！' : ''}'
                          '${result.leveledUp ? '\nレベルアップ！ Lv ${_game.progression.level}' : ''}'
                          '${result.outcome == CombatOutcome.defeat ? '\n入口に戻り、HPが全回復し、敵が復活した。' : ''}',
                        ),
                      ),
                    if (_game.hasReturned)
                      Center(child: _messageBox('帰ってきた！\n再出発時にHPが全回復します。')),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Row(
                      children: [
                        if (result != null)
                          Expanded(child: _button('確認', _confirmResult))
                        else if (_game.inBattle)
                          Expanded(child: _button('攻撃', _attack))
                        else if (_game.hasReturned)
                          Expanded(child: _button('再出発', _restart))
                        else ...[
                          Expanded(
                            child: _button(
                              '左旋回',
                              () => _perform(_ExplorationAction.turnLeft),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _button(
                              '前進',
                              () => _perform(_ExplorationAction.forward),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _button(
                              '右旋回',
                              () => _perform(_ExplorationAction.turnRight),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(String label, VoidCallback onPressed) => SizedBox(
    height: 64,
    child: ElevatedButton(onPressed: onPressed, child: Text(label)),
  );

  Widget _messageBox(String message) => ColoredBox(
    color: Colors.black,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        message,
        style: const TextStyle(color: Colors.white),
        textAlign: TextAlign.center,
      ),
    ),
  );
}

class _EnemyPainter extends CustomPainter {
  const _EnemyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..moveTo(size.width * 0.5, size.height * 0.05)
      ..lineTo(size.width * 0.9, size.height * 0.3)
      ..lineTo(size.width * 0.8, size.height * 0.8)
      ..lineTo(size.width * 0.5, size.height * 0.95)
      ..lineTo(size.width * 0.2, size.height * 0.8)
      ..lineTo(size.width * 0.1, size.height * 0.3)
      ..close()
      ..moveTo(size.width * 0.1, size.height * 0.3)
      ..lineTo(size.width * 0.5, size.height * 0.5)
      ..lineTo(size.width * 0.9, size.height * 0.3)
      ..moveTo(size.width * 0.5, size.height * 0.5)
      ..lineTo(size.width * 0.5, size.height * 0.95);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _EnemyPainter oldDelegate) => false;
}
