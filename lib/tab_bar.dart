import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'i18n.dart';
import 'theme.dart';
import 'widgets.dart';

/// The inside of the glass tab bar, with the iOS touch feel: the pill swells on
/// touch, follows a sliding finger, and springs to the tab it is let go on.
class TabBarTouch extends StatefulWidget {
  const TabBarTouch({super.key, required this.tabs, required this.tab, required this.onChanged});
  final List<(IconData, IconData, String)> tabs;
  final int tab;
  final ValueChanged<int> onChanged;
  @override
  State<TabBarTouch> createState() => _TabBarTouchState();
}

class _TabBarTouchState extends State<TabBarTouch> with TickerProviderStateMixin {
  static final _slide = SpringDescription.withDurationAndBounce(duration: const Duration(milliseconds: 380), bounce: 0.18);
  static final _swell = SpringDescription.withDurationAndBounce(duration: const Duration(milliseconds: 260), bounce: 0.3);

  /// Where the pill is, in tabs (0 = first). A spring, so it can be caught mid-way.
  late final _pos = AnimationController.unbounded(vsync: this, value: widget.tab.toDouble());

  /// 0 = at rest, 1 = held.
  late final _press = AnimationController.unbounded(vsync: this, value: 0);

  /// The highlighted tab; while sliding, the one under the pill.
  late int _lit = widget.tab;
  late int _target = widget.tab;
  bool _dragging = false;

  int get _last => widget.tabs.length - 1;
  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void didUpdateWidget(TabBarTouch old) {
    super.didUpdateWidget(old);
    // Changed from elsewhere (e.g. "See all"). Our own changes are already moving.
    if (widget.tab != old.tab && widget.tab != _target && !_dragging) _moveTo(widget.tab);
  }

  @override
  void dispose() {
    _pos.dispose();
    _press.dispose();
    super.dispose();
  }

  void _moveTo(int i, [double? velocity]) {
    _target = _lit = i;
    if (_still) {
      _pos.value = i.toDouble();
    } else {
      _pos.animateWith(SpringSimulation(_slide, _pos.value, i.toDouble(), velocity ?? _pos.velocity));
    }
  }

  void _hold(bool on) {
    if (_still) return;
    _press.animateWith(SpringSimulation(_swell, _press.value, on ? 1 : 0, _press.velocity));
  }

  void _select(int i, [double? velocity]) {
    if (i != _lit) HapticFeedback.selectionClick();
    setState(() => _moveTo(i, velocity));
    widget.onChanged(i);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth / widget.tabs.length;
      int at(double x) => (x / w).floor().clamp(0, _last);

      void endDrag([double velocity = 0]) {
        if (!_dragging) return;
        _dragging = false;
        _hold(false);
        final v = velocity / w; // px/s to tabs/s
        // A flick carries the pill on a little before it picks a tab.
        _select((_pos.value + v * 0.12).round().clamp(0, _last), v.clamp(-12.0, 12.0));
      }

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (_) => _hold(true),
        onTapCancel: () {
          if (!_dragging) _hold(false);
        },
        onTapUp: (d) {
          _hold(false);
          _select(at(d.localPosition.dx));
        },
        onHorizontalDragStart: (_) {
          _dragging = true;
          _pos.stop();
          _hold(true);
        },
        onHorizontalDragUpdate: (d) {
          // Past the ends the pill resists, like iOS.
          final outside = _pos.value < 0 || _pos.value > _last;
          _pos.value = (_pos.value + d.delta.dx / w * (outside ? 0.2 : 1)).clamp(-0.08, _last + 0.08);
          final i = _pos.value.round().clamp(0, _last);
          if (i != _lit) {
            HapticFeedback.selectionClick();
            setState(() => _lit = i);
          }
        },
        onHorizontalDragEnd: (d) => endDrag(d.velocity.pixelsPerSecond.dx),
        onHorizontalDragCancel: endDrag,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: w,
              child: AnimatedBuilder(
                animation: Listenable.merge([_pos, _press]),
                builder: (context, pill) {
                  // Fast pills stretch along the way they move.
                  final stretch = _pos.isAnimating ? (_pos.velocity.abs() * 0.012).clamp(0.0, 0.12) : 0.0;
                  final swell = 1 + 0.06 * _press.value;
                  return Transform.translate(
                    offset: Offset(_pos.value * w, 0),
                    child: Transform.scale(scaleX: swell + stretch, scaleY: swell - stretch * 0.5, child: pill),
                  );
                },
                // White glass with a liquid-glass rim: bright where light hits the top,
                // tinted at the bottom, and a thin shine inside.
                child: const RepaintBoundary(child: CustomPaint(painter: _GlassPill())),
              ),
            ),
            // Like Telegram: each icon lights up as the pill passes over it, not all at once.
            AnimatedBuilder(
              animation: _pos,
              builder: (context, _) => Row(
                children: [
                  for (var i = 0; i < widget.tabs.length; i++)
                    Expanded(
                      child: _TabButton(
                        tab: widget.tabs[i],
                        selected: i == _lit,
                        light: (1 - (_pos.value - i).abs()).clamp(0.0, 1.0),
                        onTap: () => _select(i),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.tab, required this.selected, required this.light, required this.onTap});
  final (IconData, IconData, String) tab;
  final bool selected;

  /// How much of the pill is over this tab, 0–1. Colour and size follow it smoothly.
  final double light;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final photo = tab.$3 == 'Profile' && st.me != null && (st.photo != null || st.googlePhotoUrl != null);
    return Semantics(
      button: true,
      selected: selected,
      label: t(tab.$3),
      onTap: onTap,
      child: ExcludeSemantics(
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Transform.scale(
                scale: 1 + 0.1 * Curves.easeOut.transform(light),
                // Profile shows the person's photo once they have one.
                // Same height for the photo and the icons, so every label lines up.
                child: SizedBox(
                  height: 26,
                  child: Center(
                    child: photo
                        ? MyAvatar(size: 24, border: 1.5 + 0.5 * light, borderColor: Color.lerp(XC.ink2, kSky, light)!)
                        : Icon(light > 0.5 ? tab.$2 : tab.$1, size: 23, color: Color.lerp(XC.ink2, kSky, light)),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                t(tab.$3),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.lerp(FontWeight.w500, FontWeight.w600, light),
                  color: Color.lerp(XC.ink2, kSky, light),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The selected-tab pill: tinted glass fill, a rim that catches the light at the top,
/// an inner shine, and a soft blue glow under it.
class _GlassPill extends CustomPainter {
  const _GlassPill();

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2));
    final rect = Offset.zero & size;

    // Glow under the glass.
    canvas.drawRRect(
      r.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0xFF0F172A).withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // White glass body.
    canvas.drawRRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xF7F7FAFD)],
        ).createShader(rect),
    );

    // Inner shine across the top half.
    canvas.save();
    canvas.clipRRect(r);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(3, 2, size.width - 6, size.height * 0.48), Radius.circular(size.height / 2)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.75), Colors.white.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height * 0.5)),
    );
    canvas.restore();

    // Rim: white where the light hits (top), light grey toward the bottom, white glint at the bottom edge.
    canvas.drawRRect(
      r.deflate(0.75),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, const Color(0xFFE2E8F0), Colors.white.withValues(alpha: 0.9)],
          stops: const [0, 0.65, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlassPill old) => false;
}
