import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import 'content_screens.dart';
import 'feed_screens.dart';
import 'kundali_screens.dart';
import 'media_screens.dart';

void _open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

/// Horizontal row of big, colourful entry points on the home tab.
class ExploreStrip extends StatelessWidget {
  const ExploreStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        'Live Darshan',
        'Aartis & pujas live',
        Icons.live_tv_rounded,
        AppColors.templeGradient,
        () => _open(context, const LiveDarshanScreen()),
      ),
      (
        'Bhakti Library',
        'Bhajans, aartis, chants',
        Icons.library_music_rounded,
        AppColors.saffronGradient,
        () => _open(context, const BhaktiLibraryScreen()),
      ),
      (
        'Kundali',
        'Your birth chart',
        Icons.brightness_7_rounded,
        AppColors.cosmicGradient,
        () => _open(context, const KundaliScreen()),
      ),
      (
        'Scriptures',
        'Gita, Vedas & more',
        Icons.menu_book_rounded,
        const LinearGradient(
          colors: [Color(0xFFD99A2B), Color(0xFF9A5B12)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        () => _open(context, const ScripturesScreen()),
      ),
      (
        'Spiritual Feed',
        'From our priests',
        Icons.forum_rounded,
        const LinearGradient(
          colors: [Color(0xFF14B8A6), Color(0xFF0E7C77)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        () => _open(context, const FeedScreen()),
      ),
    ];
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final (title, sub, icon, gradient, onTap) = items[i];
          return Pressable(
            onTap: onTap,
            child: Container(
              width: 150,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: gradient.colors.last.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    right: -18,
                    bottom: -18,
                    child: Icon(
                      icon,
                      size: 84,
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: Colors.white, size: 26),
                      const Spacer(),
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ).enter(index: i);
        },
      ),
    );
  }
}

/// A banner that appears on the home tab only while a darshan is live.
class LiveNowBanner extends ConsumerWidget {
  const LiveNowBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = (ref.watch(liveStreamsProvider).value ?? const [])
        .where((s) => s.isLive)
        .toList();
    if (live.isEmpty) return const SizedBox.shrink();
    final s = live.first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Pressable(
        onTap: () => _open(context, const LiveDarshanScreen()),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: AppColors.templeGradient,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: AppColors.sindoor,
                      shape: BoxShape.circle,
                    ),
                  )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scaleXY(begin: 0.7, end: 1.3, duration: 700.ms),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      live.length == 1
                          ? 'Live now'
                          : '${live.length} darshans live now',
                      style: const TextStyle(
                        color: AppColors.gold,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      s.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.play_circle_fill_rounded, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kundali entry cards for the astrology tab.
class KundaliPromo extends StatelessWidget {
  const KundaliPromo({super.key});

  @override
  Widget build(BuildContext context) {
    Widget card(
      String title,
      String sub,
      IconData icon,
      Color color,
      int tab,
    ) => Expanded(
      child: SoftCard(
        shadowTint: color,
        onTap: () => _open(context, KundaliScreen(initialTab: tab)),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBubble(icon: icon, color: color, size: 42),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          card(
            'Janma Kundali',
            'Lagna, Rashi, Nakshatra & grahas',
            Icons.brightness_7_rounded,
            AppColors.indigo,
            0,
          ),
          const SizedBox(width: 12),
          card(
            'Kundali Milan',
            'Guna matching for marriage',
            Icons.favorite_rounded,
            AppColors.lotus,
            1,
          ),
        ],
      ),
    );
  }
}
