import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/services/user_preferences.dart';

/// Paints Memoir's subtle optional retro-minimal background texture
/// (`dots`, `grid`, `scanlines`, or `none`) with optional ambient motion.
class RetroBackdrop extends StatefulWidget {
  final Widget child;
  final MemoirBackgroundEffect? effectOverride;

  const RetroBackdrop({super.key, required this.child, this.effectOverride});

  @override
  State<RetroBackdrop> createState() => _RetroBackdropState();
}

class _RetroBackdropState extends State<RetroBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );

  @override
  void initState() {
    super.initState();
    UserPreferences.themeNotifier.addListener(_handlePrefsChange);
  }

  void _handlePrefsChange() {
    if (!mounted) return;
    _syncAnimation(context);
    setState(() {});
  }

  bool _shouldAnimate(BuildContext context, MemoirBackgroundEffect effect) {
    return effect != MemoirBackgroundEffect.none &&
        UserPreferences.animateBackground &&
        !MediaQuery.disableAnimationsOf(context);
  }

  void _syncAnimation(BuildContext context) {
    if (!mounted) return;
    final MemoirBackgroundEffect effect =
        widget.effectOverride ?? UserPreferences.backgroundEffect;
    if (_shouldAnimate(context, effect)) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation(context);
  }

  @override
  void didUpdateWidget(covariant RetroBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation(context);
  }

  @override
  void dispose() {
    UserPreferences.themeNotifier.removeListener(_handlePrefsChange);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MemoirBackgroundEffect effect =
        widget.effectOverride ?? UserPreferences.backgroundEffect;

    if (effect == MemoirBackgroundEffect.none) {
      return widget.child;
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color patternColor = context.colorScheme.onSurface.withValues(
      alpha: isDark ? 0.055 : 0.06,
    );
    final Color accentHighlight = context.colorScheme.primary.withValues(
      alpha: isDark ? 0.085 : 0.065,
    );
    final bool animated = _shouldAnimate(context, effect);

    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (_, _) {
                  return CustomPaint(
                    painter: _RetroPatternPainter(
                      effect: effect,
                      color: patternColor,
                      accentColor: accentHighlight,
                      progress: animated ? _controller.value : 0.0,
                      animated: animated,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _RetroPatternPainter extends CustomPainter {
  final MemoirBackgroundEffect effect;
  final Color color;
  final Color accentColor;
  final double progress;
  final bool animated;

  const _RetroPatternPainter({
    required this.effect,
    required this.color,
    required this.accentColor,
    required this.progress,
    required this.animated,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!size.width.isFinite || !size.height.isFinite || size.isEmpty) return;

    final Paint paint =
        Paint()
          ..color = color
          ..strokeWidth = 1;

    switch (effect) {
      case MemoirBackgroundEffect.none:
        return;
      case MemoirBackgroundEffect.dots:
        const double step = 20;
        if (!animated) {
          for (double x = 10; x < size.width; x += step) {
            for (double y = 10; y < size.height; y += step) {
              canvas.drawCircle(Offset(x, y), 1.0, paint);
            }
          }
          return;
        }
        final double phase = progress * math.pi * 2;
        final Paint wavePaint = Paint();
        for (double x = 10; x < size.width; x += step) {
          for (double y = 10; y < size.height; y += step) {
            final double wave = 0.5 + 0.5 * math.sin((x + y) * 0.022 - phase);
            wavePaint.color =
                Color.lerp(color, accentColor, wave * 0.65) ?? color;
            canvas.drawCircle(Offset(x, y), 0.9 + wave * 0.65, wavePaint);
          }
        }
      case MemoirBackgroundEffect.grid:
        const double step = 28;
        final double shift = animated ? progress * step : 0.0;
        for (double x = shift % step; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        }
        for (double y = shift % step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case MemoirBackgroundEffect.scanlines:
        const double step = 6;
        for (double y = 0; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
        if (animated && size.height > 0) {
          final double bandHeight = 76;
          final double sweepY =
              -bandHeight + (size.height + bandHeight * 2) * progress;
          final Rect bandRect = Rect.fromLTWH(
            0,
            sweepY,
            size.width,
            bandHeight,
          );
          final Paint sweepPaint =
              Paint()
                ..shader = LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    accentColor.withValues(alpha: 0),
                    accentColor,
                    accentColor.withValues(alpha: 0),
                  ],
                ).createShader(bandRect);
          canvas.drawRect(bandRect, sweepPaint);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _RetroPatternPainter oldDelegate) {
    return oldDelegate.effect != effect ||
        oldDelegate.color != color ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.progress != progress ||
        oldDelegate.animated != animated;
  }
}

/// Displays Memoir's theme-accent-aware vector rotary-dial mark.
class MemoirLogoMark extends StatelessWidget {
  final double size;
  final bool withHero;

  const MemoirLogoMark({super.key, this.size = 40, this.withHero = false});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Widget mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.colorScheme.surface,
        borderRadius: BorderRadius.circular(size * 0.22),
        border: Border.all(color: context.colorScheme.outlineVariant, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        size: Size.square(size),
        painter: _MemoirLogoPainter(
          accent: context.colorScheme.primary,
          knobColor: isDark ? MemoirTokens.darkRecessed : MemoirTokens.lightInk,
          keyholeColor:
              isDark ? MemoirTokens.darkInk : MemoirTokens.lightCanvas,
          ledColor: MemoirTokens.mintSuccess,
          knobRingColor:
              isDark ? context.colorScheme.outlineVariant : Colors.transparent,
        ),
      ),
    );

    if (!withHero) return mark;
    return Hero(tag: 'Logo', child: mark);
  }
}

class _MemoirLogoPainter extends CustomPainter {
  final Color accent;
  final Color knobColor;
  final Color keyholeColor;
  final Color ledColor;
  final Color knobRingColor;

  const _MemoirLogoPainter({
    required this.accent,
    required this.knobColor,
    required this.keyholeColor,
    required this.ledColor,
    required this.knobRingColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!size.width.isFinite || !size.height.isFinite || size.isEmpty) return;

    final double w = size.width;
    final Offset center = Offset(w / 2, w / 2);

    final double ringRadius = w * 0.335;
    final double strokeWidth = (w * 0.032).clamp(1.3, 4.0);

    final Paint ringPaint =
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.butt;

    canvas.drawCircle(center, ringRadius, ringPaint);

    // Cardinal index ticks extending from the outer dial ring
    final double tickOuter = w * 0.405;
    final List<Offset> dirs = [
      const Offset(0, -1),
      const Offset(1, 0),
      const Offset(0, 1),
      const Offset(-1, 0),
    ];
    for (final Offset dir in dirs) {
      canvas.drawLine(
        center + dir * ringRadius,
        center + dir * tickOuter,
        ringPaint,
      );
    }

    // Center recessed dial knob
    final double knobRadius = w * 0.265;
    canvas.drawCircle(center, knobRadius, Paint()..color = knobColor);
    if (knobRingColor.a > 0) {
      canvas.drawCircle(
        center,
        knobRadius,
        Paint()
          ..color = knobRingColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    // Accent dial pointer notch at 12 o'clock
    final Paint notchPaint =
        Paint()
          ..color = accent
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx, center.dy - knobRadius + strokeWidth * 0.4),
      Offset(center.dx, center.dy - knobRadius + w * 0.085),
      notchPaint,
    );

    // Keyhole cutout inside the knob
    final Paint keyholePaint = Paint()..color = keyholeColor;
    final double holeRadius = w * 0.068;
    final Offset holeCenter = Offset(center.dx, center.dy - w * 0.025);
    canvas.drawCircle(holeCenter, holeRadius, keyholePaint);

    final Path stem =
        Path()
          ..moveTo(center.dx - w * 0.034, holeCenter.dy + w * 0.035)
          ..lineTo(center.dx + w * 0.034, holeCenter.dy + w * 0.035)
          ..lineTo(center.dx + w * 0.052, holeCenter.dy + w * 0.14)
          ..lineTo(center.dx - w * 0.052, holeCenter.dy + w * 0.14)
          ..close();
    canvas.drawPath(stem, keyholePaint);

    // Top-right status LED indicator
    canvas.drawCircle(
      Offset(w * 0.84, w * 0.16),
      w * 0.052,
      Paint()..color = ledColor,
    );
  }

  @override
  bool shouldRepaint(covariant _MemoirLogoPainter oldDelegate) {
    return oldDelegate.accent != accent ||
        oldDelegate.knobColor != knobColor ||
        oldDelegate.keyholeColor != keyholeColor ||
        oldDelegate.ledColor != ledColor ||
        oldDelegate.knobRingColor != knobRingColor;
  }
}

/// Framed rounded-square icon button matching the hardware-inspired UI.
class RetroSquareIconButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? borderColor;
  final Color? backgroundColor;
  final double size;

  const RetroSquareIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.borderColor,
    this.backgroundColor,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final Widget button = Material(
      color: backgroundColor ?? context.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
        side: BorderSide(
          color: borderColor ?? context.colorScheme.outlineVariant,
          width: 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
        onTap: onPressed,
        child: SizedBox(width: size, height: size, child: Center(child: icon)),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// Uppercase monospace section header used above grouped cards across
/// settings and editor pages.
class RetroSectionHeader extends StatelessWidget {
  final String title;
  final EdgeInsetsGeometry padding;

  const RetroSectionHeader(
    this.title, {
    super.key,
    this.padding = const EdgeInsets.only(left: 4, bottom: 8),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Text(
        title.toUpperCase(),
        style: context.textTheme.labelSmall?.copyWith(
          color: context.colorScheme.onSurfaceVariant,
          letterSpacing: 1.0,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
