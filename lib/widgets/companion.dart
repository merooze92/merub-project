import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show PointerDeviceKind;

import '../services/welcome_sound.dart'
    if (dart.library.js_interop) '../services/welcome_sound_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../state/app_controller.dart';

// Matches LifeSync's navigation destinations and the shader's scene uniform.
enum CompanionScene {
  home,
  tasks,
  wardrobe,
  budget,
  detective,
  travel,
  ai,
  profile
}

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
                            scene: current.home
                                ? CompanionScene.home
                                : CompanionScene.tasks))))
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
  static double sceneSize(BuildContext context, CompanionScene scene) {
    final width = MediaQuery.sizeOf(context).width;
    if (scene == CompanionScene.travel) return width < 600 ? 72 : 100;
    return width < 360
        ? 40
        : width < 600
            ? 52
            : 88;
  }

  const Companion(
      {super.key,
      required this.name,
      required this.userId,
      required this.gender,
      this.scene = CompanionScene.home,
      this.loginStamp});
  final String? name;
  final String userId;
  final String gender;
  final CompanionScene scene;
  bool get home => scene == CompanionScene.home;
  bool get header => home || scene == CompanionScene.tasks;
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
  Offset? _dragged;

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
    if (!widget.header) return;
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
    if (!reduce &&
        widget.scene != CompanionScene.profile &&
        !_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(Companion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scene != oldWidget.scene) {
      _motion.entered = _motion.time;
      _reset?.cancel();
      _reply = null;
    }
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

  Widget _figure(double side) {
    final style =
        switch (widget.gender) { 'male' => 1.0, 'female' => 2.0, _ => 0.0 };
    return RepaintBoundary(
        child: SizedBox.square(
            key: ValueKey('figure-${widget.scene.name}'),
            dimension: side,
            child: _shader == null
                ? const SizedBox.shrink()
                : CustomPaint(
                    painter: _Character(
                        _shader!,
                        _motion,
                        style,
                        MediaQuery.devicePixelRatioOf(context),
                        widget.scene))));
  }

  Widget _overlay(BuildContext context, bool reduce) {
    final scene = widget.scene;
    return LayoutBuilder(builder: (context, bounds) {
      final w = bounds.maxWidth, h = bounds.maxHeight;
      final side =
          math.min(math.min(w, h), Companion.sceneSize(context, scene));
      final xMax = w - side, yMax = h - side;
      final figure = IgnorePointer(child: _figure(side));
      if (scene == CompanionScene.travel) {
        return IgnorePointer(
            child: ClipRect(
                child: Align(
                    alignment: Alignment.bottomLeft,
                    child: AnimatedBuilder(
                        animation: _motion,
                        child: figure,
                        builder: (context, child) {
                          final course = w + side;
                          final distance = reduce
                              ? 12.0
                              : ((_motion.elapsed * side * .68 + side) %
                                      course) -
                                  side;
                          return Transform.translate(
                              offset: Offset(distance, -2), child: child);
                        }))));
      }
      final budget = scene == CompanionScene.budget;
      final origin = budget
          ? (_dragged ?? Offset(0, yMax * .46))
          : Offset(0, scene == CompanionScene.wardrobe ? yMax * .24 : yMax - 4);
      Offset constrain(Offset p) =>
          Offset(p.dx.clamp(0.0, xMax), p.dy.clamp(0.0, yMax));
      final spot = constrain(origin);
      return Stack(children: [
        Positioned(
            left: spot.dx,
            top: spot.dy,
            child: budget
                ? MouseRegion(
                    opaque: false,
                    cursor: SystemMouseCursors.grab,
                    hitTestBehavior: HitTestBehavior.translucent,
                    child: GestureDetector(
                        supportedDevices: const {PointerDeviceKind.mouse},
                        behavior: HitTestBehavior.translucent,
                        dragStartBehavior: DragStartBehavior.down,
                        onPanUpdate: (details) => setState(() => _dragged =
                            constrain((_dragged == null
                                    ? spot
                                    : constrain(_dragged!)) +
                                details.delta)),
                        child: figure))
                : figure),
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (widget.scene == CompanionScene.profile) {
      return ClipOval(
          child: Transform.scale(
              scale: 1.5,
              alignment: const Alignment(0, -.62),
              child: _figure(72)));
    }
    if (!widget.header) {
      return TweenAnimationBuilder<double>(
          key: ValueKey(widget.scene),
          duration: reduce ? Duration.zero : const Duration(milliseconds: 260),
          tween: Tween(begin: 0, end: 1),
          curve: Curves.easeOut,
          builder: (_, value, child) => Opacity(
              opacity: value,
              child: Transform.translate(
                  offset: Offset(0, 8 * (1 - value)), child: child)),
          child: _overlay(context, reduce));
    }
    final greeting = widget.home
        ? 'Hey!'
        : widget.name == null
            ? 'Hi there!'
            : 'Hi ${widget.name}!';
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
                          child: _figure(80)))),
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
                    if (_blocked || _reply != null || !widget.home)
                      Text(
                          _blocked
                              ? 'Tap me for sound'
                              : _reply ?? 'Welcome back!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: theme.colorScheme.primary)),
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
  double entered = 0;
  double get elapsed => math.max(0, time - entered);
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
      entered = 0;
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
  _Character(this.shader, this.motion, this.style, this.pixelRatio, this.scene)
      : super(repaint: motion);
  final ui.FragmentShader shader;
  final _Motion motion;
  final double style, pixelRatio;
  final CompanionScene scene;
  @override
  void paint(Canvas canvas, Size size) {
    final t = motion.elapsed;
    final dt = motion.time - motion.start;
    final pulse = math
        .min((dt * 5).clamp(0.0, 1.0), ((2.3 - dt) * 3).clamp(0.0, 1.0))
        .toDouble();
    final wave = motion.action == 0 || motion.action == 3 ? pulse : 0.0;
    final wink = motion.action == 1 ? pulse : 0.0;
    final surprise = motion.action == 2 ? pulse : 0.0;
    final blink = (1 - (motion.time - motion.nextBlink).abs() / .092)
        .clamp(0.0, 1.0)
        .toDouble();
    final hop = motion.action == 3
        ? math.sin(math.pi * (dt / .65).clamp(0.0, 1.0)) * 4
        : 0.0;
    final fashion = scene == CompanionScene.wardrobe;
    final advisor = scene == CompanionScene.budget;
    final search = scene == CompanionScene.detective;
    final driving = scene == CompanionScene.travel;
    final pose = .5 - .5 * math.cos(t * (search ? 1.55 : 1.24));
    final check = math.pow(1 - pose, 2).toDouble();
    final values = <double>[
      size.width,
      size.height,
      style,
      .63 * math.sin(t * 2.6),
      math.sin(t * 1.17) * .05 +
          (fashion
              ? .25 * (pose - .5)
              : search
                  ? .18 * (.5 - pose)
                  : advisor
                      ? -.13 * pose
                      : .12 * wink - .085 * wave),
      driving
          ? .35 + .055 * math.sin(t * 4)
          : search
              ? .48 * (pose - .5)
              : advisor
                  ? .32 * pose
                  : fashion
                      ? -.28 * check
                      : motion.x * .135 + .09 * math.sin(t * .84),
      driving
          ? .85
          : search
              ? 2 * pose - 1
              : advisor
                  ? pose
                  : fashion
                      ? -check
                      : motion.x,
      advisor
          ? -1.5 * pose
          : fashion
              ? -1.6 * check
              : motion.y,
      blink,
      fashion
          ? .18 + .78 * pose
          : driving || search || advisor
              ? 0
              : wave,
      math.sin(dt * 12) * .36,
      .36 + .1 * math.sin(t * 2.2) + pulse * .51,
      search ? math.pow(pose, 8).toDouble() : surprise,
      fashion ? math.pow(pose, 18).toDouble() : wink,
      driving || search || advisor ? 0 : hop,
      pixelRatio,
      scene.index.toDouble(),
      t,
      pose,
      t * .68 * 114 / 13
    ];
    for (int i = 0; i < values.length; i++) {
      shader.setFloat(i, values[i]);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_Character old) =>
      old.scene != scene ||
      old.style != style ||
      old.shader != shader ||
      old.pixelRatio != pixelRatio;
}
