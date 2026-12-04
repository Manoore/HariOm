import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models.dart';
import '../../common/presentation/approval_banner.dart';
import '../../common/presentation/role_shell.dart';
import '../data/shop_repository.dart';

final shopDashboardProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(shopRepositoryProvider).dashboard(),
);
final shopProfileProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(shopRepositoryProvider).profile(),
);
final shopProductsProvider = FutureProvider.autoDispose<List<Product>>(
  (ref) => ref.watch(shopRepositoryProvider).products(),
);
final shopOrdersProvider = FutureProvider.autoDispose<List<Order>>(
  (ref) => ref.watch(shopRepositoryProvider).orders(),
);
final _shopEarningsProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(shopRepositoryProvider).earnings(),
);

/// Shop-owner dashboard (`pages/dashboards/ShopOwnerDashboard.js`).
class ShopHome extends StatelessWidget {
  const ShopHome({super.key});

  @override
  Widget build(BuildContext context) {
    return RoleShell(
      title: 'My Shop',
      tabs: [
        ShellTab(
          label: context.tr('dashboard.overview', 'Overview'),
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
          builder: (_) => const _OverviewTab(),
        ),
        ShellTab(
          label: context.tr('nav.orders', 'Orders'),
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
          builder: (_) => const ShopOrdersTab(),
        ),
        ShellTab(
          label: context.tr('store.products', 'Products'),
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2,
          builder: (_) => const _ProductsTab(),
        ),
        ShellTab(
          label: 'Earnings',
          icon: Icons.currency_rupee,
          builder: (_) => const _EarningsTab(),
        ),
      ],
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(shopDashboardProvider);
    return AsyncView(
      value: value,
      onRetry: () => ref.invalidate(shopDashboardProvider),
      data: (d) {
        final s = asJson(d['stats']);
        final recent = asJsonList(d['recent_orders']);
        return RefreshableList(
          onRefresh: () {
            ref.invalidate(shopProfileProvider);
            return ref.refresh(shopDashboardProvider.future);
          },
          children: [
            if (ref.watch(shopProfileProvider).value case final p?)
              ApprovalBanner(profile: p, what: 'your shop'),
            const SizedBox(height: 12),
            StatGrid(
              children: [
                StatTile(
                  label: 'Pending orders',
                  value: '${integer(s['pending_orders'])}',
                  icon: Icons.hourglass_top,
                ),
                StatTile(
                  label: 'Processing',
                  value: '${integer(s['processing_orders'])}',
                  icon: Icons.local_shipping_outlined,
                ),
                StatTile(
                  label: "Today's revenue",
                  value: rupees(dbl(s['today_revenue'])),
                  icon: Icons.currency_rupee,
                  color: AppColors.goldDark,
                ),
                StatTile(
                  label: 'This month',
                  value: rupees(dbl(s['monthly_revenue'])),
                  icon: Icons.calendar_month,
                  color: AppColors.maroon,
                ),
                StatTile(
                  label: 'Products',
                  value: '${integer(s['total_products'])}',
                  icon: Icons.inventory_2_outlined,
                ),
                StatTile(
                  label: 'Low stock',
                  value: '${integer(s['low_stock'])}',
                  icon: Icons.warning_amber,
                  color: AppColors.danger,
                ),
              ],
            ),
            const SectionTitle('Recent orders'),
            if (recent.isEmpty) const EmptyState(message: 'No orders yet.'),
            for (final o in recent)
              ListTile(
                title: Text(
                  '#${str(o['order_number'])} · '
                  '${str(o['customer_name'])}',
                ),
                subtitle: Text(
                  '${integer(o['items_count'])} item(s) · '
                  '${rupees(dbl(o['total']))}',
                ),
                trailing: StatusChip(str(o['status'])),
              ),
          ],
        );
      },
    );
  }
}

class ShopOrdersTab extends ConsumerWidget {
  const ShopOrdersTab({super.key});

  Future<void> _changeStatus(
    BuildContext context,
    WidgetRef ref,
    Order o,
  ) async {
    final status = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          const ListTile(title: Text('Update status')),
          for (final s in orderStatuses)
            ListTile(
              title: Text(titleCase(s)),
              trailing: s == o.status ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(ctx, s),
            ),
        ],
      ),
    );
    if (status == null || status == o.status || !context.mounted) return;
    String? tracking;
    if (status == 'shipping') {
      tracking = await promptText(
        context,
        title: 'Tracking link (optional)',
        initial: o.trackingLink,
        keyboardType: TextInputType.url,
      );
      if (!context.mounted) return;
    }
    final ok = await runWithFeedback(
      context,
      () => ref
          .read(shopRepositoryProvider)
          .setOrderStatus(o.id, status, trackingLink: tracking),
      success: 'Order #${o.orderNumber} → ${titleCase(status)}',
    );
    if (ok) {
      ref
        ..invalidate(shopOrdersProvider)
        ..invalidate(shopDashboardProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(shopOrdersProvider);
    return AsyncView(
      value: value,
      onRetry: () => ref.invalidate(shopOrdersProvider),
      data: (list) => list.isEmpty
          ? const EmptyState(
              icon: Icons.receipt_long_outlined,
              message: 'No orders yet.',
            )
          : RefreshableList(
              onRefresh: () => ref.refresh(shopOrdersProvider.future),
              padding: const EdgeInsets.all(16),
              children: [
                for (final o in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      key: Key('shop_order_${o.id}'),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _changeStatus(context, ref, o),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '#${o.orderNumber} · ${o.customerName}',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                  ),
                                  StatusChip(o.status),
                                ],
                              ),
                              Text(o.itemSummary),
                              Text(
                                '${rupees(o.total)} · '
                                'payment ${o.paymentStatus} · '
                                '${dateTime(o.createdAt)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (o.shippingAddress.isNotEmpty)
                                Text(
                                  '${o.shippingAddress} · ${o.customerPhone}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              const Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  'Tap to update status',
                                  style: TextStyle(
                                    color: AppColors.saffronDark,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _ProductsTab extends ConsumerWidget {
  const _ProductsTab();

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, [
    Product? existing,
  ]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ProductForm(existing: existing),
    );
    if (saved == true) {
      ref
        ..invalidate(shopProductsProvider)
        ..invalidate(shopDashboardProvider);
    }
  }

  Future<void> _stock(BuildContext context, WidgetRef ref, Product p) async {
    final v = await promptText(
      context,
      title: 'Stock for ${p.name}',
      initial: '${p.stock}',
      keyboardType: TextInputType.number,
    );
    final n = int.tryParse(v ?? '');
    if (n == null || !context.mounted) return;
    final ok = await runWithFeedback(
      context,
      () => ref.read(shopRepositoryProvider).updateStock(p.id, n),
    );
    if (ok) ref.invalidate(shopProductsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(shopProductsProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Add product'),
        onPressed: () => _edit(context, ref),
      ),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(shopProductsProvider),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.inventory_2_outlined,
                message: 'Add your first product.',
              )
            : RefreshableList(
                onRefresh: () => ref.refresh(shopProductsProvider.future),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  for (final p in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          title: Text(p.name),
                          subtitle: Text(
                            '${rupees(p.price)} · ${titleCase(p.category)}',
                          ),
                          onTap: () => _edit(context, ref, p),
                          trailing: TextButton(
                            onPressed: () => _stock(context, ref, p),
                            child: Text(
                              'Stock ${p.stock}',
                              style: TextStyle(
                                color: p.stock < 10
                                    ? AppColors.danger
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _ProductForm extends ConsumerStatefulWidget {
  const _ProductForm({this.existing});
  final Product? existing;

  @override
  ConsumerState<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends ConsumerState<_ProductForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _desc = TextEditingController(text: widget.existing?.description);
  late final _price = TextEditingController(
    text: widget.existing?.price.toStringAsFixed(0),
  );
  late final _category = TextEditingController(
    text: widget.existing?.category ?? 'puja_items',
  );
  late final _stock = TextEditingController(
    text: '${widget.existing?.stock ?? 10}',
  );
  late final _image = TextEditingController(text: widget.existing?.image);
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _desc, _price, _category, _stock, _image]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final repo = ref.read(shopRepositoryProvider);
    final images = _image.text.trim().isEmpty
        ? <String>[]
        : [_image.text.trim()];
    final price = double.tryParse(_price.text) ?? 0;
    final stock = int.tryParse(_stock.text) ?? 0;
    final ok = await runWithFeedback(
      context,
      () => widget.existing == null
          ? repo.addProduct(
              name: _name.text.trim(),
              description: _desc.text.trim(),
              price: price,
              category: _category.text.trim(),
              stock: stock,
              images: images,
            )
          : repo.updateProduct(widget.existing!.id, {
              'name': _name.text.trim(),
              'description': _desc.text.trim(),
              'price': price,
              'category': _category.text.trim(),
              'stock': stock,
              'images': images,
            }),
      success: 'Product saved',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? 'Add product' : 'Edit product',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _desc,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Price (₹)'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _stock,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Stock'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _category,
              decoration: const InputDecoration(labelText: 'Category'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _image,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Image URL (optional)',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(context.tr('common.save', 'Save')),
            ),
          ],
        ),
      ),
    );
  }
}

class _EarningsTab extends ConsumerWidget {
  const _EarningsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(_shopEarningsProvider);
    return AsyncView(
      value: value,
      onRetry: () => ref.invalidate(_shopEarningsProvider),
      data: (e) {
        // Shape varies; show every top-level numeric figure.
        final figures = <MapEntry<String, num>>[];
        void collect(Json m) {
          m.forEach((k, v) {
            if (v is num) figures.add(MapEntry(k, v));
            if (v is Map) collect(asJson(v));
          });
        }

        collect(e);
        if (figures.isEmpty) {
          return const EmptyState(message: 'No earnings yet.');
        }
        return RefreshableList(
          onRefresh: () => ref.refresh(_shopEarningsProvider.future),
          children: [
            for (final f in figures)
              ListTile(
                title: Text(titleCase(f.key)),
                trailing: Text(
                  f.key.contains('count') || f.key.contains('orders')
                      ? '${f.value}'
                      : rupees(f.value),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        );
      },
    );
  }
}
