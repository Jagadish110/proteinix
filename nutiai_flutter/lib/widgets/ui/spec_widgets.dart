import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';

/// The small shared parts of the Proteinix redesign: tags, chips, icon tiles,
/// hero / nudge cards, bars and the dashed empty state. Every screen builds
/// from these so the look stays one system.

// ── Tags ────────────────────────────────────────────────────────────────────

enum TagKind { pro, free, warning }

/// 24 high pill, 12 bold. Pro: amber tint + amber ink. Free: mint tint + deep
/// green. Warning: rose tint + rose.
class SpecTag extends StatelessWidget {
  const SpecTag(this.label, {super.key, this.kind = TagKind.pro});

  const SpecTag.pro({super.key, this.label = 'Pro'}) : kind = TagKind.pro;
  const SpecTag.free({super.key, this.label = 'Free'}) : kind = TagKind.free;
  const SpecTag.warning(this.label, {super.key}) : kind = TagKind.warning;

  final String label;
  final TagKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      TagKind.pro => (AppColors.amberTint, AppColors.amberInk),
      TagKind.free => (AppColors.mintTint, AppColors.deepGreen),
      TagKind.warning => (AppColors.roseTint, AppColors.rose),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: AppRadius.pill),
      child: Text(
        label,
        style: AppText.bodySm(color: fg).copyWith(
          fontSize: 12,
          height: 1,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ── Chips ───────────────────────────────────────────────────────────────────

/// 44 high, 16 side padding, white, 600 weight. Selected: ink fill, white bold
/// text. [outlined] is the secondary-choice variant.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
    this.outlined = false,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: selected ? AppColors.ink : AppColors.card,
            borderRadius: AppRadius.pill,
            border: outlined && !selected
                ? Border.all(color: AppColors.lineStrong, width: 1.5)
                : null,
            boxShadow: selected || outlined ? null : AppColors.cardShadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: AppText.bodyBold(color: fg).copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Icon tile ───────────────────────────────────────────────────────────────

enum TileTone { green, amber, blue, violet, rose, ink }

/// 44 x 44, radius 14, tinted fill with a matching dark icon.
class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    super.key,
    this.tone = TileTone.green,
    this.size = 44,
  });

  final IconData icon;
  final TileTone tone;
  final double size;

  static (Color bg, Color fg) colors(TileTone tone) => switch (tone) {
        TileTone.green => (AppColors.mintTint, AppColors.deepGreen),
        TileTone.amber => (AppColors.amberTint, AppColors.amberInk),
        TileTone.blue => (AppColors.waterTint, AppColors.waterBlue),
        TileTone.violet => (AppColors.sleepTint, AppColors.sleepViolet),
        TileTone.rose => (AppColors.roseTint, AppColors.rose),
        TileTone.ink => (AppColors.ink, Colors.white),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = colors(tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 14 / 44),
      ),
      child: Icon(icon, size: size * 0.5, color: fg),
    );
  }
}

// ── Cards ───────────────────────────────────────────────────────────────────

/// Deep green, white text, radius 28, padding 20. One per screen at most.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.child,
    this.color = AppColors.deepGreen,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(color: color, borderRadius: AppRadius.heroR),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: child,
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, borderRadius: AppRadius.heroR, child: card),
    );
  }
}

/// Ink, white text, amber label, radius 28, padding 22. Coach only.
class NudgeCard extends StatelessWidget {
  const NudgeCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: AppRadius.heroR,
        ),
        child: child,
      );
}

/// Dashed 1.5 px outline card with one line saying what to do.
class DashedEmptyCard extends StatelessWidget {
  const DashedEmptyCard({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter:
          _DashedRRect(color: AppColors.lineStrong, radius: AppRadius.card),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message,
                  textAlign: TextAlign.center,
                  style: AppText.body(color: AppColors.mutedInk)),
              if (actionLabel != null) ...[
                const SizedBox(height: 4),
                TextLink(actionLabel!, onTap: onAction),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  _DashedRRect({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(radius),
      ));
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 7), paint);
        d += 12;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) =>
      old.color != color || old.radius != radius;
}

// ── Text link ───────────────────────────────────────────────────────────────

/// 14 bold deep green with a 44 high tap area.
class TextLink extends StatelessWidget {
  const TextLink(this.label, {super.key, this.onTap, this.color});

  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: AppText.bodyBold(color: color ?? AppColors.deepGreen),
            ),
          ),
        ),
      );
}

// ── Progress bar ────────────────────────────────────────────────────────────

/// 6 high round bar. [track] / [fill] default to the white-card pair; pass the
/// hero pair (greenMid / mint) inside a hero card.
class SpecBar extends StatelessWidget {
  const SpecBar({
    super.key,
    required this.value,
    this.fill = AppColors.deepGreen,
    this.track = AppColors.track,
    this.height = 6,
  });

  final double value;
  final Color fill;
  final Color track;
  final double height;

  const SpecBar.onHero({super.key, required this.value, this.height = 6})
      : fill = AppColors.mint,
        track = AppColors.greenMid;

  @override
  Widget build(BuildContext context) {
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: AppRadius.pill,
      child: SizedBox(
        height: height,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: v),
          duration: const Duration(milliseconds: 300),
          builder: (_, t, __) => LinearProgressIndicator(
            value: t,
            minHeight: height,
            backgroundColor: track,
            valueColor: AlwaysStoppedAnimation(fill),
          ),
        ),
      ),
    );
  }
}

// ── Toggle row helper ───────────────────────────────────────────────────────

/// Caption-styled group title ("11 px captions") for list screens.
class GroupCaption extends StatelessWidget {
  const GroupCaption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Text(text.toUpperCase(), style: AppText.labelCaps()),
      );
}

/// White row card, 64 high: icon tile, title, optional subtitle, chevron.
class SpecRow extends StatelessWidget {
  const SpecRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tone = TileTone.green,
    this.trailing,
    this.onTap,
    this.titleColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final TileTone tone;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.cardR,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: AppRadius.cardR,
            boxShadow: AppColors.cardShadow,
          ),
          child: Row(
            children: [
              IconTile(icon, tone: tone),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.bodyBold(color: titleColor)),
                    if (subtitle != null)
                      Text(subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.bodySm(color: AppColors.mutedInk)),
                  ],
                ),
              ),
              if (trailing != null)
                trailing!
              else if (onTap != null)
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.mutedInk, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
