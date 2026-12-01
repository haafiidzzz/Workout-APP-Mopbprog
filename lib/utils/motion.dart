import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;

/// Shared motion tokens and small animation widgets so every screen moves
/// with the same rhythm.
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 320);
  static const Duration slow = Duration(milliseconds: 480);

  /// Delay between items in a staggered entrance.
  static const Duration stagger = Duration(milliseconds: 55);

  /// Items after this index enter together so long lists do not lag.
  static const int maxStaggerIndex = 8;

  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve standard = Curves.easeInOutCubic;
  static const Curve bounce = Curves.easeOutBack;

  /// True when the platform asks to reduce motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration staggerDelay(int index) =>
      stagger * index.clamp(0, maxStaggerIndex);

  /// Page transitions used by every [MaterialPageRoute] in the app.
  static const PageTransitionsTheme pageTransitionsTheme = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
    },
  );

  /// Fade-through transition for [AnimatedSwitcher]: the incoming child fades
  /// and scales up slightly while the outgoing child fades away.
  static Widget fadeThrough(Widget child, Animation<double> animation) {
    final curved = CurvedAnimation(parent: animation, curve: enter);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.985, end: 1).animate(curved),
        child: child,
      ),
    );
  }

  /// Stacks switcher children at the top so content does not jump while
  /// two states overlap.
  static Widget topLayout(Widget? current, List<Widget> previous) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [...previous, if (current != null) current],
    );
  }

  /// Wraps [children] so they fade and slide in one after another.
  static List<Widget> staggered(
    List<Widget> children, {
    Duration initialDelay = Duration.zero,
    double offsetY = 18,
  }) {
    return [
      for (var i = 0; i < children.length; i++)
        FadeSlideIn(
          delay: initialDelay + staggerDelay(i),
          offsetY: offsetY,
          child: children[i],
        ),
    ];
  }
}

/// Fades and slides [child] into place once, when it is first built.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = AppMotion.slow,
    this.offsetY = 18,
    this.offsetX = 0,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;
  final double offsetX;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  // The delay is part of the controller's timeline (instead of a Timer) so the
  // animation is frame-driven and nothing is left pending after dispose.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.delay + widget.duration,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      widget.delay.inMicroseconds /
          (widget.delay + widget.duration).inMicroseconds,
      1,
      curve: AppMotion.enter,
    ),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) {
        final t = _curve.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(widget.offsetX * (1 - t), widget.offsetY * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Shrinks [child] slightly while a pointer is down, giving tactile feedback
/// without taking over taps from buttons inside it.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.scale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final double scale;
  final bool enabled;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1,
        duration: _pressed ? AppMotion.fast : AppMotion.medium,
        curve: _pressed ? Curves.easeOut : AppMotion.bounce,
        child: widget.child,
      ),
    );
  }
}

/// Counts smoothly from the previous value to [value].
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({
    super.key,
    required this.value,
    this.style,
    this.format,
    this.duration = AppMotion.slow,
    this.textAlign,
  });

  final num value;
  final TextStyle? style;
  final String Function(int value)? format;
  final Duration duration;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: AppMotion.reduced(context) ? Duration.zero : duration,
      curve: AppMotion.enter,
      builder: (context, animated, _) {
        final rounded = animated.round();
        return Text(
          format?.call(rounded) ?? '$rounded',
          style: style,
          textAlign: textAlign,
        );
      },
    );
  }
}

/// Pops the new value in whenever [value] changes, for live counters.
class PopSwitcher extends StatelessWidget {
  const PopSwitcher({
    super.key,
    required this.value,
    required this.child,
    this.duration = AppMotion.medium,
  });

  final Object value;
  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.reduced(context) ? Duration.zero : duration,
      switchInCurve: AppMotion.bounce,
      switchOutCurve: AppMotion.exit,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.7, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey<Object>(value), child: child),
    );
  }
}
