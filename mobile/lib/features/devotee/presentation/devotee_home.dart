import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../shared/models.dart';
import '../../auth/application/auth_controller.dart';
import '../../common/presentation/role_shell.dart';
import '../application/devotee_providers.dart';
import '../data/devotee_repository.dart';
import 'classes_screen.dart';
import 'consultation_flow.dart';
import 'content_screens.dart';
import 'explore_widgets.dart';
import 'feed_screens.dart';
import 'kundali_screens.dart';
import 'media_screens.dart';
import 'product_detail_screen.dart';

/// Devotee app (`frontend/src/pages/dashboards/DevoteeDashboard.js`).
class DevoteeHome extends ConsumerWidget {
  const DevoteeHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RoleShell(
      title: context.tr('common.appName', 'Divine App'),
      extraActions: [
        HeaderAction(
          tooltip: context.tr('store.cart', 'Cart'),
          icon: Icons.shopping_bag_outlined,
          onTap: () => context.push('/devotee/cart'),
        ),
      ],
      tabs: [
        ShellTab(
          label: context.tr('nav.home', 'Home'),
          icon: Icons.home_outlined,
          selectedIcon: Icons.home_rounded,
          builder: (_) => const _HomeTab(),
        ),
        ShellTab(
          label: context.tr('nav.priests', 'Priests'),
          icon: Icons.temple_hindu_outlined,
          selectedIcon: Icons.temple_hindu,
          builder: (_) => const PriestsTab(),
        ),
        ShellTab(
          label: context.tr('nav.astrology', 'Astrology'),
          icon: Icons.auto_awesome_outlined,
          selectedIcon: Icons.auto_awesome,
          builder: (_) => const _AstrologyTab(),
        ),
        ShellTab(
          label: context.tr('nav.store', 'Store'),
          icon: Icons.storefront_outlined,
          selectedIcon: Icons.storefront_rounded,
          builder: (_) => const _StoreTab(),
        ),
        ShellTab(
          label: context.tr('sidebar.more', 'More'),
          icon: Icons.grid_view_outlined,
          selectedIcon: Icons.grid_view_rounded,
          builder: (_) => const _MoreTab(),
        ),
      ],
    );
  }
}

void _open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

// ------------------------------------------------------------------ Home

class _HomeTab extends ConsumerWidget {
  const _HomeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final panchang = ref.watch(panchangProvider);
    final festivals = ref.watch(festivalsProvider);
    final firstName = (user?.name ?? '').trim().split(' ').first;

    final actions = [
      (
        Icons.event_available_rounded,
        context.tr('nav.bookings', 'My Bookings'),
        AppColors.saffron,
        () => context.push('/devotee/bookings'),
      ),
      (
        Icons.school_rounded,
        context.tr('nav.classes', 'Vedic Classes'),
        AppColors.indigo,
        () => _open(context, const ClassesScreen()),
      ),
      (
        Icons.account_balance_wallet_rounded,
        context.tr('nav.wallet', 'Wallet'),
        AppColors.peacock,
        () => context.push('/devotee/wallet'),
      ),
      (
        Icons.temple_hindu_rounded,
        context.tr('nav.temples', 'Temples'),
        AppColors.lotus,
        () => _open(context, const TemplesScreen()),
      ),
    ];

    return RefreshableList(
      onRefresh: () async {
        ref.invalidate(panchangProvider);
        ref.invalidate(festivalsProvider);
        ref.invalidate(horoscopeProvider);
        ref.invalidate(liveStreamsProvider);
      },
      children: [
        GreetingBanner(
          title:
              '${context.tr('dashboard.namaste', 'Namaste')}'
              '${firstName.isEmpty ? '' : ', $firstName'} 🙏',
          subtitle: context.tr('dashboard.blessing', 'May your day be blessed'),
        ).enter(),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 22, 12, 0),
          child: Row(
            children: [
              for (var i = 0; i < actions.length; i++)
                Expanded(
                  child: _QuickAction(
                    icon: actions[i].$1,
                    label: actions[i].$2,
                    color: actions[i].$3,
                    onTap: actions[i].$4,
                  ).enter(index: i + 1),
                ),
            ],
          ),
        ),
        const LiveNowBanner(),
        const SectionHeader('Explore'),
        const ExploreStrip(),
        SectionHeader(context.tr('panchang.title', 'Today’s Panchang')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AsyncView(
            value: panchang,
            loading: const Skeleton(height: 190, radius: 24),
            onRetry: () => ref.invalidate(panchangProvider),
            data: (p) => _PanchangCard(p).enter(),
          ),
        ),
        SectionHeader(context.tr('festivals.upcoming', 'Upcoming Festivals')),
        AsyncView(
          value: festivals,
          loading: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Skeleton(height: 150, radius: 24),
          ),
          onRetry: () => ref.invalidate(festivalsProvider),
          data: (list) => list.isEmpty
              ? const EmptyState(
                  icon: Icons.celebration_rounded,
                  message: 'No upcoming festivals',
                )
              : _FestivalCarousel(list.take(6).toList()),
        ),
        SectionHeader(
          context.tr('astrology.horoscope.title', 'Daily Horoscope'),
        ),
        const _HoroscopeCard(),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Column(
        children: [
          IconBubble(icon: icon, color: color, size: 58),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _PanchangCard extends StatelessWidget {
  const _PanchangCard(this.p);
  final Json p;

  @override
  Widget build(BuildContext context) {
    Widget cell(String key, String fallback, Object? v) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('panchang.$key', fallback).toUpperCase(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 11,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            nameOf(v),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );

    Widget sun(IconData icon, String label, Object? v) => Expanded(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.gold, size: 18),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 11,
                ),
              ),
              Text(
                nameOf(v),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.templeGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.maroon.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${str(p['day_name'])} · ${str(p['date'])}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Pill(
                label: nameOf(p['hindu_month']),
                icon: Icons.brightness_3_rounded,
                color: AppColors.gold,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              cell('tithi', 'Tithi', p['tithi']),
              cell('nakshatra', 'Nakshatra', p['nakshatra']),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              cell('yoga', 'Yoga', p['yoga']),
              cell('karana', 'Karana', p['karana']),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(
              height: 1,
              color: Colors.white.withValues(alpha: 0.15),
            ),
          ),
          Row(
            children: [
              sun(Icons.wb_sunny_rounded, 'Sunrise', p['sunrise']),
              sun(Icons.nights_stay_rounded, 'Sunset', p['sunset']),
            ],
          ),
        ],
      ),
    );
  }
}

/// Swipeable festival cards with a smooth page indicator.
class _FestivalCarousel extends StatefulWidget {
  const _FestivalCarousel(this.festivals);
  final List<Json> festivals;

  @override
  State<_FestivalCarousel> createState() => _FestivalCarouselState();
}

class _FestivalCarouselState extends State<_FestivalCarousel> {
  final _controller = PageController(viewportFraction: 0.86);

  static const _gradients = [
    AppColors.saffronGradient,
    LinearGradient(
      colors: [Color(0xFFFF6FA5), AppColors.lotus, Color(0xFFB0246A)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    LinearGradient(
      colors: [Color(0xFF8B7CF6), AppColors.indigo, Color(0xFF3326A6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    LinearGradient(
      colors: [Color(0xFF2CC5BE), AppColors.peacock, Color(0xFF07605D)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.festivals;
    return Column(
      children: [
        SizedBox(
          height: 156,
          child: PageView.builder(
            controller: _controller,
            itemCount: list.length,
            padEnds: false,
            itemBuilder: (_, i) {
              final f = list[i];
              final d = date(f['date']);
              return Padding(
                padding: EdgeInsets.only(left: i == 0 ? 16 : 6, right: 6),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: _gradients[i % _gradients.length],
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 58,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Text(
                              d == null ? '–' : '${d.day}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              d == null ? '' : _month(d.month),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              str(f['name']),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              str(f['description']),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (list.length > 1) ...[
          const SizedBox(height: 12),
          SmoothPageIndicator(
            controller: _controller,
            count: list.length,
            effect: const ExpandingDotsEffect(
              dotHeight: 7,
              dotWidth: 7,
              spacing: 5,
              activeDotColor: AppColors.saffron,
              dotColor: AppColors.border,
            ),
          ),
        ],
      ],
    );
  }

  static String _month(int m) => const [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ][(m - 1).clamp(0, 11)];
}

const _zodiacGlyphs = {
  'aries': '♈', 'taurus': '♉', 'gemini': '♊', 'cancer': '♋', //
  'leo': '♌', 'virgo': '♍', 'libra': '♎', 'scorpio': '♏',
  'sagittarius': '♐', 'capricorn': '♑', 'aquarius': '♒', 'pisces': '♓',
};

class _HoroscopeCard extends ConsumerWidget {
  const _HoroscopeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sign = ref.watch(zodiacSignProvider);
    final value = ref.watch(horoscopeProvider);
    return Column(
      children: [
        SizedBox(
          height: 86,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: zodiacSigns.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final s = zodiacSigns[i];
              final selected = s == sign;
              return Pressable(
                onTap: () => ref.read(zodiacSignProvider.notifier).set(s),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 66,
                  decoration: BoxDecoration(
                    gradient: selected ? AppColors.cosmicGradient : null,
                    color: selected ? null : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: AppColors.softShadow(
                      selected ? AppColors.indigo : AppColors.saffronDark,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _zodiacGlyphs[s] ?? '✦',
                        style: TextStyle(
                          fontSize: 24,
                          color: selected ? AppColors.gold : AppColors.indigo,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr('astrology.signs.$s', titleCase(s)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.cosmicGradient,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppColors.indigo.withValues(alpha: 0.3),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: AsyncView(
              value: value,
              loading: const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.gold),
                ),
              ),
              onRetry: () => ref.invalidate(horoscopeProvider),
              data: (h) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _zodiacGlyphs[sign] ?? '✦',
                        style: const TextStyle(
                          fontSize: 28,
                          color: AppColors.gold,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        context.tr('astrology.signs.$sign', titleCase(sign)),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    str(h['prediction'] ?? h['description']),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      height: 1.5,
                      fontSize: 14.5,
                    ),
                  ),
                  if (h['lucky_number'] != null || h['lucky_color'] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          Pill(
                            label:
                                'Lucky number '
                                '${str(h['lucky_number'], '-')}',
                            icon: Icons.tag_rounded,
                            color: AppColors.gold,
                          ),
                          Pill(
                            label:
                                'Lucky colour '
                                '${str(h['lucky_color'], '-')}',
                            icon: Icons.palette_rounded,
                            color: AppColors.cosmicAccent,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------- Priests

class PriestsTab extends ConsumerStatefulWidget {
  const PriestsTab({super.key});

  @override
  ConsumerState<PriestsTab> createState() => _PriestsTabState();
}

class _PriestsTabState extends ConsumerState<PriestsTab> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(priestsProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: _SearchField(
            controller: _search,
            hint: context.tr(
              'priest.searchPlaceholder',
              'Search by city or pincode',
            ),
            onSubmitted: (v) =>
                ref.read(priestQueryProvider.notifier).set(v.trim()),
          ),
        ),
        Expanded(
          child: AsyncView(
            value: value,
            loading: const SkeletonList(count: 5, itemHeight: 104),
            onRetry: () => ref.invalidate(priestsProvider),
            data: (priests) => priests.isEmpty
                ? EmptyState(
                    icon: Icons.temple_hindu_rounded,
                    message: context.tr('common.noResults', 'No results found'),
                  )
                : RefreshableList(
                    onRefresh: () => ref.refresh(priestsProvider.future),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      for (var i = 0; i < priests.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: PriestCard(priest: priests[i]).enter(index: i),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hint,
    required this.onSubmitted,
  });
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppColors.softShadow(),
      ),
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: const Icon(Icons.search_rounded),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: AppColors.saffron, width: 1.5),
          ),
        ),
        onSubmitted: onSubmitted,
      ),
    );
  }
}

class PriestCard extends StatelessWidget {
  const PriestCard({super.key, required this.priest});
  final Priest priest;

  @override
  Widget build(BuildContext context) {
    final from = priest.services.isEmpty
        ? null
        : priest.services.map((s) => s.price).reduce((a, b) => a < b ? a : b);
    return SoftCard(
      padding: const EdgeInsets.all(14),
      onTap: () => context.push('/devotee/priests/${priest.id}', extra: priest),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              width: 76,
              height: 76,
              child: AppImage(
                url: priest.photo,
                fallbackIcon: Icons.self_improvement_rounded,
                fallbackColor: AppColors.saffron,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        priest.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (priest.isVerified)
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.verified_rounded,
                          size: 17,
                          color: AppColors.saffron,
                        ),
                      ),
                  ],
                ),
                if (priest.specializations.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    priest.specializations.take(3).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (priest.rating > 0)
                            Pill(
                              label: priest.rating.toStringAsFixed(1),
                              icon: Icons.star_rounded,
                              color: AppColors.goldDark,
                            ),
                          Pill(
                            label: '${priest.experienceYears} yrs',
                            icon: Icons.workspace_premium_rounded,
                            color: AppColors.indigo,
                          ),
                          if (priest.city.isNotEmpty)
                            Pill(
                              label: priest.city,
                              icon: Icons.place_rounded,
                              color: AppColors.peacock,
                            ),
                        ],
                      ),
                    ),
                    if (from != null) ...[
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'from',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            rupees(from),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.saffronDark,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- Astrology

class _AstrologyTab extends ConsumerWidget {
  const _AstrologyTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider);
    final astrologers = ref.watch(astrologersProvider);
    return RefreshableList(
      onRefresh: () async {
        ref.invalidate(walletProvider);
        ref.invalidate(astrologersProvider);
      },
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.cosmicGradient,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: AppColors.indigo.withValues(alpha: 0.35),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Wallet balance',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        wallet.value == null
                            ? '…'
                            : rupees(wallet.value!.balance),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      if (wallet.value != null &&
                          wallet.value!.freeMinutes > 0) ...[
                        const SizedBox(height: 6),
                        Pill(
                          label: '${wallet.value!.freeMinutes} free minutes',
                          icon: Icons.card_giftcard_rounded,
                          color: AppColors.gold,
                        ),
                      ],
                    ],
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    foregroundColor: AppColors.cosmicBg,
                    minimumSize: const Size(0, 44),
                  ),
                  onPressed: () async {
                    await context.push('/devotee/wallet');
                    ref.invalidate(walletProvider);
                  },
                  child: const Text('Recharge'),
                ),
              ],
            ),
          ).enter(),
        ),
        const SectionHeader('Kundali'),
        const KundaliPromo(),
        SectionHeader(
          context.tr('astrology.consultation.title', 'Talk to an Astrologer'),
        ),
        AsyncView(
          value: astrologers,
          onRetry: () => ref.invalidate(astrologersProvider),
          data: (list) => list.isEmpty
              ? const EmptyState(
                  icon: Icons.nightlight_round,
                  message: 'No astrologers are online right now.',
                )
              : Column(
                  children: [
                    for (var i = 0; i < list.length; i++)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: _AstrologerCard(list[i]).enter(index: i),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _AstrologerCard extends ConsumerWidget {
  const _AstrologerCard(this.a);
  final Astrologer a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SoftCard(
      padding: const EdgeInsets.all(14),
      shadowTint: AppColors.indigo,
      child: Row(
        children: [
          Stack(
            children: [
              Avatar(name: a.name, url: a.photo, radius: 30),
              Positioned(
                right: 2,
                bottom: 2,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (a.specializations.isNotEmpty)
                      a.specializations.take(2).join(', '),
                    a.languages.join(', '),
                  ].where((s) => s.isNotEmpty).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 6),
                Pill(
                  label: '${a.experienceYears} yrs experience',
                  color: AppColors.indigo,
                ),
              ],
            ),
          ),
          Pressable(
            onTap: () => startConsultation(context, ref, a),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                gradient: AppColors.saffronGradient,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Icon(Icons.videocam_rounded, color: Colors.white),
                  Text(
                    '${rupees(a.ratePerMinute)}/min',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- Store

class _StoreTab extends ConsumerWidget {
  const _StoreTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(productCategoriesProvider).value ?? const [];
    final selected = ref.watch(productCategoryProvider);
    final products = ref.watch(productsProvider);

    Widget chip(String label, bool isSelected, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            gradient: isSelected ? AppColors.saffronGradient : null,
            color: isSelected ? null : Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.saffron.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : AppColors.softShadow(),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );

    return Column(
      children: [
        if (cats.isNotEmpty)
          SizedBox(
            height: 58,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
              children: [
                chip(
                  context.tr('common.all', 'All'),
                  selected == null,
                  () => ref.read(productCategoryProvider.notifier).set(null),
                ),
                for (final c in cats)
                  chip(
                    titleCase(c),
                    selected == c,
                    () => ref.read(productCategoryProvider.notifier).set(c),
                  ),
              ],
            ),
          ),
        Expanded(
          child: AsyncView(
            value: products,
            loading: GridView.count(
              crossAxisCount: 2,
              padding: const EdgeInsets.all(16),
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.66,
              children: [
                for (var i = 0; i < 4; i++)
                  const Skeleton(radius: AppTheme.radius),
              ],
            ),
            onRetry: () => ref.invalidate(productsProvider),
            data: (list) => list.isEmpty
                ? EmptyState(
                    icon: Icons.storefront_rounded,
                    message: context.tr('common.noResults', 'No results found'),
                  )
                : RefreshIndicator(
                    color: AppColors.saffron,
                    onRefresh: () => ref.refresh(productsProvider.future),
                    child: GridView.builder(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.66,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                          ),
                      itemCount: list.length,
                      itemBuilder: (_, i) =>
                          _ProductCard(list[i]).enter(index: i),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _ProductCard extends ConsumerWidget {
  const _ProductCard(this.p);
  final Product p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outOfStock = p.stock <= 0;
    return Pressable(
      scale: 0.97,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProductDetailScreen(product: p),
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          boxShadow: AppColors.softShadow(),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(
                    url: p.image,
                    fallbackIcon: Icons.local_florist_rounded,
                    fallbackColor: AppColors.saffron,
                  ),
                  if (p.rating > 0)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Glass(
                        radius: 20,
                        blur: 12,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 14,
                                color: AppColors.goldDark,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                p.rating.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Text(
                p.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  height: 1.25,
                ),
              ),
            ),
            if (p.shopName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
                child: Text(
                  p.shopName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rupees(p.price),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Tooltip(
                    message: context.tr('store.addToCart', 'Add to Cart'),
                    child: Pressable(
                      scale: 0.85,
                      onTap: outOfStock
                          ? null
                          : () => runWithFeedback(
                              context,
                              () => ref
                                  .read(devoteeRepositoryProvider)
                                  .addToCart(p.id),
                              success: '${p.name} added to cart',
                            ),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          gradient: outOfStock
                              ? null
                              : AppColors.saffronGradient,
                          color: outOfStock ? AppColors.border : null,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          outOfStock
                              ? Icons.remove_shopping_cart_outlined
                              : Icons.add_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ More

class _MoreTab extends ConsumerWidget {
  const _MoreTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = [
      (
        Icons.event_available_rounded,
        context.tr('nav.bookings', 'My Bookings'),
        AppColors.saffron,
        () => context.push('/devotee/bookings'),
      ),
      (
        Icons.receipt_long_rounded,
        context.tr('nav.orders', 'My Orders'),
        AppColors.sindoor,
        () => context.push('/devotee/orders'),
      ),
      (
        Icons.account_balance_wallet_rounded,
        context.tr('nav.wallet', 'Wallet'),
        AppColors.peacock,
        () => context.push('/devotee/wallet'),
      ),
      (
        Icons.school_rounded,
        context.tr('nav.classes', 'Vedic Classes'),
        AppColors.indigo,
        () => _open(context, const ClassesScreen()),
      ),
      (
        Icons.temple_hindu_rounded,
        context.tr('nav.temples', 'Temples'),
        AppColors.lotus,
        () => _open(context, const TemplesScreen()),
      ),
      (
        Icons.menu_book_rounded,
        context.tr('scriptures.title', 'Scriptures'),
        AppColors.goldDark,
        () => _open(context, const ScripturesScreen()),
      ),
      (
        Icons.live_tv_rounded,
        'Live Darshan',
        AppColors.sindoor,
        () => _open(context, const LiveDarshanScreen()),
      ),
      (
        Icons.library_music_rounded,
        'Bhakti Library',
        AppColors.saffronDark,
        () => _open(context, const BhaktiLibraryScreen()),
      ),
      (
        Icons.brightness_7_rounded,
        'Kundali',
        AppColors.indigo,
        () => _open(context, const KundaliScreen()),
      ),
      (
        Icons.forum_rounded,
        'Spiritual Feed',
        AppColors.peacock,
        () => _open(context, const FeedScreen()),
      ),
      (
        Icons.chat_bubble_rounded,
        context.tr('sidebar.messages', 'Messages'),
        AppColors.leaf,
        () => context.push('/chat'),
      ),
      (
        Icons.settings_rounded,
        context.tr('nav.settings', 'Settings'),
        AppColors.textSecondary,
        () => context.push('/settings'),
      ),
    ];

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      physics: const BouncingScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 1.25,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final (icon, label, color, onTap) = items[i];
        return SoftCard(
          onTap: onTap,
          shadowTint: color,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconBubble(icon: icon, color: color, size: 46),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ],
          ),
        ).enter(index: i);
      },
    );
  }
}
