import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  static const _saveKey = 'wireframe_dungeon.save';
  static const _partyMemberNames = ['ガルド', 'ストリングピッカー'];
  final _map = DungeonMap.fixed;
  late GameState _game;
  late List<CombatAction?> _actions;
  late List<int?> _itemTargets;
  int? _combatItemSourceIndex;
  bool _campItemSourceSelection = false;
  int? _campItemSourceIndex;
  AttackResult? _result;
  String? _battleMessage;
  SharedPreferences? _preferences;
  GameState? _resumeCandidate;
  bool _resumePromptPending = false;
  String? _campMessage;

  @override
  void initState() {
    super.initState();
    _game = widget.initialGameState ?? GameState.initial;
    _actions = List.filled(_game.party.length, null);
    _itemTargets = List.filled(_game.party.length, null);
    if (_game.inBattle) _battleMessage = '敵が現れた！';
    if (widget.initialGameState == null) _loadSave();
  }

  Future<void> _loadSave() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    _preferences = preferences;
    final saved = preferences.getString(_saveKey);
    if (saved == null) return;
    try {
      final json = jsonDecode(saved);
      if (json is! Map) return;
      final state = GameState.fromJson(
        json.map((key, value) => MapEntry(key.toString(), value)),
      );
      setState(() {
        _resumeCandidate = state;
        _game = state;
        _actions = List.filled(state.party.length, null);
        _itemTargets = List.filled(state.party.length, null);
        _resumePromptPending = true;
      });
    } on FormatException {
      await preferences.remove(_saveKey);
    }
  }

  Future<void> _saveSafeState() async {
    final preferences = _preferences ?? await SharedPreferences.getInstance();
    _preferences = preferences;
    await preferences.setString(_saveKey, jsonEncode(_game.toJson()));
  }

  void _resumeSavedGame() {
    if (!_resumePromptPending || _resumeCandidate == null) return;
    setState(() {
      _resumePromptPending = false;
      _resumeCandidate = null;
    });
  }

  Future<void> _startNewGame() async {
    if (!_resumePromptPending) return;
    await _preferences?.remove(_saveKey);
    if (!mounted) return;
    setState(() {
      _game = GameState.initial;
      _actions = List.filled(_game.party.length, null);
      _itemTargets = List.filled(_game.party.length, null);
      _result = null;
      _battleMessage = null;
      _resumePromptPending = false;
      _resumeCandidate = null;
    });
  }

  void _perform(_ExplorationAction action) {
    if (_game.inBattle || _game.hasReturned || _result != null) return;
    setState(() {
      _campMessage = null;
      _game = switch (action) {
        _ExplorationAction.forward => _game.moveForward(),
        _ExplorationAction.turnLeft => _game.turnLeft(),
        _ExplorationAction.turnRight => _game.turnRight(),
      };
      if (_game.inBattle) _battleMessage = '敵が現れた！';
      if (_game.hasReturned) _saveSafeState();
    });
  }

  void _camp() {
    if (_game.inBattle || _game.hasReturned || _result != null) return;
    setState(() {
      _campMessage = 'キャンプで保存した。';
      _campItemSourceSelection = true;
      _campItemSourceIndex = null;
      _saveSafeState();
    });
  }

  void _cancelCampItem() {
    setState(() {
      _campItemSourceSelection = false;
      _campItemSourceIndex = null;
    });
  }

  void _selectCampItemSource(int sourceIndex) {
    if (_campItemSourceIndex != null) return;
    final member = _game.party[sourceIndex];
    if (!member.isAlive || member.healingItems < 1) return;
    setState(() => _campItemSourceIndex = sourceIndex);
  }

  void _useCampItem(int targetIndex) {
    final sourceIndex = _campItemSourceIndex;
    if (sourceIndex == null) return;
    final target = _game.party[targetIndex];
    if (!target.isAlive || target.hp >= target.maxHp) return;
    setState(() {
      _game = _game.useHealingItem(
        sourceIndex: sourceIndex,
        targetIndex: targetIndex,
      );
      _campMessage = '${_partyMemberNames[targetIndex]}を傷薬で5 HP回復した。';
      _campItemSourceSelection = false;
      _campItemSourceIndex = null;
      _saveSafeState();
    });
  }

  int get _selectingMember {
    for (var index = 0; index < _game.party.length; index++) {
      if (_game.party[index].isAlive && _actions[index] == null) return index;
    }
    return -1;
  }

  void _executeCombatTurn() {
    final result = _game.executeTurn(_actions, itemTargets: _itemTargets);
    final messages = <String>[];
    for (var index = 0; index < result.actionsPerformed.length; index++) {
      switch (result.actionsPerformed[index]) {
        case CombatAction.attack:
          messages.add(
            '${_partyMemberNames[index]}の攻撃: '
            '${result.attackDamageByMember[index]} ダメージ',
          );
        case CombatAction.wait:
          messages.add('${_partyMemberNames[index]}は待機した。');
        case CombatAction.useItem:
          final targetIndex = result.healingTargetByMember[index];
          if (targetIndex != null) {
            messages.add(
              '${_partyMemberNames[index]}は傷薬を使い、'
              '${_partyMemberNames[targetIndex]}を'
              '${result.healingAmountByMember[index]} HP回復した。',
            );
          }
        case null:
          break;
      }
    }
    messages.addAll([
      if (result.counterTargetIndex case final targetIndex?)
        '${_partyMemberNames[targetIndex]}への敵の反撃: '
            '${result.counterDamage} ダメージ',
    ]);
    _battleMessage = messages.join('\n');
    _game = result.state;
    _actions = List.filled(_game.party.length, null);
    _itemTargets = List.filled(_game.party.length, null);
    if (result.outcome != CombatOutcome.ongoing) _result = result;
    if (result.outcome != CombatOutcome.ongoing) _saveSafeState();
  }

  void _requestItemTarget() {
    if (!_game.inBattle || _result != null) return;
    final sourceIndex = _selectingMember;
    if (sourceIndex < 0 ||
        !_game.party[sourceIndex].isAlive ||
        _game.party[sourceIndex].healingItems < 1) {
      return;
    }
    setState(() => _combatItemSourceIndex = sourceIndex);
  }

  void _selectItemTarget(int targetIndex) {
    final sourceIndex = _combatItemSourceIndex;
    if (sourceIndex == null) return;
    final target = _game.party[targetIndex];
    if (!target.isAlive || target.hp >= target.maxHp) return;
    setState(() {
      _actions[sourceIndex] = CombatAction.useItem;
      _itemTargets[sourceIndex] = targetIndex;
      _combatItemSourceIndex = null;
      if (_selectingMember != -1) return;
      _executeCombatTurn();
    });
  }

  void _cancelItemTarget() {
    setState(() => _combatItemSourceIndex = null);
  }

  void _selectAction(CombatAction action) {
    if (!_game.inBattle || _result != null) return;
    if (action == CombatAction.useItem) {
      _requestItemTarget();
      return;
    }
    setState(() {
      _actions[_selectingMember] = action;
      if (_selectingMember != -1) return;
      _executeCombatTurn();
    });
  }

  void _previousAction() {
    if (!_game.inBattle || _result != null) return;
    final previous = _actions.lastIndexWhere((action) => action != null);
    if (previous == -1) return;
    setState(() {
      _actions[previous] = null;
      _itemTargets[previous] = null;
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
      _actions = List.filled(_game.party.length, null);
      _itemTargets = List.filled(_game.party.length, null);
      _combatItemSourceIndex = null;
      _campItemSourceSelection = false;
      _campItemSourceIndex = null;
      _battleMessage = null;
      _campMessage = null;
      _saveSafeState();
    });
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (_resumePromptPending) {
      if (event is KeyDownEvent &&
          (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.space)) {
        _resumeSavedGame();
        return KeyEventResult.handled;
      }
      if (_campItemSourceSelection) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.digit1 ||
                event.logicalKey == LogicalKeyboardKey.digit2)) {
          final index = event.logicalKey == LogicalKeyboardKey.digit1 ? 0 : 1;
          if (_campItemSourceIndex == null) {
            _selectCampItemSource(index);
          } else {
            _useCampItem(index);
          }
        }
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.backspace) {
          _cancelCampItem();
        }
        return KeyEventResult.handled;
      }
      if (_combatItemSourceIndex != null && _game.inBattle) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.digit1 ||
                event.logicalKey == LogicalKeyboardKey.digit2)) {
          final index = event.logicalKey == LogicalKeyboardKey.digit1 ? 0 : 1;
          _selectItemTarget(index);
        }
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.backspace) {
          _cancelItemTarget();
        }
        return KeyEventResult.handled;
      }
      return KeyEventResult.handled;
    }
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
          _selectAction(CombatAction.attack);
        }
      }
      return KeyEventResult.handled;
    }

    if (_game.inBattle && _result == null) {
      final action = switch (event.logicalKey) {
        LogicalKeyboardKey.digit1 => CombatAction.attack,
        LogicalKeyboardKey.digit2 => CombatAction.wait,
        LogicalKeyboardKey.digit3 => CombatAction.useItem,
        _ => null,
      };
      if (action != null) {
        if (event is KeyDownEvent) _selectAction(action);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.backspace) {
        if (event is KeyDownEvent) _previousAction();
        return KeyEventResult.handled;
      }
    }

    if (!_game.inBattle &&
        !_game.hasReturned &&
        _result == null &&
        event.logicalKey == LogicalKeyboardKey.keyC) {
      if (event is KeyDownEvent) _camp();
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
                                '${_partyMemberNames[0]} Lv: '
                                '${displayedParty[0].progression.level}'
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
                                '${_partyMemberNames[1]} Lv: '
                                '${displayedParty[1].progression.level}'
                                '    EXP: ${displayedParty[1].progression.experience}'
                                '    HP: ${displayedParty[1].hp} / ${displayedParty[1].maxHp}',
                                style: const TextStyle(color: Colors.white),
                                textAlign: TextAlign.center,
                              ),
                              Text(
                                '${_partyMemberNames[0]} 傷薬: '
                                '${displayedParty[0].healingItems}'
                                '    ${_partyMemberNames[1]} 傷薬: '
                                '${displayedParty[1].healingItems}',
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
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _messageBox(_battleMessage!),
                            _messageBox(
                              [
                                for (
                                  var index = 0;
                                  index < _actions.length;
                                  index++
                                )
                                  if (_actions[index] case final action?)
                                    '${_partyMemberNames[index]}: '
                                        '${action == CombatAction.attack
                                            ? '攻撃'
                                            : action == CombatAction.wait
                                            ? '待機'
                                            : '傷薬'}',
                                '${_partyMemberNames[_selectingMember]}の行動を選択',
                              ].join('　'),
                            ),
                          ],
                        ),
                      ),
                    if (result != null)
                      Center(child: _messageBox(_resultMessage(result))),
                    if (_game.hasReturned)
                      Center(child: _messageBox('帰ってきた！\n再出発時にHPが全回復します。')),
                    if (_campMessage != null)
                      Center(child: _messageBox(_campMessage!)),
                    if (_resumePromptPending)
                      Center(child: _messageBox('保存した冒険を再開しますか？')),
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
                        if (_resumePromptPending) ...[
                          Expanded(child: _button('再開', _resumeSavedGame)),
                          const SizedBox(width: 8),
                          Expanded(child: _button('最初から', _startNewGame)),
                        ] else if (result != null)
                          Expanded(child: _button('確認', _confirmResult))
                        else if (_campItemSourceSelection) ...[
                          for (
                            var index = 0;
                            index < _game.party.length;
                            index++
                          )
                            Expanded(
                              child: _button(
                                _campItemSourceIndex == null
                                    ? '${_partyMemberNames[index]} 傷薬'
                                    : '${_partyMemberNames[index]}へ',
                                _campItemSourceIndex == null
                                    ? (_game.party[index].isAlive &&
                                              _game.party[index].healingItems >
                                                  0
                                          ? () => _selectCampItemSource(index)
                                          : null)
                                    : (_game.party[index].isAlive &&
                                              _game.party[index].hp <
                                                  _game.party[index].maxHp
                                          ? () => _useCampItem(index)
                                          : null),
                              ),
                            ),
                          const SizedBox(width: 8),
                          Expanded(child: _button('戻る', _cancelCampItem)),
                        ] else if (_combatItemSourceIndex != null) ...[
                          for (
                            var index = 0;
                            index < _game.party.length;
                            index++
                          )
                            Expanded(
                              child: _button(
                                '${_partyMemberNames[index]}へ',
                                _game.party[index].isAlive &&
                                        _game.party[index].hp <
                                            _game.party[index].maxHp
                                    ? () => _selectItemTarget(index)
                                    : null,
                              ),
                            ),
                          const SizedBox(width: 8),
                          Expanded(child: _button('戻る', _cancelItemTarget)),
                        ] else if (_game.inBattle) ...[
                          Expanded(
                            child: _button(
                              '攻撃',
                              () => _selectAction(CombatAction.attack),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _button(
                              '待機',
                              () => _selectAction(CombatAction.wait),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _button(
                              '傷薬',
                              _selectingMember >= 0 &&
                                      _game
                                              .party[_selectingMember]
                                              .healingItems >
                                          0
                                  ? () => _selectAction(CombatAction.useItem)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _button(
                              '戻る',
                              _actions.any((action) => action != null)
                                  ? _previousAction
                                  : null,
                            ),
                          ),
                        ] else if (_game.hasReturned)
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
                          const SizedBox(width: 8),
                          Expanded(child: _button('キャンプ', _camp)),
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

  Widget _button(String label, VoidCallback? onPressed) => SizedBox(
    height: 64,
    child: ElevatedButton(onPressed: onPressed, child: Text(label)),
  );

  String _resultMessage(AttackResult result) {
    final lines = <String>[
      result.outcome == CombatOutcome.victory ? '勝利！' : '敗北…',
      for (var index = 0; index < result.partyAfter.length; index++)
        '${_partyMemberNames[index]} HP: '
            '${result.partyAfter[index].hp} / ${result.partyAfter[index].maxHp}'
            '${result.experienceGainedByMember[index] > 0 ? ' EXP +${result.experienceGainedByMember[index]}' : ''}'
            '${result.leveledUpByMember[index] ? ' Lv ${result.partyAfter[index].progression.level}へ成長' : ''}',
      '敵 HP: ${result.enemyHpAfter} / ${GameState.maxEnemyHp}',
      _battleMessage!,
      if (result.outcome == CombatOutcome.defeat) ...['入口に戻り、HPが全回復し、敵が復活した。'],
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
