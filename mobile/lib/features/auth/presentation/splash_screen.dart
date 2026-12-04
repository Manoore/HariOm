import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/temple_loader.dart';

/// How long the opening screen stays up at least, so the welcome isn't a
/// flash. Tests override this to [Duration.zero].
final splashMinDurationProvider = Provider<Duration>(
  (_) => const Duration(milliseconds: 4000),
);

/// Becomes `true` once the splash has been shown for its minimum time.
final splashDoneProvider = NotifierProvider<SplashDone, bool>(SplashDone.new);

class SplashDone extends Notifier<bool> {
  Timer? _timer;

  @override
  bool build() {
    final min = ref.watch(splashMinDurationProvider);
    if (min == Duration.zero) return true;
    _timer = Timer(min, () => state = true);
    ref.onDispose(() => _timer?.cancel());
    return false;
  }
}

/// Opening screen: a temple doorway at dusk. A marigold toran hangs at the
/// top, a mandala turns behind a lit diya, and a shloka fades in while the
/// app gets ready.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const _lines = [
    ('ॐ गं गणपतये नमः', 'Om Gam Ganapataye Namah'),
    ('सर्वे भवन्तु सुखिनः', 'May all beings be happy'),
    ('असतो मा सद्गमय', 'Lead me from untruth to truth'),
  ];
  int _line = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 1350), (_) {
      if (mounted) setState(() => _line = (_line + 1) % _lines.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (sanskrit, meaning) = _lines[_line];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.maroonDark,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.1),
              radius: 1.1,
              colors: [
                Color(0xFF9C2A1A),
                AppColors.maroon,
                AppColors.maroonDark,
              ],
              stops: [0, 0.45, 1],
            ),
          ),
          child: Stack(
            children: [
              // Toran across the top, dropping in.
              Positioned(
                left: 0,
                right: 0,
                top: MediaQuery.paddingOf(context).top - 6,
                child: const Toran(height: 74, swags: 4)
                    .animate()
                    .slideY(
                      begin: -0.6,
                      end: 0,
                      duration: 900.ms,
                      curve: Curves.easeOutBack,
                    )
                    .fadeIn(duration: 500.ms),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 280,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Mandala(size: 280, opacity: 0.32)
                              .animate()
                              .fadeIn(duration: 1200.ms)
                              .scaleXY(begin: 0.85, end: 1, duration: 1400.ms),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                    'ॐ',
                                    style: TextStyle(
                                      fontSize: 64,
                                      height: 1,
                                      color: AppColors.gold,
                                      shadows: [
                                        Shadow(
                                          color: AppColors.saffron.withValues(
                                            alpha: 0.9,
                                          ),
                                          blurRadius: 28,
                                        ),
                                      ],
                                    ),
                                  )
                                  .animate(
                                    onPlay: (c) => c.repeat(reverse: true),
                                  )
                                  .scaleXY(
                                    begin: 0.94,
                                    end: 1.04,
                                    duration: 1600.ms,
                                    curve: Curves.easeInOut,
                                  ),
                              const SizedBox(height: 6),
                              const Diya(size: 78).animate().fadeIn(
                                delay: 300.ms,
                                duration: 600.ms,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Divine App',
                      style: AppTheme.brandTitle.copyWith(
                        fontSize: 32,
                        color: Colors.white,
                        letterSpacing: 1.2,
                      ),
                    ).animate().fadeIn(delay: 400.ms, duration: 700.ms),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 52,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 600),
                        child: Column(
                          key: ValueKey(_line),
                          children: [
                            Text(
                              sanskrit,
                              style: const TextStyle(
                                color: AppColors.gold,
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              meaning,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 13,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // A thin golden thread that fills while we load.
              Positioned(
                left: 64,
                right: 64,
                bottom: MediaQuery.paddingOf(context).bottom + 40,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    height: 3,
                    color: Colors.white.withValues(alpha: 0.12),
                    alignment: Alignment.centerLeft,
                    child:
                        FractionallySizedBox(
                          widthFactor: 1,
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: AppColors.goldGradient,
                            ),
                          ),
                        ).animate().scaleX(
                          begin: 0,
                          end: 1,
                          alignment: Alignment.centerLeft,
                          duration: 3800.ms,
                          curve: Curves.easeInOutCubic,
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
