import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/assets.dart';
import 'package:memoir/services/user_preferences.dart';

/// Paints Memoir's subtle optional retro-minimal background texture
/// (`dots`, `grid`, `scanlines`, or `none`) behind page content.
class RetroBackdrop extends StatelessWidget {
  final Widget child;
  final MemoirBackgroundEffect? effectOverride;

  const RetroBackdrop({super.key, required this.child, this.effectOverride});

  @override
  Widget build(BuildContext context) {
    final MemoirBackgroundEffect effect =
        effectOverride ?? UserPreferences.backgroundEffect;
    if (effect == MemoirBackgroundEffect.none) {
      return child;
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color patternColor = context.colorScheme.onSurface.withValues(
      alpha: isDark ? 0.055 : 0.06,
    );

    return CustomPaint(
      painter: _RetroPatternPainter(effect: effect, color: patternColor),
      child: child,
    );
  }
}

class _RetroPatternPainter extends CustomPainter {
  final MemoirBackgroundEffect effect;
  final Color color;

  const _RetroPatternPainter({required this.effect, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint =
        Paint()
          ..color = color
          ..strokeWidth = 1;

    switch (effect) {
      case MemoirBackgroundEffect.none:
        return;
      case MemoirBackgroundEffect.dots:
        const double step = 20;
        for (double x = 10; x < size.width; x += step) {
          for (double y = 10; y < size.height; y += step) {
            canvas.drawCircle(Offset(x, y), 1.0, paint);
          }
        }
      case MemoirBackgroundEffect.grid:
        const double step = 28;
        for (double x = 0; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        }
        for (double y = 0; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case MemoirBackgroundEffect.scanlines:
        const double step = 6;
        for (double y = 0; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _RetroPatternPainter oldDelegate) {
    return oldDelegate.effect != effect || oldDelegate.color != color;
  }
}

/// Displays Memoir's single unified rotary-dial logo cleanly framed.
class MemoirLogoMark extends StatelessWidget {
  final double size;
  final bool withHero;

  const MemoirLogoMark({super.key, this.size = 40, this.withHero = false});

  @override
  Widget build(BuildContext context) {
    final Widget image = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.22),
        border: Border.all(color: context.colorScheme.outlineVariant, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(Assets.logo, fit: BoxFit.cover),
    );

    if (!withHero) return image;
    return Hero(tag: 'Logo', child: image);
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
