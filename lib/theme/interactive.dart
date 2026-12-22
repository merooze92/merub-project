import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const motion = Duration(milliseconds: 230);

class Appearance extends StatefulWidget {
  const Appearance({super.key, required this.builder});
  final Widget Function(ThemeMode mode) builder;
  @override
  State<Appearance> createState() => _AppearanceState();
}

class _AppearanceState extends State<Appearance> {
  static const key = 'lifesync.appearance';
  ThemeMode mode = ThemeMode.system;
  bool changed = false;

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(key);
      if (!mounted || changed) return;
      setState(() => mode =
          ThemeMode.values.where((m) => m.name == saved).firstOrNull ??
              ThemeMode.system);
    } catch (_) {
      // Keep system appearance when browser storage is blocked.
    }
  }

  Future<void> select(ThemeMode next, ScaffoldMessengerState messenger) async {
    changed = true;
    setState(() => mode = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mode != next) return;
      if (await prefs.setString(key, next.name)) return;
    } catch (_) {
      // The selected mode still works for this session.
    }
    if (messenger.mounted) {
      messenger.showSnackBar(const SnackBar(
          content: Text(
              'Appearance changed for this session. Could not save it on this device.')));
    }
  }

  @override
  Widget build(BuildContext context) =>
      _Mode(mode, child: widget.builder(mode));
}

class AppearanceMenu extends StatelessWidget {
  const AppearanceMenu({super.key});
  static const options = {
    ThemeMode.light: ('Light mode', Icons.light_mode_outlined),
    ThemeMode.dark: ('Dark mode', Icons.dark_mode_outlined),
    ThemeMode.system: ('System default', Icons.brightness_auto_outlined),
  };

  @override
  Widget build(BuildContext context) {
    final appearance = context.findAncestorStateOfType<_AppearanceState>();
    if (appearance == null) return const SizedBox.shrink();
    final mode = context.dependOnInheritedWidgetOfExactType<_Mode>()?.mode ??
        appearance.mode;
    return PopupMenuButton<ThemeMode>(
      tooltip: 'Appearance',
      position: PopupMenuPosition.under,
      icon: Icon(options[mode]!.$2),
      onSelected: (next) =>
          appearance.select(next, ScaffoldMessenger.of(context)),
      itemBuilder: (_) => [
        for (final option in options.entries)
          PopupMenuItem(
              value: option.key,
              child: Row(children: [
                Icon(option.value.$2, size: 20),
                const SizedBox(width: 12),
                Expanded(child: Text(option.value.$1)),
                if (mode == option.key)
                  const Icon(Icons.check_rounded, size: 20)
              ]))
      ],
    );
  }
}

// The selected mode can change without changing the effective brightness.
class _Mode extends InheritedWidget {
  const _Mode(this.mode, {required super.child});
  final ThemeMode mode;
  @override
  bool updateShouldNotify(_Mode oldWidget) => mode != oldWidget.mode;
}

class LifeCard extends StatefulWidget {
  const LifeCard(
      {super.key,
      required this.child,
      this.color,
      this.margin,
      this.clipBehavior});
  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry? margin;
  final Clip? clipBehavior;
  @override
  State<LifeCard> createState() => _LifeCardState();
}

class _LifeCardState extends State<LifeCard> {
  bool hover = false, focus = false;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = hover || focus;
    final dark = colors.brightness == Brightness.dark;
    final radius = BorderRadius.circular(24);
    final edge = Colors.white.withValues(alpha: dark ? .19 : .88);
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: widget.margin ?? EdgeInsets.zero,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (value) => setState(() => focus = value),
        child: MouseRegion(
          onEnter: (_) => setState(() => hover = true),
          onExit: (_) => setState(() => hover = false),
          child: AnimatedContainer(
            duration: reduce ? Duration.zero : motion,
            curve: Curves.easeOutCubic,
            transform:
                Matrix4.translationValues(0, hover && !reduce ? -2 : 0, 0),
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                    color: (active
                            ? const Color(0xff00bfc1)
                            : const Color(0xff004a50))
                        .withValues(
                            alpha: active
                                ? .22
                                : dark
                                    ? .15
                                    : .075),
                    blurRadius: active ? 24 : 16,
                    offset: Offset(0, active ? 9 : 5))
              ],
            ),
            child: ClipRRect(
                borderRadius: radius,
                child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                              Colors.white.withValues(alpha: dark ? .08 : .48),
                              const Color(0x1640e0d0)
                            ])),
                        child: Card(
                          margin: EdgeInsets.zero,
                          clipBehavior: widget.clipBehavior,
                          color:
                              widget.color?.withValues(alpha: dark ? .76 : .65),
                          shape: RoundedRectangleBorder(
                              borderRadius: radius,
                              side: BorderSide(
                                  color: active
                                      ? colors.primary
                                          .withValues(alpha: focus ? .85 : .56)
                                      : edge)),
                          child: widget.child,
                        )))),
          ),
        ),
      ),
    );
  }
}

class LifeBackdrop extends StatelessWidget {
  const LifeBackdrop({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final dark = c.brightness == Brightness.dark;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(
          child: DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                    c.primaryContainer,
                    c.surfaceContainerLowest,
                    c.secondaryContainer
                  ],
                      stops: const [
                    0,
                    .53,
                    1
                  ])),
              child: TweenAnimationBuilder<double>(
                  key: ValueKey(dark),
                  duration: reduce
                      ? Duration.zero
                      : const Duration(milliseconds: 2200),
                  curve: Curves.easeOutCubic,
                  tween: Tween(begin: 0, end: 1),
                  builder: (_, progress, __) =>
                      CustomPaint(painter: _WaterLight(dark, progress))))),
      child
    ]);
  }
}

// Settle after entry to avoid constantly repainting every glass surface.
class _WaterLight extends CustomPainter {
  const _WaterLight(this.dark, this.progress);
  final bool dark;
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide.clamp(320.0, 860.0);
    final drift = (1 - progress) * unit * .055;
    void bubble(
        double x, double y, double scale, Color tint, double direction) {
      final center =
          Offset(size.width * x + drift * direction, size.height * y - drift);
      final r = unit * scale;
      final color = tint.withValues(alpha: dark ? .15 : .32);
      final glow = RadialGradient(colors: [color, color.withValues(alpha: 0)]);
      canvas.drawCircle(
          center,
          r * 1.9,
          Paint()
            ..shader = glow.createShader(
                Rect.fromCircle(center: center, radius: r * 1.9)));
      canvas.drawCircle(
          center,
          r,
          Paint()
            ..shader = const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0x29ffffff), Color(0x0140e0d0)])
                .createShader(Rect.fromCircle(center: center, radius: r)));
      canvas.drawCircle(
          center,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = Colors.white.withValues(alpha: dark ? .09 : .38));
    }

    bubble(.08, .35, .24, const Color(0xff40e0d0), 1);
    bubble(.92, .12, .32, const Color(0xff00bfc1), -1);
    bubble(.69, .7, .18, const Color(0xff40e0d0), 1);
    bubble(.21, .94, .22, const Color(0xff51e6ac), -1);
    bubble(.93, .58, .052, const Color(0xffa7f3e8), -1);
    bubble(.41, .38, .067, const Color(0xffa7f3e8), 1);
  }

  @override
  bool shouldRepaint(_WaterLight old) =>
      old.dark != dark || old.progress != progress;
}

// Keep the tab subtrees mounted so forms, scroll positions and chat survive.
class PageStack extends StatefulWidget {
  const PageStack({super.key, required this.index, required this.children});
  final int index;
  final List<Widget> children;
  @override
  State<PageStack> createState() => _PageStackState();
}

class _PageStackState extends State<PageStack>
    with SingleTickerProviderStateMixin {
  late final controller =
      AnimationController(vsync: this, duration: motion, value: 1);
  @override
  void didUpdateWidget(PageStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) controller.forward(from: 0);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animation = controller.drive(CurveTween(curve: Curves.easeOutCubic));
    final reduce = MediaQuery.disableAnimationsOf(context);
    return FadeTransition(
        opacity: animation.drive(Tween(begin: reduce ? 1.0 : .68, end: 1.0)),
        child: SlideTransition(
            position: animation.drive(Tween(
                begin: reduce ? Offset.zero : const Offset(0, .012),
                end: Offset.zero)),
            child: IndexedStack(index: widget.index, children: [
              for (final (index, screen) in widget.children.indexed)
                TickerMode(enabled: index == widget.index, child: screen)
            ])));
  }
}
