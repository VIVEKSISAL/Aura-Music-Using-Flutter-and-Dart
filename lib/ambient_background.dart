import 'package:material_ui/material_ui.dart';

import 'mood_theme.dart';

class AmbientBackground extends StatelessWidget {
  const AmbientBackground({
    required this.mood,
    required this.screenIndex,
    super.key,
  });

  final MoodTheme mood;
  final int screenIndex;

  String get _asset => switch (screenIndex) {
    0 => 'assets/backgrounds/listen.png',
    1 => 'assets/backgrounds/library.png',
    _ => 'assets/backgrounds/saved.png',
  };

  @override
  Widget build(BuildContext context) {
    final pixelWidth =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .ceil();
    final cacheWidth = pixelWidth.clamp(1, 768).toInt();

    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 900),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.012),
                end: Offset.zero,
              ).animate(animation),
              child: ScaleTransition(
                scale: Tween<double>(begin: 1.045, end: 1).animate(animation),
                child: child,
              ),
            ),
          ),
          child: RepaintBoundary(
            key: ValueKey(_asset),
            child: SizedBox.expand(
              child: Image.asset(
                _asset,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                cacheWidth: cacheWidth,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.48, 1],
                colors: [
                  Color(0x70060A12),
                  Color(0x85070A12),
                  Color(0xD9090A10),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 850),
            curve: Curves.easeInOutCubic,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  mood.primary.withValues(alpha: 0.12),
                  Colors.transparent,
                  mood.secondary.withValues(alpha: 0.07),
                ],
                stops: const [0, 0.58, 1],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
