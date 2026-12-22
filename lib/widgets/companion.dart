import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import '../services/welcome_sound.dart'
    if (dart.library.js_interop) '../services/welcome_sound_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../state/app_controller.dart';

typedef CompanionSession = ({AppController controller, bool home});

/// Reserve a fixed safe strip outside the Navigator, including on detail routes.
/// The navigator stays mounted in the second slot through all auth transitions.
class CompanionFrame extends StatelessWidget {
  const CompanionFrame({super.key, required this.session, required this.child});
  final ValueNotifier<CompanionSession?> session;
  final Widget child;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: session,
      child: child,
      builder: (context, current, navigator) {
        final user = current?.controller.authenticatedUser;
        return Column(children: [
          if (user != null && current != null)
            SafeArea(
                bottom: false,
                child: Material(
                    color: Colors.transparent,
                    child: ListenableBuilder(
                        listenable: current.controller,
                        builder: (context, _) => Companion(
                            key: ValueKey(user.id),
                            name: current.controller.userDisplayName,
                            gender: current.controller.profile?.gender ?? '',
                            userId: user.id,
                            loginStamp: user.lastSignIn?.millisecondsSinceEpoch,
                            home: current.home))))
          else
            const SizedBox.shrink(),
          Expanded(
              child: MediaQuery.removePadding(
                  context: context,
                  removeTop: user != null,
                  child: navigator!)),
        ]);
      });
}

class Companion extends StatefulWidget {
  const Companion(
      {super.key,
      required this.name,
      required this.userId,
      required this.gender,
      required this.home,
      this.loginStamp});
  final String? name;
  final String userId;
  final String gender;
  final bool home;
  final int? loginStamp;
  @override
  State<Companion> createState() => _CompanionState();
}

class _CompanionState extends State<Companion>
    with SingleTickerProviderStateMixin {
  static const _muteKey = 'companion.muted';
  static final _program =
      ui.FragmentProgram.fromAsset('shaders/companion.frag');
  final _motion = _Motion();
  late final Ticker _ticker = createTicker(_motion.advance);
  ui.FragmentShader? _shader;
  WelcomeSound? _player;
  SharedPreferences? _prefs;
  bool _muted = false, _welcomed = false, _blocked = false, _ready = false;
  String? _reply;
  Timer? _reset;
  int _entrance = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final program = await _program;
      if (!mounted) return;
      setState(() => _shader = program.fragmentShader());
    } catch (_) {
      if (mounted) setState(() => _reply = 'Character unavailable');
    }
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _muted = _prefs?.getBool(_muteKey) ?? false;
      _ready = true;
    });
    _welcome();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce && _ticker.isActive) {
      _ticker.stop();
    }
    if (!reduce && !_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(Companion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.home && !oldWidget.home) _welcome();
  }

  void _welcome() {
    if (!_ready || !widget.home || _welcomed) return;
    _welcomed = true;
    _entrance++;
    _motion.gesture(0);
    final stamp = widget.loginStamp;
    if (stamp == null ||
        _prefs?.getInt('companion.login.${widget.userId}') == stamp) {
      return;
    }
    // Firebase retains lastSignInTime across browser reloads and token refresh.
    unawaited(_prefs
        ?.setInt('companion.login.${widget.userId}', stamp)
        .catchError((_) => false));
    if (!_muted) unawaited(_sound());
  }

  Future<void> _sound() async {
    try {
      final player = _player ??= WelcomeSound();
      await player.play();
      if (mounted && _blocked) setState(() => _blocked = false);
    } catch (_) {
      // A browser may require an explicit gesture before playing media.
      if (mounted && !_muted) setState(() => _blocked = true);
    }
  }

  Future<void> _toggle() async {
    setState(() {
      _muted = !_muted;
      _blocked = false;
    });
    try {
      if (_muted) await _player?.stop();
      await _prefs?.setBool(_muteKey, _muted);
    } catch (_) {
      /* Keep the in-session preference if storage is unavailable. */
    }
  }

  void _react() {
    const lines = [
      'Hello again!',
      'You’ve got this!',
      'Ooh, what’s next?',
      'High five!'
    ];
    final next =
        (_motion.action + 1 + _motion.random.nextInt(lines.length - 1)) %
            lines.length;
    _motion.gesture(next);
    setState(() => _reply = lines[next]);
    _reset?.cancel();
    _reset = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _reply = null);
    });
    if (_blocked && !_muted) {
      setState(() => _blocked = false);
      unawaited(_sound());
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _motion.dispose();
    _shader?.dispose();
    _reset?.cancel();
    unawaited(_player?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final greeting = widget.name == null ? 'Hi there!' : 'Hi ${widget.name}!';
    final style =
        switch (widget.gender) { 'male' => 1.0, 'female' => 2.0, _ => 0.0 };
    final reduce = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
        height: 84,
        child: Padding(
            padding: const EdgeInsets.only(left: 8, right: 12),
            child: Row(children: [
              Semantics(
                  button: true,
                  label: 'Play with your companion',
                  child: InkResponse(
                      onTap: _react,
                      radius: 38,
                      child: TweenAnimationBuilder<double>(
                          key: ValueKey(_entrance),
                          duration: reduce
                              ? Duration.zero
                              : const Duration(milliseconds: 540),
                          curve: Curves.easeOutBack,
                          tween: Tween(begin: .55, end: 1),
                          builder: (_, scale, child) => Transform.scale(
                              scale: scale,
                              alignment: Alignment.bottomCenter,
                              child: child),
                          child: RepaintBoundary(
                              child: SizedBox.square(
                                  dimension: 80,
                                  child: _shader == null
                                      ? Center(
                                          child: _ready
                                              ? const Icon(Icons.person_outline)
                                              : const SizedBox.square(
                                                  dimension: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                          strokeWidth: 2)))
                                      : CustomPaint(
                                          painter: _Character(
                                              _shader!,
                                              _motion,
                                              style,
                                              MediaQuery.devicePixelRatioOf(
                                                  context)))))))),
              const SizedBox(width: 6),
              Expanded(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(greeting,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium),
                    AnimatedSwitcher(
                        duration: reduce
                            ? Duration.zero
                            : const Duration(milliseconds: 200),
                        child: Text(
                            _blocked
                                ? 'Tap me for sound'
                                : _reply ?? 'Welcome back!',
                            key: ValueKey((_blocked, _reply)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: theme.colorScheme.primary))),
                  ])),
              Semantics(
                  label: _muted ? 'Unmute welcome' : 'Mute welcome',
                  toggled: !_muted,
                  child: IconButton(
                      onPressed: _ready ? _toggle : null,
                      icon: Icon(
                          _muted
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          size: 21))),
            ])));
  }
}

// Drive just the canvas at up to 30 fps. No widget rebuilds on idle frames.
class _Motion extends ChangeNotifier {
  final random = math.Random();
  double time = 0, start = -10, nextBlink = 1.35, nextLook = 1.9, nextPose = 8;
  double x = 0, y = 0, tx = 0, ty = 0;
  int action = 0;
  void gesture(int kind) {
    start = time;
    action = kind;
    nextPose = time + 7 + random.nextDouble() * 10;
    notifyListeners();
  }

  void advance(Duration elapsed) {
    final now = elapsed.inMicroseconds / 1e6;
    if (now >= time && now - time < .032) return;
    if (now < time) {
      nextBlink = 1;
      nextLook = 1;
      start = -10;
      nextPose = 8;
    }
    time = now;
    if (time > nextBlink + .16) {
      nextBlink = time + 1.8 + random.nextDouble() * 3.4;
    }
    if (time > nextLook) {
      nextLook = time + 1.3 + random.nextDouble() * 2.9;
      tx = random.nextDouble() * 1.8 - .9;
      ty = random.nextDouble() * 1.2 - .6;
    }
    x += (tx - x) * .32;
    y += (ty - y) * .32;
    if (time > nextPose) {
      gesture(random.nextInt(4));
      return;
    }
    notifyListeners();
  }
}

class _Character extends CustomPainter {
  _Character(this.shader, this.motion, this.style, this.pixelRatio)
      : super(repaint: motion);
  final ui.FragmentShader shader;
  final _Motion motion;
  final double style, pixelRatio;
  @override
  void paint(Canvas canvas, Size size) {
    final t = motion.time;
    final dt = t - motion.start;
    final pulse = math
        .min((dt * 5).clamp(0.0, 1.0), ((2.3 - dt) * 3).clamp(0.0, 1.0))
        .toDouble();
    final wave = motion.action == 0 || motion.action == 3 ? pulse : 0.0;
    final wink = motion.action == 1 ? pulse : 0.0;
    final surprise = motion.action == 2 ? pulse : 0.0;
    final blink =
        (1 - (t - motion.nextBlink).abs() / .092).clamp(0.0, 1.0).toDouble();
    final hop = motion.action == 3
        ? math.sin(math.pi * (dt / .65).clamp(0.0, 1.0)) * 4
        : 0.0;
    final values = <double>[
      size.width,
      size.height,
      style,
      .63 * math.sin(t * 2.6),
      math.sin(t * 1.17) * .05 + .12 * wink - .085 * wave,
      motion.x * .135 + .09 * math.sin(t * .84),
      motion.x,
      motion.y,
      blink,
      wave,
      math.sin(dt * 12) * .36,
      .36 + .1 * math.sin(t * 2.2) + pulse * .51,
      surprise,
      wink,
      hop,
      pixelRatio
    ];
    for (int i = 0; i < values.length; i++) {
      shader.setFloat(i, values[i]);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_Character old) =>
      old.style != style ||
      old.shader != shader ||
      old.pixelRatio != pixelRatio;
}
