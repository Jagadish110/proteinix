import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import 'proteinix_icon.dart';

/// What the capture button's long-press fan offers, left to right.
enum CaptureAction { search, describe, voice, scan }

class NavDestination {
  const NavDestination({required this.icon, required this.label});
  final IconData icon;
  final String label;
}

/// Detached floating navigation bar: a dark ink pill over the light ground.
///
/// Icons only, with each destination's label kept as its tooltip and
/// accessibility label. A mint pill slides behind the active tab, and the
/// capture action is the amber button in the middle slot — the brightest
/// thing on the bar, because scanning a plate is the app's main action.
///
/// Deliberately no BackdropFilter: a blur sitting over scrolling content has to
/// re-read the backdrop every frame, which is the main source of scroll jank on
/// mid-range hardware. A near-opaque fill costs nothing and reads the same.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.destinations,
    required this.currentIndex,
    required this.onSelect,
    required this.captureIndex,
    required this.onCapture,
    this.captureIcon = Icons.photo_camera_rounded,
    this.onQuickAction,
  });

  final List<NavDestination> destinations;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  /// Position in [destinations] occupied by the capture button.
  final int captureIndex;
  final VoidCallback onCapture;
  final IconData captureIcon;

  /// Called when the user holds the capture button, slides onto one of the
  /// fanned-out options and lets go.
  final ValueChanged<CaptureAction>? onQuickAction;

  static const double _barHeight = 68;

  /// The bar's own palette. It is the one dark surface in a light app, so it
  /// carries its own foreground colours rather than the theme's.
  static const Color _barColor = AppColors.inverseSurface;
  static const Color _idle = Color(0xFFC9D6CF);
  static const Color _activeFill = AppColors.primaryFixedDim;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      child: RepaintBoundary(
        child: Container(
          height: _barHeight,
          decoration: BoxDecoration(
            color: _barColor,
            borderRadius: AppRadius.pill,
            boxShadow: const [
              BoxShadow(
                  color: Color(0x2610201A),
                  blurRadius: 24,
                  offset: Offset(0, 8)),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slot = constraints.maxWidth / destinations.length;
              const insetX = 4.0;
              const insetY = 8.0;

              return Stack(
                children: [
                  // Sliding highlight — matches the app's card curve language
                  // (32px on full-size cards, scaled down for this bar's height)
                  // rather than a tight, near-square corner.
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    left: slot * currentIndex + insetX,
                    top: insetY,
                    bottom: insetY,
                    width: slot - insetX * 2,
                    // Hidden behind the capture slot, which has its own fill.
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: currentIndex == captureIndex ? 0 : 1,
                      child: Container(
                        decoration: BoxDecoration(
                          color: _activeFill,
                          borderRadius: AppRadius.pill,
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: List.generate(destinations.length, (i) {
                      if (i == captureIndex) {
                        return Expanded(
                          child: _CaptureButton(
                            icon: captureIcon,
                            onTap: onCapture,
                            onQuickAction: onQuickAction,
                          ),
                        );
                      }
                      return Expanded(
                        child: _NavItem(
                          destination: destinations[i],
                          active: currentIndex == i,
                          onTap: () => onSelect(i),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.active,
    required this.onTap,
  });

  final NavDestination destination;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: destination.label,
      excludeSemantics: true,
      child: Tooltip(
        message: destination.label,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.pill,
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: active ? 1 : 0),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              builder: (context, t, child) => Transform.scale(
                scale: 1 + 0.08 * t,
                child: child,
              ),
              child: Icon(
                destination.icon,
                size: 23,
                color: active ? AppColors.inverseSurface : FloatingNavBar._idle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Middle-slot capture action — the amber pill in the centre of the bar.
///
/// A tap opens the scanner. Hold it and four options fan out above it like a
/// game controller: slide onto one and let go to pick it, or let go anywhere
/// else to cancel.
class _CaptureButton extends StatefulWidget {
  const _CaptureButton({
    required this.icon,
    required this.onTap,
    this.onQuickAction,
  });

  final IconData icon;
  final VoidCallback onTap;
  final ValueChanged<CaptureAction>? onQuickAction;

  @override
  State<_CaptureButton> createState() => _CaptureButtonState();
}

class _CaptureButtonState extends State<_CaptureButton> {
  static const _radius = 100.0;
  static const _bubble = 54.0;
  static const _hitRadius = 42.0;

  /// Offsets from the button's centre, on an arc above it.
  static const _spots = <CaptureAction, Offset>{
    CaptureAction.search: Offset(-92, -46),
    CaptureAction.describe: Offset(-47, -88),
    CaptureAction.voice: Offset(47, -88),
    CaptureAction.scan: Offset(92, -46),
  };

  static const _labels = <CaptureAction, String>{
    CaptureAction.search: 'Search',
    CaptureAction.describe: 'Type',
    CaptureAction.voice: 'Voice',
    CaptureAction.scan: 'Scan',
  };

  static const _glyphs = <CaptureAction, ProteinixGlyph>{
    CaptureAction.search: ProteinixGlyph.search,
    CaptureAction.describe: ProteinixGlyph.describe,
    CaptureAction.voice: ProteinixGlyph.mic,
    CaptureAction.scan: ProteinixGlyph.plate,
  };

  final _buttonKey = GlobalKey();
  final _hover = ValueNotifier<CaptureAction?>(null);
  OverlayEntry? _overlay;
  Offset _center = Offset.zero;
  bool _down = false;

  @override
  void dispose() {
    _close();
    _hover.dispose();
    super.dispose();
  }

  void _open() {
    final box = _buttonKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (box == null || overlay == null || widget.onQuickAction == null) return;
    _center = box.localToGlobal(box.size.center(Offset.zero));
    HapticFeedback.mediumImpact();
    _hover.value = null;
    _overlay = OverlayEntry(builder: _buildFan);
    overlay.insert(_overlay!);
  }

  void _close() {
    _overlay?.remove();
    _overlay = null;
  }

  void _track(Offset pointer) {
    CaptureAction? hit;
    var best = _hitRadius;
    for (final e in _spots.entries) {
      final d = (pointer - (_center + e.value)).distance;
      if (d < best) {
        best = d;
        hit = e.key;
      }
    }
    if (hit != _hover.value) {
      if (hit != null) HapticFeedback.selectionClick();
      _hover.value = hit;
    }
  }

  void _release() {
    final picked = _hover.value;
    _close();
    setState(() => _down = false);
    if (picked != null) widget.onQuickAction?.call(picked);
  }

  Widget _buildFan(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 190),
        curve: Curves.easeOutBack,
        builder: (context, t, _) => ValueListenableBuilder<CaptureAction?>(
          valueListenable: _hover,
          builder: (context, hover, _) {
            final fade = t.clamp(0.0, 1.0);
            return Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                      color: Color.fromRGBO(16, 32, 26, 0.55 * fade)),
                ),
                for (final e in _spots.entries)
                  Positioned(
                    left: _center.dx + e.value.dx * t - _bubble / 2,
                    top: _center.dy + e.value.dy * t - _bubble / 2,
                    child: Opacity(
                      opacity: fade,
                      child: AnimatedScale(
                        scale: hover == e.key ? 1.28 : 1,
                        duration: const Duration(milliseconds: 120),
                        child: Container(
                          width: _bubble,
                          height: _bubble,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: hover == e.key
                                ? AppColors.secondaryContainer
                                : AppColors.inverseSurface,
                            border: Border.all(
                              color: hover == e.key
                                  ? AppColors.secondaryContainer
                                  : const Color(0x33FFFFFF),
                            ),
                            boxShadow: const [
                              BoxShadow(
                                  color: Color(0x40000000),
                                  blurRadius: 14,
                                  offset: Offset(0, 4)),
                            ],
                          ),
                          child: Center(
                            child: ProteinixIcon(
                              _glyphs[e.key]!,
                              size: 26,
                              color: hover == e.key
                                  ? AppColors.inverseSurface
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: _center.dy - _radius - 86,
                  child: Opacity(
                    opacity: fade,
                    child: Center(
                      child: DefaultTextStyle(
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.none,
                        ),
                        child: Text(hover == null
                            ? 'Slide to choose'
                            : _labels[hover]!),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Scan a meal',
      hint: 'Hold for voice, type, scan or search',
      excludeSemantics: true,
      child: Center(
        child: GestureDetector(
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.onTap,
          onLongPressStart: (d) {
            _open();
            _track(d.globalPosition);
          },
          onLongPressMoveUpdate: (d) => _track(d.globalPosition),
          onLongPressEnd: (_) => _release(),
          onLongPressCancel: () {
            _close();
            setState(() => _down = false);
          },
          behavior: HitTestBehavior.opaque,
          child: AnimatedScale(
            scale: _down ? 0.92 : 1,
            duration: const Duration(milliseconds: 130),
            child: Container(
              key: _buttonKey,
              width: 60,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.secondaryContainer,
                borderRadius: AppRadius.pill,
              ),
              child:
                  Icon(widget.icon, color: AppColors.inverseSurface, size: 24),
            ),
          ),
        ),
      ),
    );
  }
}
