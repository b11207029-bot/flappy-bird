import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const FlappyBirdApp());
}

class FlappyBirdApp extends StatelessWidget {
  const FlappyBirdApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flappy Bird',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4FC3F7)),
        useMaterial3: true,
      ),
      home: const GameScreen(),
    );
  }
}

enum _GamePhase { start, playing, gameOver }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  static const _highScoreKey = 'flappy_high_score';

  static const double birdSize = 34;
  static const double pipeWidth = 58;
  static const double pipeCapExtra = 8;
  static const double gravity = 0.42;
  static const double jumpForce = -7.2;
  static const double pipeSpeed = 2.8;
  static const double groundHeight = 56;

  static const Color skyTop = Color(0xFF4FC3F7);
  static const Color skyBottom = Color(0xFF81D4FA);
  static const Color groundGreen = Color(0xFF6AB04C);
  static const Color groundDark = Color(0xFF4A8F32);
  static const Color pipeGreen = Color(0xFF73BF2E);
  static const Color pipeDark = Color(0xFF558B2F);
  static const Color birdYellow = Color(0xFFFFEB3B);
  static const Color birdOrange = Color(0xFFF9A825);

  final Random _random = Random();
  Timer? _gameTimer;
  late final AnimationController _wingController;

  double _screenW = 0;
  double _screenH = 0;
  double _birdY = 0;
  double _birdVelocity = 0;
  double _gapHeight = 0;
  double _groundOffset = 0;
  double _bobPhase = 0;

  _GamePhase _phase = _GamePhase.start;
  int _score = 0;
  int _highScore = 0;

  final List<_Pipe> _pipes = [];

  @override
  void initState() {
    super.initState();
    _wingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    )..repeat(reverse: true);
    _loadHighScore();
  }

  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _highScore = prefs.getInt(_highScoreKey) ?? 0);
  }

  Future<void> _saveHighScore() async {
    if (_score <= _highScore) return;
    _highScore = _score;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_highScoreKey, _highScore);
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    _wingController.dispose();
    super.dispose();
  }

  void _startGame() {
    _gameTimer?.cancel();
    setState(() {
      _birdY = _screenH * 0.42;
      _birdVelocity = 0;
      _groundOffset = 0;
      _phase = _GamePhase.playing;
      _score = 0;
      _pipes
        ..clear()
        ..add(_createPipe(x: _screenW + 100));
    });
    _gameTimer = Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
  }

  void _goToStart() {
    _gameTimer?.cancel();
    setState(() {
      _phase = _GamePhase.start;
      _birdY = _screenH * 0.42;
      _birdVelocity = 0;
      _score = 0;
      _pipes.clear();
    });
  }

  _Pipe _createPipe({required double x}) {
    final minGapCenter = _gapHeight / 2 + 50;
    final maxGapCenter =
        _screenH - groundHeight - _gapHeight / 2 - 50;
    final range = (maxGapCenter - minGapCenter).clamp(1.0, double.infinity);
    final gapCenter = minGapCenter + _random.nextDouble() * range;
    return _Pipe(x: x, gapCenter: gapCenter);
  }

  void _onTap() {
    switch (_phase) {
      case _GamePhase.start:
        _startGame();
      case _GamePhase.playing:
        setState(() => _birdVelocity = jumpForce);
      case _GamePhase.gameOver:
        break;
    }
  }

  void _tick() {
    if (_phase != _GamePhase.playing) return;

    setState(() {
      _birdVelocity += gravity;
      _birdY += _birdVelocity;
      _groundOffset = (_groundOffset + pipeSpeed) % 48;

      for (final pipe in _pipes) {
        pipe.x -= pipeSpeed;
      }

      final birdLeft = _screenW * 0.25;
      final birdCenterX = birdLeft + birdSize / 2;

      for (final pipe in _pipes) {
        if (!pipe.scored && birdCenterX > pipe.x + pipeWidth) {
          pipe.scored = true;
          _score++;
        }
      }

      _pipes.removeWhere((p) => p.x + pipeWidth < -20);

      final lastX = _pipes.isEmpty ? 0.0 : _pipes.last.x;
      if (_pipes.isEmpty || lastX < _screenW - 200) {
        _pipes.add(_createPipe(x: _screenW + pipeWidth + 40));
      }

      final birdRight = birdLeft + birdSize;
      final birdTop = _birdY;
      final birdBottom = _birdY + birdSize;
      final floorY = _screenH - groundHeight;

      if (birdBottom >= floorY || birdTop <= 0) {
        _endGame();
        return;
      }

      for (final pipe in _pipes) {
        final pipeLeft = pipe.x - pipeCapExtra / 2;
        final pipeRight = pipe.x + pipeWidth + pipeCapExtra / 2;
        final gapTop = pipe.gapCenter - _gapHeight / 2;
        final gapBottom = pipe.gapCenter + _gapHeight / 2;

        if (birdRight > pipeLeft && birdLeft < pipeRight) {
          if (birdTop < gapTop || birdBottom > gapBottom) {
            _endGame();
            return;
          }
        }
      }
    });
  }

  void _endGame() {
    _gameTimer?.cancel();
    _saveHighScore();
    setState(() => _phase = _GamePhase.gameOver);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          _screenW = constraints.maxWidth;
          _screenH = constraints.maxHeight;
          _gapHeight = _screenH * 0.26;

          if (_birdY == 0) {
            _birdY = _screenH * 0.42;
          }

          if (_phase == _GamePhase.start) {
            _bobPhase += 0.06;
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _onTap,
            child: Stack(
              children: [
                _buildSky(),
                ..._pipes.map(_buildPipe),
                _buildGround(),
                _buildBird(),
                if (_phase == _GamePhase.playing) _buildScore(),
                if (_phase == _GamePhase.start) _buildStartScreen(),
                if (_phase == _GamePhase.gameOver) _buildGameOverScreen(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSky() {
    return Positioned.fill(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [skyTop, skyBottom],
          ),
        ),
        child: CustomPaint(painter: _CloudPainter()),
      ),
    );
  }

  Widget _buildBird() {
    final bobOffset =
        _phase == _GamePhase.start ? sin(_bobPhase) * 10 : 0.0;
    final rotation = _phase == _GamePhase.start
        ? 0.0
        : (_birdVelocity * 0.07).clamp(-0.5, 1.0);

    return Positioned(
      left: _screenW * 0.25,
      top: _birdY + bobOffset,
      child: Transform.rotate(
        angle: rotation,
        child: AnimatedBuilder(
          animation: _wingController,
          builder: (context, child) {
            return SizedBox(
              width: birdSize + 14,
              height: birdSize + 6,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 6,
                    top: birdSize * 0.38,
                    child: Transform.scale(
                      scaleY: 0.6 + _wingController.value * 0.5,
                      child: Container(
                        width: 16,
                        height: 12,
                        decoration: BoxDecoration(
                          color: birdOrange,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE65100), width: 1),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: birdSize,
                    height: birdSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: birdYellow,
                      border: Border.all(color: birdOrange, width: 2.5),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x40000000),
                          offset: Offset(0, 2),
                          blurRadius: 3,
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: 7,
                          top: 9,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.only(right: 2),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 10,
                          top: 20,
                          child: Container(
                            width: 10,
                            height: 6,
                            decoration: BoxDecoration(
                              color: birdOrange,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPipe(_Pipe pipe) {
    final gapTop = pipe.gapCenter - _gapHeight / 2;
    final gapBottom = pipe.gapCenter + _gapHeight / 2;

    return Stack(
      children: [
        Positioned(
          left: pipe.x,
          top: 0,
          width: pipeWidth,
          height: gapTop - 14,
          child: _pipeBody(),
        ),
        Positioned(
          left: pipe.x - pipeCapExtra / 2,
          top: gapTop - 14,
          width: pipeWidth + pipeCapExtra,
          height: 28,
          child: _pipeCap(flipDown: true),
        ),
        Positioned(
          left: pipe.x - pipeCapExtra / 2,
          top: gapBottom - 14,
          width: pipeWidth + pipeCapExtra,
          height: 28,
          child: _pipeCap(flipDown: false),
        ),
        Positioned(
          left: pipe.x,
          top: gapBottom + 14,
          width: pipeWidth,
          height: _screenH - groundHeight - gapBottom - 14,
          child: _pipeBody(),
        ),
      ],
    );
  }

  Widget _pipeBody() {
    return Container(
      decoration: BoxDecoration(
        color: pipeGreen,
        border: Border.symmetric(
          horizontal: BorderSide(color: pipeDark, width: 2.5),
          vertical: BorderSide(color: pipeDark, width: 2),
        ),
      ),
    );
  }

  Widget _pipeCap({required bool flipDown}) {
    return Transform.flip(
      flipY: flipDown,
      child: Container(
        decoration: BoxDecoration(
          color: pipeGreen,
          border: Border.all(color: pipeDark, width: 2.5),
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(4),
          ),
        ),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            height: 6,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: pipeDark.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGround() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: groundHeight,
      child: ClipRect(
        child: Stack(
          children: [
            Container(color: groundGreen),
            Positioned(
              left: -_groundOffset,
              right: -48 + _groundOffset,
              top: 0,
              height: 14,
              child: Row(
                children: List.generate(
                  (_screenW / 24).ceil() + 3,
                  (i) => Container(
                    width: 24,
                    height: 14,
                    color: i.isEven ? groundDark : groundGreen,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Container(
                height: 4,
                color: const Color(0xFF3D7A28),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScore() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 16,
      left: 0,
      right: 0,
      child: Text(
        '$_score',
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 56,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: 2,
          shadows: [
            Shadow(color: Color(0xFF263238), offset: Offset(2, 2)),
            Shadow(color: Color(0xFF263238), offset: Offset(-1, -1)),
          ],
        ),
      ),
    );
  }

  Widget _buildStartScreen() {
    return Container(
      color: Colors.black26,
      child: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 2),
            const Text(
              'Flappy Bird',
              style: TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 1,
                shadows: [
                  Shadow(color: Color(0xFF1565C0), offset: Offset(3, 3)),
                  Shadow(color: Color(0xFF1565C0), offset: Offset(-1, -1)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '最高分：$_highScore',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFFFFF59D),
                shadows: [Shadow(color: Colors.black45, blurRadius: 4)],
              ),
            ),
            const Spacer(flex: 3),
            _pulseText('點擊螢幕開始'),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }

  Widget _buildGameOverScreen() {
    final isNewRecord = _score >= _highScore && _score > 0;

    return Container(
      color: Colors.black45,
      child: Center(
        child: Container(
          width: _screenW * 0.78,
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
          decoration: BoxDecoration(
            color: const Color(0xFFDED895),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF8B7355), width: 4),
            boxShadow: const [
              BoxShadow(
                color: Color(0x60000000),
                offset: Offset(0, 6),
                blurRadius: 12,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Game Over',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFE65100),
                ),
              ),
              const SizedBox(height: 20),
              _scoreRow('分數', '$_score'),
              const SizedBox(height: 8),
              _scoreRow('最高分', '$_highScore'),
              if (isNewRecord) ...[
                const SizedBox(height: 10),
                const Text(
                  '🎉 新紀錄！',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE65100),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _actionButton(
                    label: '重新開始',
                    color: const Color(0xFF73BF2E),
                    onTap: _startGame,
                  ),
                  _actionButton(
                    label: '主選單',
                    color: const Color(0xFF4FC3F7),
                    onTap: _goToStart,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scoreRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5D4037),
          ),
        ),
        const SizedBox(width: 16),
        Text(
          value,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            color: Color(0xFF263238),
          ),
        ),
      ],
    );
  }

  Widget _actionButton({
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(8),
      elevation: 4,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ),
      ),
    );
  }

  Widget _pulseText(String text) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.9, end: 1.1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeInOut,
      builder: (context, scale, child) {
        return Transform.scale(scale: scale, child: child);
      },
      onEnd: () {
        if (_phase == _GamePhase.start && mounted) {
          setState(() {});
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFF4FC3F7), width: 2),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1565C0),
          ),
        ),
      ),
    );
  }
}

class _Pipe {
  _Pipe({required this.x, required this.gapCenter});

  double x;
  final double gapCenter;
  bool scored = false;
}

class _CloudPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.55);
    _drawCloud(canvas, paint, size.width * 0.15, size.height * 0.12, 28);
    _drawCloud(canvas, paint, size.width * 0.55, size.height * 0.08, 22);
    _drawCloud(canvas, paint, size.width * 0.78, size.height * 0.18, 18);
  }

  void _drawCloud(Canvas canvas, Paint paint, double x, double y, double r) {
    canvas.drawCircle(Offset(x, y), r, paint);
    canvas.drawCircle(Offset(x + r * 0.9, y + 4), r * 0.75, paint);
    canvas.drawCircle(Offset(x - r * 0.8, y + 6), r * 0.65, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
