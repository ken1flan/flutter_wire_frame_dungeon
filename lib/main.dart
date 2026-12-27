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
  const ExplorationScreen({super.key, this.initialGameState});

  final GameState? initialGameState;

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
    _game = widget.initialGameState ?? GameState.initial;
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
      final result = _game.attack();
      final messages = <String>[
        for (var index = 0; index < result.attackDamageByMember.length; index++)
          if (result.attackDamageByMember[index] > 0)
            '${index + 1}人目の攻撃: ${result.attackDamageByMember[index]} ダメージ',
        if (result.counterTargetIndex case final targetIndex?)
          '${targetIndex + 1}人目への敵の反撃: ${result.counterDamage} ダメージ',
      ];
      _battleMessage = messages.join('\n');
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
    final displayedParty = result?.partyAfter ?? _game.party;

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
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Lv: ${displayedParty[0].progression.level}'
                                '    EXP: ${displayedParty[0].progression.experience}',
                                style: const TextStyle(color: Colors.white),
                                textAlign: TextAlign.center,
                              ),
                              Text(
                                'HP: ${displayedParty[0].hp} / ${displayedParty[0].maxHp}'
                                '${enemyHp != null ? '    敵 HP: $enemyHp / ${GameState.maxEnemyHp}' : ''}',
                                style: const TextStyle(color: Colors.white),
                                textAlign: TextAlign.center,
                              ),
                              Text(
                                '仲間 Lv: ${displayedParty[1].progression.level}'
                                '    EXP: ${displayedParty[1].progression.experience}'
                                '    HP: ${displayedParty[1].hp} / ${displayedParty[1].maxHp}',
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
                      Center(child: _messageBox(_resultMessage(result))),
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

  String _resultMessage(AttackResult result) {
    final lines = <String>[
      result.outcome == CombatOutcome.victory ? '勝利！' : '敗北…',
      for (var index = 0; index < result.partyAfter.length; index++)
        '${index + 1}人目 HP: ${result.partyAfter[index].hp} / ${result.partyAfter[index].maxHp}'
            '${result.experienceGainedByMember[index] > 0 ? ' EXP +${result.experienceGainedByMember[index]}' : ''}'
            '${result.leveledUpByMember[index] ? ' Lv ${result.partyAfter[index].progression.level}へ成長' : ''}',
      '敵 HP: ${result.enemyHpAfter} / ${GameState.maxEnemyHp}',
      if (result.outcome == CombatOutcome.defeat) ...[
        _battleMessage!,
        '入口に戻り、HPが全回復し、敵が復活した。',
      ],
    ];
    return lines.join('\n');
  }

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
