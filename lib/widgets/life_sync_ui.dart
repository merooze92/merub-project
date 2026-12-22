import 'package:flutter/material.dart';

import '../theme/lifesync_theme.dart';

class PageHeading extends StatelessWidget {
  const PageHeading({
    required this.title,
    required this.subtitle,
    this.trailing,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        LifeSyncSpacing.page,
        4,
        LifeSyncSpacing.page,
        18,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    required this.title,
    this.eyebrow,
    this.trailing,
    super.key,
  });

  final String title;
  final String? eyebrow;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[
                Text(
                  eyebrow!.toUpperCase(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: context.tones.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                ),
                const SizedBox(height: 4),
              ],
              Text(title, style: Theme.of(context).textTheme.titleLarge),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    required this.label,
    required this.color,
    this.icon,
    super.key,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class StudioHeader extends StatelessWidget {
  const StudioHeader(this.title, this.subtitle,
      {super.key, this.icon = Icons.auto_awesome_rounded});
  final String title, subtitle;
  final IconData icon;
  @override
  Widget build(BuildContext context) => GradientPanel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: const Color(0xffa7f3d0), size: 30),
        const SizedBox(height: 22),
        Text(title,
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(color: Colors.white)),
        const SizedBox(height: 8),
        Text(subtitle,
            style: const TextStyle(color: Color(0xffe2eee8), height: 1.5)),
      ]));
}

class GradientPanel extends StatelessWidget {
  const GradientPanel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
              color: Color(0x20034140), blurRadius: 24, offset: Offset(0, 10))
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 240),
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? const [
                        Color(0xff113437),
                        Color(0xff075158),
                        Color(0xff09696d)
                      ]
                    : const [
                        Color(0xff053e48),
                        Color(0xff07686e),
                        Color(0xff087e83)
                      ]),
          ),
          child: CustomPaint(
              painter: const _OrbitPattern(),
              child: Padding(padding: const EdgeInsets.all(24), child: child)),
        ),
      ),
    );
  }
}

// Decorative arcs are drawn once per size, behind the content.
class _OrbitPattern extends CustomPainter {
  const _OrbitPattern();
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * .92, size.height * .17);
    final radius = size.shortestSide * .82;
    final glow = Paint()
      ..shader =
          const RadialGradient(colors: [Color(0x3540e0d0), Color(0x0014b8a6)])
              .createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, glow);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x2099f6e4);
    for (final fraction in [.38, .61, .86, 1.12]) {
      canvas.drawCircle(center, radius * fraction, line);
    }
    canvas.drawCircle(center + Offset(-radius * .61, 0), 3.5,
        Paint()..color = const Color(0x88a7f3d0));
    canvas.drawCircle(center + Offset(0, radius * .86), 2.5,
        Paint()..color = const Color(0x8899f6e4));
  }

  @override
  bool shouldRepaint(_OrbitPattern oldDelegate) => false;
}
