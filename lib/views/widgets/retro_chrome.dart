import 'dart:async';
import 'dart:math' as math;

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/services/user_preferences.dart';

/// Paints Memoir's retro-minimal background texture (`dots`, `grid`,
/// `scanlines`, or `none`) with optional smooth 60fps canvas animations.
class RetroBackdrop extends StatefulWidget {
  final Widget child;
  final MemoirBackgroundEffect? effectOverride;

  const RetroBackdrop({super.key, required this.child, this.effectOverride});

  @override
  State<RetroBackdrop> createState() => _RetroBackdropState();
}

class _RetroBackdropState extends State<RetroBackdrop>
    with SingleTickerProviderStateMixin {
  static const Duration _loopDuration = Duration(seconds: 7);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _loopDuration,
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
    final Color primary = context.colorScheme.primary;
    final Color patternColor = context.colorScheme.onSurface.withValues(
      alpha: isDark ? 0.12 : 0.09,
    );
    final Color accentHighlight = primary.withValues(
      alpha: isDark ? 0.50 : 0.36,
    );
    final Color glowColor = primary.withValues(alpha: isDark ? 0.16 : 0.11);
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
                      glowColor: glowColor,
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
  final Color glowColor;
  final double progress;
  final bool animated;

  const _RetroPatternPainter({
    required this.effect,
    required this.color,
    required this.accentColor,
    required this.glowColor,
    required this.progress,
    required this.animated,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!size.width.isFinite || !size.height.isFinite || size.isEmpty) return;

    switch (effect) {
      case MemoirBackgroundEffect.none:
        return;
      case MemoirBackgroundEffect.dots:
        _paintDots(canvas, size);
      case MemoirBackgroundEffect.grid:
        _paintGrid(canvas, size);
      case MemoirBackgroundEffect.scanlines:
        _paintScanlines(canvas, size);
    }
  }

  /// Paints a reactive LED dot matrix driven by overlapping diagonal and radial ripples.
  void _paintDots(Canvas canvas, Size size) {
    const double step = 22;
    if (!animated) {
      final Paint staticPaint = Paint()..color = color;
      for (double x = 11; x < size.width; x += step) {
        for (double y = 11; y < size.height; y += step) {
          canvas.drawCircle(Offset(x, y), 1.25, staticPaint);
        }
      }
      return;
    }

    final double phase = progress * math.pi * 2;
    _paintAmbientOrb(canvas, size, phase, radiusFactor: 0.55);

    final Offset rippleOrigin = Offset(size.width * 0.5, size.height * 0.42);
    final Paint dotPaint = Paint();
    final Paint ringPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9;

    for (double x = 11; x < size.width; x += step) {
      for (double y = 11; y < size.height; y += step) {
        final double diagWave =
            0.5 + 0.5 * math.sin(x * 0.022 + y * 0.018 - phase);
        final double dist = math.sqrt(
          math.pow(x - rippleOrigin.dx, 2) + math.pow(y - rippleOrigin.dy, 2),
        );
        final double radialWave =
            0.5 + 0.5 * math.sin(dist * 0.028 - phase * 2);
        final double energy = (diagWave * 0.55 + radialWave * 0.45).clamp(
          0.0,
          1.0,
        );
        final double radius = 1.05 + energy * 1.95;

        dotPaint.color = Color.lerp(color, accentColor, energy) ?? color;
        canvas.drawCircle(Offset(x, y), radius, dotPaint);

        if (energy > 0.72) {
          final double haloStrength = (energy - 0.72) / 0.28;
          ringPaint.color = accentColor.withValues(
            alpha: accentColor.a * 0.45 * haloStrength,
          );
          canvas.drawCircle(Offset(x, y), radius * 1.9, ringPaint);
        }
      }
    }
  }

  /// Paints an architectural grid with intersection crosshairs and traveling data comets.
  void _paintGrid(Canvas canvas, Size size) {
    const double step = 32;
    final Paint linePaint =
        Paint()
          ..color = color
          ..strokeWidth = 1;

    if (animated) {
      _paintAmbientOrb(canvas, size, progress * math.pi * 2, radiusFactor: 0.5);
    }

    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    // Major crosshairs on every second intersection
    final Paint tickPaint =
        Paint()
          ..color = accentColor.withValues(alpha: accentColor.a * 0.45)
          ..strokeWidth = 1.1;
    const double tickRadius = 3.5;
    for (double x = step; x < size.width; x += step * 2) {
      for (double y = step; y < size.height; y += step * 2) {
        canvas.drawLine(
          Offset(x - tickRadius, y),
          Offset(x + tickRadius, y),
          tickPaint,
        );
        canvas.drawLine(
          Offset(x, y - tickRadius),
          Offset(x, y + tickRadius),
          tickPaint,
        );
      }
    }

    if (!animated) return;

    const double pulseLength = 96;
    final Paint headPaint = Paint()..color = accentColor;
    final Paint haloPaint = Paint()..color = glowColor;

    // Horizontal signal pulses gliding cleanly across grid tracks
    final int rowCount = math.max(1, (size.height / step).floor());
    const List<double> rowFractions = [0.22, 0.52, 0.81];
    for (int i = 0; i < rowFractions.length; i++) {
      final int row = ((rowCount * rowFractions[i]).round()).clamp(1, rowCount);
      final double y = row * step;
      final double span = size.width + pulseLength * 2;
      final double headX = ((progress + i * 0.37) % 1.0) * span - pulseLength;
      final double tailX = headX - pulseLength;

      final Rect rect = Rect.fromLTRB(tailX, y - 1, headX, y + 1);
      final Paint trailPaint =
          Paint()
            ..strokeWidth = 2.0
            ..shader = LinearGradient(
              colors: [accentColor.withValues(alpha: 0), accentColor],
            ).createShader(rect);
      canvas.drawLine(Offset(tailX, y), Offset(headX, y), trailPaint);
      canvas.drawCircle(Offset(headX, y), 6.5, haloPaint);
      canvas.drawCircle(Offset(headX, y), 2.3, headPaint);
    }

    // Vertical signal pulses gliding top-to-bottom along grid columns
    final int colCount = math.max(1, (size.width / step).floor());
    const List<double> colFractions = [0.25, 0.68];
    for (int i = 0; i < colFractions.length; i++) {
      final int col = ((colCount * colFractions[i]).round()).clamp(1, colCount);
      final double x = col * step;
      final double span = size.height + pulseLength * 2;
      final double headY =
          ((progress + 0.18 + i * 0.49) % 1.0) * span - pulseLength;
      final double tailY = headY - pulseLength;

      final Rect rect = Rect.fromLTRB(x - 1, tailY, x + 1, headY);
      final Paint trailPaint =
          Paint()
            ..strokeWidth = 2.0
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [accentColor.withValues(alpha: 0), accentColor],
            ).createShader(rect);
      canvas.drawLine(Offset(x, tailY), Offset(x, headY), trailPaint);
      canvas.drawCircle(Offset(x, headY), 6.5, haloPaint);
      canvas.drawCircle(Offset(x, headY), 2.3, headPaint);
    }
  }

  /// Paints crisp CRT scanlines paired with an ambient phosphor orb and dual sweep beams.
  void _paintScanlines(Canvas canvas, Size size) {
    const double step = 5;
    final Paint linePaint =
        Paint()
          ..color = color
          ..strokeWidth = 1;

    if (animated) {
      _paintAmbientOrb(canvas, size, progress * math.pi * 2, radiusFactor: 0.6);
    }

    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    if (!animated || size.height <= 0) return;

    const double beamWake = 118;
    final double primaryLead =
        -beamWake + (size.height + beamWake * 2) * progress;
    _drawScanBeam(canvas, size, primaryLead, beamWake, intensity: 1.0);

    final double secondaryProgress = (progress + 0.5) % 1.0;
    final double secondaryLead =
        -beamWake + (size.height + beamWake * 2) * secondaryProgress;
    _drawScanBeam(canvas, size, secondaryLead, beamWake * 0.7, intensity: 0.45);
  }

  void _drawScanBeam(
    Canvas canvas,
    Size size,
    double leadY,
    double wakeHeight, {
    required double intensity,
  }) {
    final Rect beamRect = Rect.fromLTWH(
      0,
      leadY - wakeHeight,
      size.width,
      wakeHeight,
    );
    final Paint wakePaint =
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              glowColor.withValues(alpha: 0),
              glowColor.withValues(alpha: glowColor.a * 1.15 * intensity),
              accentColor.withValues(alpha: accentColor.a * 0.55 * intensity),
            ],
          ).createShader(beamRect);
    canvas.drawRect(beamRect, wakePaint);

    final Paint edgePaint =
        Paint()
          ..color = accentColor.withValues(alpha: accentColor.a * intensity)
          ..strokeWidth = 1.6;
    canvas.drawLine(Offset(0, leadY), Offset(size.width, leadY), edgePaint);
  }

  /// Paints a soft Lissajous-orbiting accent glow for subtle hardware depth.
  void _paintAmbientOrb(
    Canvas canvas,
    Size size,
    double phase, {
    required double radiusFactor,
  }) {
    final Offset center = Offset(
      size.width * (0.5 + 0.24 * math.cos(phase)),
      size.height * (0.45 + 0.20 * math.sin(phase * 2)),
    );
    final double radius = math.max(size.width, size.height) * radiusFactor;
    final Rect orbRect = Rect.fromCircle(center: center, radius: radius);
    final Paint orbPaint =
        Paint()
          ..shader = RadialGradient(
            colors: [glowColor, glowColor.withValues(alpha: 0)],
          ).createShader(orbRect);
    canvas.drawCircle(center, radius, orbPaint);
  }

  @override
  bool shouldRepaint(covariant _RetroPatternPainter oldDelegate) {
    return oldDelegate.effect != effect ||
        oldDelegate.color != color ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.glowColor != glowColor ||
        oldDelegate.progress != progress ||
        oldDelegate.animated != animated;
  }
}

/// Displays Memoir's theme-accent-aware vector rotary-dial mark.
///
/// Set [animateDial] on splash/idle focal screens for gentle rotary motion
/// and LED pulsing, or drive [dialTurns] manually (for example while typing
/// the Master Password) and [errorState] to turn the status LED red.
class MemoirLogoMark extends StatefulWidget {
  final double size;
  final bool withHero;
  final bool animateDial;
  final double dialTurns;
  final bool errorState;

  const MemoirLogoMark({
    super.key,
    this.size = 40,
    this.withHero = false,
    this.animateDial = false,
    this.dialTurns = 0.0,
    this.errorState = false,
  });

  @override
  State<MemoirLogoMark> createState() => _MemoirLogoMarkState();
}

class _MemoirLogoMarkState extends State<MemoirLogoMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncDial();
  }

  @override
  void didUpdateWidget(covariant MemoirLogoMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncDial();
  }

  void _syncDial() {
    if (!mounted) return;
    final bool shouldRun =
        widget.animateDial && !MediaQuery.disableAnimationsOf(context);
    if (shouldRun && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldRun && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _paintLogo(BuildContext context, double notchAngle, double ledPulse) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color baseLed =
        widget.errorState ? MemoirTokens.errorRed : MemoirTokens.mintSuccess;

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: context.colorScheme.surface,
        borderRadius: BorderRadius.circular(widget.size * 0.22),
        border: Border.all(
          color:
              widget.errorState
                  ? MemoirTokens.errorRed.withValues(alpha: 0.7)
                  : context.colorScheme.outlineVariant,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _MemoirLogoPainter(
          accent: context.colorScheme.primary,
          knobColor: isDark ? MemoirTokens.darkRecessed : MemoirTokens.lightInk,
          keyholeColor:
              isDark ? MemoirTokens.darkInk : MemoirTokens.lightCanvas,
          ledColor: baseLed,
          ledPulse: ledPulse,
          knobRingColor:
              isDark ? context.colorScheme.outlineVariant : Colors.transparent,
          notchAngle: notchAngle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget mark =
        widget.animateDial
            ? AnimatedBuilder(
              animation: _controller,
              builder: (_, _) {
                final double t = _controller.value * math.pi * 2;
                final double notchAngle =
                    math.sin(t) * 0.36 + widget.dialTurns * math.pi * 2;
                final double ledPulse = 0.5 + 0.5 * math.sin(t * 2);
                return _paintLogo(context, notchAngle, ledPulse);
              },
            )
            : TweenAnimationBuilder<double>(
              tween: Tween<double>(end: widget.dialTurns * math.pi * 2),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (_, angle, _) => _paintLogo(context, angle, 0.0),
            );

    if (!widget.withHero) return mark;
    return Hero(tag: 'Logo', child: mark);
  }
}

class _MemoirLogoPainter extends CustomPainter {
  final Color accent;
  final Color knobColor;
  final Color keyholeColor;
  final Color ledColor;
  final double ledPulse;
  final Color knobRingColor;
  final double notchAngle;

  const _MemoirLogoPainter({
    required this.accent,
    required this.knobColor,
    required this.keyholeColor,
    required this.ledColor,
    required this.ledPulse,
    required this.knobRingColor,
    required this.notchAngle,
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

    // Accent dial pointer notch rotating around the recessed knob perimeter
    final Paint notchPaint =
        Paint()
          ..color = accent
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round;
    final double baseAngle = -math.pi / 2 + notchAngle;
    final Offset unitDir = Offset(math.cos(baseAngle), math.sin(baseAngle));
    canvas.drawLine(
      center + unitDir * (knobRadius - strokeWidth * 0.4),
      center + unitDir * (knobRadius - w * 0.085),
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

    // Top-right status LED indicator with subtle radial halo when pulsing
    final Offset ledCenter = Offset(w * 0.84, w * 0.16);
    if (ledPulse > 0.05) {
      canvas.drawCircle(
        ledCenter,
        w * (0.065 + 0.035 * ledPulse),
        Paint()..color = ledColor.withValues(alpha: 0.28 * ledPulse),
      );
    }
    canvas.drawCircle(ledCenter, w * 0.052, Paint()..color = ledColor);
  }

  @override
  bool shouldRepaint(covariant _MemoirLogoPainter oldDelegate) {
    return oldDelegate.accent != accent ||
        oldDelegate.knobColor != knobColor ||
        oldDelegate.keyholeColor != keyholeColor ||
        oldDelegate.ledColor != ledColor ||
        oldDelegate.ledPulse != ledPulse ||
        oldDelegate.knobRingColor != knobRingColor ||
        oldDelegate.notchAngle != notchAngle;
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

/// Copy button that briefly morphs into a mint checkmark icon when pressed.
class RetroCopyButton extends StatefulWidget {
  final VoidCallback onCopy;
  final String tooltip;
  final double size;
  final double iconSize;
  final Color? backgroundColor;

  const RetroCopyButton({
    super.key,
    required this.onCopy,
    this.tooltip = 'Copy',
    this.size = 40,
    this.iconSize = 15,
    this.backgroundColor,
  });

  @override
  State<RetroCopyButton> createState() => _RetroCopyButtonState();
}

class _RetroCopyButtonState extends State<RetroCopyButton> {
  static const Duration _copiedDisplayDuration = Duration(milliseconds: 1400);

  bool _copied = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  void _handlePressed() {
    widget.onCopy();
    _resetTimer?.cancel();
    setState(() => _copied = true);
    _resetTimer = Timer(_copiedDisplayDuration, () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return RetroSquareIconButton(
      size: widget.size,
      tooltip: widget.tooltip,
      backgroundColor:
          _copied
              ? MemoirTokens.mintSuccess.withValues(alpha: 0.14)
              : widget.backgroundColor,
      borderColor:
          _copied ? MemoirTokens.mintSuccess.withValues(alpha: 0.7) : null,
      onPressed: _handlePressed,
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        transitionBuilder:
            (child, anim) => ScaleTransition(
              scale: anim,
              child: FadeTransition(opacity: anim, child: child),
            ),
        child:
            _copied
                ? FaIcon(
                  FontAwesomeIcons.check,
                  key: const ValueKey<String>('copied'),
                  size: widget.iconSize,
                  color: MemoirTokens.mintSuccess,
                )
                : FaIcon(
                  FontAwesomeIcons.solidCopy,
                  key: const ValueKey<String>('copy'),
                  size: widget.iconSize,
                ),
      ),
    );
  }
}

/// Timer-free staggered fade + slight upward slide entrance for list cards.
class StaggeredReveal extends StatelessWidget {
  final int index;
  final Widget child;

  const StaggeredReveal({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    final int clamped = index.clamp(0, 6);
    final Duration duration = Duration(milliseconds: 220 + clamped * 32);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 14),
            child: child,
          ),
        );
      },
      child: child,
    );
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
