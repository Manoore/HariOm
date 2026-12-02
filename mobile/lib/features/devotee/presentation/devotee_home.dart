import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models.dart';
import '../../auth/application/auth_controller.dart';
import '../../common/presentation/role_shell.dart';
import '../application/devotee_providers.dart';
import '../data/devotee_repository.dart';
import 'classes_screen.dart';
import 'consultation_flow.dart';
import 'content_screens.dart';

/// Devotee app (`frontend/src/pages/dashboards/DevoteeDashboard.js`).
class DevoteeHome extends ConsumerWidget {
  const DevoteeHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RoleShell(
      title: context.tr('common.appName', 'Divine App'),
      extraActions: [
        IconButton(
          tooltip: context.tr('store.cart', 'Cart'),
          icon: const Icon(Icons.shopping_bag_outlined),
          onPressed: () => context.push('/devotee/cart'),
        ),
      ],
      tabs: [
        ShellTab(
          label: context.tr('nav.home', 'Home'),
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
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
          selectedIcon: Icons.storefront,
          builder: (_) => const _StoreTab(),
        ),
        ShellTab(
          label: context.tr('sidebar.more', 'More'),
          icon: Icons.menu,
          builder: (_) => const _MoreTab(),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ Home

class _HomeTab extends ConsumerWidget {
  const _HomeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final panchang = ref.watch(panchangProvider);
    final festivals = ref.watch(festivalsProvider);

    return RefreshableList(
      onRefresh: () async {
        ref.invalidate(panchangProvider);
        ref.invalidate(festivalsProvider);
        ref.invalidate(horoscopeProvider);
      },
      children: [
        GreetingBanner(
          title:
              '${context.tr('dashboard.namaste', 'Namaste')}, ${user?.name ?? ''}',
          subtitle: context.tr(
            'dashboard.welcome',
            'May your day be blessed',
          ),
        ),
        SectionTitle(context.tr('dashboard.quickActions', 'Quick Actions')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _QuickAction(
                icon: Icons.event_available,
                label: context.tr('nav.bookings', 'My Bookings'),
                onTap: () => context.push('/devotee/bookings'),
              ),
              _QuickAction(
                icon: Icons.school_outlined,
                label: context.tr('nav.classes', 'Vedic Classes'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ClassesScreen(),
                  ),
                ),
              ),
              _QuickAction(
                icon: Icons.account_balance_wallet_outlined,
                label: context.tr('nav.wallet', 'Wallet'),
                onTap: () => context.push('/devotee/wallet'),
              ),
              _QuickAction(
                icon: Icons.location_city_outlined,
                label: context.tr('nav.temples', 'Temples'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TemplesScreen(),
                  ),
                ),
              ),
            ],
          ),
        ),
        SectionTitle(context.tr('panchang.title', 'Panchang')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AsyncView(
            value: panchang,
            onRetry: () => ref.invalidate(panchangProvider),
            data: (p) => _PanchangCard(p),
          ),
        ),
        SectionTitle(context.tr('astrology.horoscope.title', 'Daily Horoscope')),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: _HoroscopeCard(),
        ),
        SectionTitle(context.tr('festivals.upcoming', 'Upcoming Festivals')),
        AsyncView(
          value: festivals,
          onRetry: () => ref.invalidate(festivalsProvider),
          data: (list) => list.isEmpty
              ? const EmptyState(message: 'No upcoming festivals')
              : Column(
                  children: [
                    for (final f in list.take(6))
                      ListTile(
                        leading: const Icon(
                          Icons.celebration_outlined,
                          color: AppColors.saffron,
                        ),
                        title: Text(str(f['name'])),
                        subtitle: Text(
                          '${shortDate(date(f['date']))}  ${str(f['description'])}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final width = (MediaQuery.of(context).size.width - 32 - 10) / 2;
    return SizedBox(
      width: width,
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(icon, color: AppColors.saffronDark),
                const SizedBox(width: 10),
                Expanded(child: Text(label)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PanchangCard extends StatelessWidget {
  const _PanchangCard(this.p);
  final Json p;

  @override
  Widget build(BuildContext context) {
    Widget row(String key, String fallback, Object? v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox(
                width: 110,
                child: Text(
                  context.tr('panchang.$key', fallback),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Expanded(
                child: Text(
                  nameOf(v),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${str(p['day_name'])} · ${str(p['date'])}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            row('tithi', 'Tithi', p['tithi']),
            row('nakshatra', 'Nakshatra', p['nakshatra']),
            row('yoga', 'Yoga', p['yoga']),
            row('karana', 'Karana', p['karana']),
            row('masa', 'Month', p['hindu_month']),
            Row(
              children: [
                const Icon(Icons.wb_sunny_outlined, color: AppColors.saffron),
                const SizedBox(width: 6),
                Text(nameOf(p['sunrise'])),
                const SizedBox(width: 20),
                const Icon(Icons.nights_stay_outlined, color: AppColors.maroon),
                const SizedBox(width: 6),
                Text(nameOf(p['sunset'])),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HoroscopeCard extends ConsumerWidget {
  const _HoroscopeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sign = ref.watch(zodiacSignProvider);
    final value = ref.watch(horoscopeProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButton<String>(
              value: sign,
              isExpanded: true,
              items: [
                for (final s in zodiacSigns)
                  DropdownMenuItem(
                    value: s,
                    child: Text(
                      context.tr('astrology.signs.$s', titleCase(s)),
                    ),
                  ),
              ],
              onChanged: (s) {
                if (s != null) ref.read(zodiacSignProvider.notifier).set(s);
              },
            ),
            AsyncView(
              value: value,
              onRetry: () => ref.invalidate(horoscopeProvider),
              data: (h) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(str(h['prediction'] ?? h['description'])),
                  if (h['lucky_number'] != null || h['lucky_color'] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Lucky number: ${str(h['lucky_number'], '-')}   '
                        'Lucky colour: ${str(h['lucky_color'], '-')}',
                        style: Theme.of(context).textTheme.bodySmall,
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: context.tr(
                'priest.searchPlaceholder',
                'Search by city or pincode',
              ),
              prefixIcon: const Icon(Icons.search),
            ),
            onSubmitted: (v) =>
                ref.read(priestQueryProvider.notifier).set(v.trim()),
          ),
        ),
        Expanded(
          child: AsyncView(
            value: value,
            onRetry: () => ref.invalidate(priestsProvider),
            data: (priests) => priests.isEmpty
                ? EmptyState(
                    message: context.tr('common.noResults', 'No results found'),
                  )
                : RefreshableList(
                    onRefresh: () => ref.refresh(priestsProvider.future),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      for (final p in priests)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: PriestCard(priest: p),
                        ),
                    ],
                  ),
          ),
        ),
      ],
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
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () =>
            context.push('/devotee/priests/${priest.id}', extra: priest),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Avatar(name: priest.name, url: priest.photo, radius: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            priest.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (priest.isVerified)
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(
                              Icons.verified,
                              size: 16,
                              color: AppColors.saffron,
                            ),
                          ),
                      ],
                    ),
                    if (priest.specializations.isNotEmpty)
                      Text(
                        priest.specializations.take(3).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (priest.rating > 0)
                          '★ ${priest.rating.toStringAsFixed(1)}',
                        '${priest.experienceYears} yrs',
                        if (priest.location.isNotEmpty) priest.location,
                      ].join('  ·  '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (from != null)
                Text(
                  rupees(from),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.saffronDark,
                  ),
                ),
            ],
          ),
        ),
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Card(
            color: AppColors.cosmicBg,
            child: ListTile(
              leading: const Icon(
                Icons.account_balance_wallet,
                color: AppColors.gold,
              ),
              title: Text(
                wallet.value == null ? '…' : rupees(wallet.value!.balance),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Text(
                wallet.value != null && wallet.value!.freeMinutes > 0
                    ? '${wallet.value!.freeMinutes} free minutes'
                    : 'Wallet balance',
                style: const TextStyle(color: Colors.white70),
              ),
              trailing: FilledButton(
                onPressed: () async {
                  await context.push('/devotee/wallet');
                  ref.invalidate(walletProvider);
                },
                child: const Text('Recharge'),
              ),
            ),
          ),
        ),
        SectionTitle(
          context.tr('astrology.consultation.title', 'Talk to an Astrologer'),
        ),
        AsyncView(
          value: astrologers,
          onRetry: () => ref.invalidate(astrologersProvider),
          data: (list) => list.isEmpty
              ? const EmptyState(
                  icon: Icons.nightlight_outlined,
                  message: 'No astrologers are online right now.',
                )
              : Column(
                  children: [
                    for (final a in list)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: Card(
                          child: ListTile(
                            leading: Avatar(name: a.name, url: a.photo),
                            title: Text(a.name),
                            subtitle: Text(
                              [
                                if (a.specializations.isNotEmpty)
                                  a.specializations.take(2).join(', '),
                                a.languages.join(', '),
                                '${a.experienceYears} yrs',
                              ].join(' · '),
                            ),
                            trailing: FilledButton.icon(
                              onPressed: () =>
                                  startConsultation(context, ref, a),
                              icon: const Icon(Icons.videocam, size: 18),
                              label: Text('${rupees(a.ratePerMinute)}/min'),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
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

    return Column(
      children: [
        if (cats.isNotEmpty)
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(context.tr('common.all', 'All')),
                    selected: selected == null,
                    onSelected: (_) =>
                        ref.read(productCategoryProvider.notifier).set(null),
                  ),
                ),
                for (final c in cats)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(titleCase(c)),
                      selected: selected == c,
                      onSelected: (_) =>
                          ref.read(productCategoryProvider.notifier).set(c),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: AsyncView(
            value: products,
            onRetry: () => ref.invalidate(productsProvider),
            data: (list) => list.isEmpty
                ? EmptyState(
                    icon: Icons.storefront_outlined,
                    message: context.tr('common.noResults', 'No results found'),
                  )
                : RefreshIndicator(
                    onRefresh: () => ref.refresh(productsProvider.future),
                    child: GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.68,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                      ),
                      itemCount: list.length,
                      itemBuilder: (_, i) => _ProductCard(list[i]),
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
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: p.image != null && p.image!.startsWith('http')
                ? Image.network(
                    p.image!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const _ProductPlaceholder(),
                  )
                : const _ProductPlaceholder(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
            child: Text(
              p.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 4, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    rupees(p.price),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.saffronDark,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.tr('store.addToCart', 'Add to Cart'),
                  icon: const Icon(Icons.add_shopping_cart),
                  onPressed: p.stock <= 0
                      ? null
                      : () => runWithFeedback(
                            context,
                            () => ref
                                .read(devoteeRepositoryProvider)
                                .addToCart(p.id),
                            success: '${p.name} added to cart',
                          ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductPlaceholder extends StatelessWidget {
  const _ProductPlaceholder();
  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: AppColors.cream,
        child: Center(
          child: Icon(Icons.spa_outlined, size: 40, color: AppColors.saffron),
        ),
      );
}

// ------------------------------------------------------------------ More

class _MoreTab extends ConsumerWidget {
  const _MoreTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open(Widget screen) => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => screen),
        );
    return ListView(
      children: [
        ListTile(
          leading: const Icon(Icons.event_available),
          title: Text(context.tr('nav.bookings', 'My Bookings')),
          onTap: () => context.push('/devotee/bookings'),
        ),
        ListTile(
          leading: const Icon(Icons.receipt_long_outlined),
          title: Text(context.tr('nav.orders', 'My Orders')),
          onTap: () => context.push('/devotee/orders'),
        ),
        ListTile(
          leading: const Icon(Icons.account_balance_wallet_outlined),
          title: Text(context.tr('nav.wallet', 'Wallet')),
          onTap: () => context.push('/devotee/wallet'),
        ),
        ListTile(
          leading: const Icon(Icons.school_outlined),
          title: Text(context.tr('nav.classes', 'Vedic Classes')),
          onTap: () => open(const ClassesScreen()),
        ),
        ListTile(
          leading: const Icon(Icons.location_city_outlined),
          title: Text(context.tr('nav.temples', 'Temples')),
          onTap: () => open(const TemplesScreen()),
        ),
        ListTile(
          leading: const Icon(Icons.menu_book_outlined),
          title: Text(context.tr('scriptures.title', 'Scriptures')),
          onTap: () => open(const ScripturesScreen()),
        ),
        ListTile(
          leading: const Icon(Icons.chat_bubble_outline),
          title: Text(context.tr('sidebar.messages', 'Messages')),
          onTap: () => context.push('/chat'),
        ),
        ListTile(
          leading: const Icon(Icons.settings_outlined),
          title: Text(context.tr('nav.settings', 'Settings')),
          onTap: () => context.push('/settings'),
        ),
      ],
    );
  }
}
