import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../shared/content_models.dart';
import '../../../shared/models.dart';
import '../data/content_repository.dart';
import '../data/devotee_repository.dart';

final _reviewsProvider = FutureProvider.autoDispose
    .family<ProductReviews, String>(
      (ref, id) => ref.watch(contentRepositoryProvider).productReviews(id),
    );

final _canReviewProvider = FutureProvider.autoDispose
    .family<(bool, String), String>(
      (ref, id) => ref.watch(contentRepositoryProvider).canReview(id),
    );

/// Product page: photos, description, ratings and reviews, add to cart.
class ProductDetailScreen extends ConsumerStatefulWidget {
  const ProductDetailScreen({super.key, required this.product});
  final Product product;

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  final _pages = PageController();
  int _qty = 1;
  bool _adding = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _addToCart({bool goToCart = false}) async {
    setState(() => _adding = true);
    final repo = ref.read(devoteeRepositoryProvider);
    final ok = await runWithFeedback(
      context,
      () => repo.addToCart(widget.product.id, quantity: _qty),
      success: goToCart ? null : 'Added to cart',
    );
    if (mounted) setState(() => _adding = false);
    if (ok && goToCart && mounted) context.push('/devotee/cart');
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final reviews = ref.watch(_reviewsProvider(p.id));
    final outOfStock = p.stock <= 0;
    final images = p.images.isEmpty ? <String?>[null] : p.images;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            stretch: true,
            expandedHeight: 340,
            backgroundColor: Colors.white,
            // Round white backdrops keep the controls readable over any photo.
            leading: const Padding(
              padding: EdgeInsets.all(6),
              child: _OverlayIcon(child: BackButton()),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: _OverlayIcon(
                  child: IconButton(
                    tooltip: 'Cart',
                    icon: const Icon(Icons.shopping_bag_outlined),
                    onPressed: () => context.push('/devotee/cart'),
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: Stack(
                fit: StackFit.expand,
                children: [
                  PageView(
                    controller: _pages,
                    children: [
                      for (final url in images)
                        AppImage(
                          url: url,
                          fallbackIcon: Icons.local_florist_rounded,
                        ),
                    ],
                  ),
                  if (images.length > 1)
                    Positioned(
                      bottom: 16,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: SmoothPageIndicator(
                          controller: _pages,
                          count: images.length,
                          effect: const ExpandingDotsEffect(
                            dotHeight: 7,
                            dotWidth: 7,
                            activeDotColor: AppColors.saffron,
                            dotColor: Colors.white70,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            sliver: SliverList.list(
              children: [
                if (p.category.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Pill(
                      label: titleCase(p.category),
                      color: AppColors.peacock,
                    ),
                  ),
                const SizedBox(height: 10),
                Text(
                  p.name,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ).enter(),
                if (p.shopName.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.storefront_rounded,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Sold by ${p.shopName}',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      rupees(p.price),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppColors.saffronDark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (outOfStock)
                      const Pill(label: 'Out of stock', color: AppColors.danger)
                    else if (p.stock <= 5)
                      Pill(
                        label: 'Only ${p.stock} left',
                        color: AppColors.sindoor,
                      )
                    else
                      const Pill(
                        label: 'In stock',
                        icon: Icons.check_rounded,
                        color: AppColors.success,
                      ),
                  ],
                ),
                if (p.description.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    'About this item',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p.description,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 15,
                      height: 1.55,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                const _Assurances(),
                const SizedBox(height: 8),
                SectionHeader(
                  'Ratings & reviews',
                  padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
                ),
                AsyncView(
                  value: reviews,
                  loading: const Skeleton(height: 140, radius: 20),
                  onRetry: () => ref.invalidate(_reviewsProvider(p.id)),
                  data: (r) => _ReviewsSection(product: p, data: r),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: Row(
          children: [
            _QtyStepper(
              value: _qty,
              max: p.stock <= 0 ? 1 : p.stock.clamp(1, 10),
              onChanged: (v) => setState(() => _qty = v),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 54),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  foregroundColor: AppColors.saffronDark,
                  side: const BorderSide(color: AppColors.saffron),
                ),
                onPressed: outOfStock || _adding ? null : _addToCart,
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Add to cart', maxLines: 1),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GradientButton(
                label: 'Buy now',
                loading: _adding,
                onPressed: outOfStock ? null : () => _addToCart(goToCart: true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Assurances extends StatelessWidget {
  const _Assurances();

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.verified_rounded, 'Genuine\nproducts', AppColors.leaf),
      (Icons.local_shipping_rounded, 'Tracked\ndelivery', AppColors.indigo),
      (Icons.lock_rounded, 'Secure\npayment', AppColors.goldDark),
    ];
    return Row(
      children: [
        for (final (icon, label, color) in items)
          Expanded(
            child: Column(
              children: [
                IconBubble(icon: icon, color: color, size: 40),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _QtyStepper extends StatelessWidget {
  const _QtyStepper({
    required this.value,
    required this.max,
    required this.onChanged,
  });
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove_rounded),
          ),
          Text(
            '$value',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }
}

class _ReviewsSection extends ConsumerWidget {
  const _ReviewsSection({required this.product, required this.data});
  final Product product;
  final ProductReviews data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final can = ref.watch(_canReviewProvider(product.id)).value;
    final total = data.distribution.values.fold<int>(0, (a, b) => a + b);
    final none = total == 0 && data.reviews.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (none)
          const SoftCard(
            child: Row(
              children: [
                Icon(
                  Icons.reviews_outlined,
                  size: 32,
                  color: AppColors.goldDark,
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No reviews yet',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Devotees who buy this can share how it served '
                        'their pooja.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          SoftCard(
            child: Row(
              children: [
                Column(
                  children: [
                    Text(
                      data.average == 0 ? '–' : data.average.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    _Stars(rating: data.average.round(), size: 16),
                    const SizedBox(height: 4),
                    Text(
                      '${data.total} review${data.total == 1 ? '' : 's'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    children: [
                      for (var star = 5; star >= 1; star--)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 14,
                                child: Text(
                                  '$star',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.star_rounded,
                                size: 13,
                                color: AppColors.goldDark,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    minHeight: 6,
                                    value: total == 0
                                        ? 0
                                        : (data.distribution[star] ?? 0) /
                                              total,
                                    color: AppColors.gold,
                                    backgroundColor: AppColors.border,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (can != null && can.$1) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final done = await showModalBottomSheet<bool>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                backgroundColor: AppColors.canvas,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                builder: (_) => _WriteReviewSheet(productId: product.id),
              );
              if (done == true) {
                ref
                  ..invalidate(_reviewsProvider(product.id))
                  ..invalidate(_canReviewProvider(product.id));
              }
            },
            icon: const Icon(Icons.rate_review_rounded),
            label: const Text('Write a review'),
          ),
        ] else if (can != null && can.$2.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            can.$2 == 'Must purchase to review'
                ? 'You can review this item after buying it.'
                : can.$2 == 'Already reviewed'
                ? 'Thank you — you’ve reviewed this item.'
                : can.$2,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ],
        const SizedBox(height: 12),
        for (final r in data.reviews)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ReviewCard(review: r),
          ),
      ],
    );
  }
}

class _ReviewCard extends ConsumerStatefulWidget {
  const _ReviewCard({required this.review});
  final ProductReview review;

  @override
  ConsumerState<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends ConsumerState<_ReviewCard> {
  late int _helpful = widget.review.helpful;
  bool _marked = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.review;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(name: r.userName, radius: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.userName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Row(
                      children: [
                        _Stars(rating: r.rating, size: 13),
                        const SizedBox(width: 6),
                        Text(
                          timeAgo(r.createdAt),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (r.verified)
                const Pill(
                  label: 'Verified',
                  icon: Icons.verified_rounded,
                  color: AppColors.success,
                ),
            ],
          ),
          if (r.comment.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(r.comment, style: const TextStyle(height: 1.45)),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: _marked
                    ? AppColors.saffronDark
                    : AppColors.textSecondary,
              ),
              onPressed: _marked
                  ? null
                  : () async {
                      final ok = await runWithFeedback(
                        context,
                        () => ref
                            .read(contentRepositoryProvider)
                            .markHelpful(r.id),
                      );
                      if (ok && mounted) {
                        setState(() {
                          _marked = true;
                          _helpful++;
                        });
                      }
                    },
              icon: Icon(
                _marked ? Icons.thumb_up_rounded : Icons.thumb_up_outlined,
                size: 16,
              ),
              label: Text(_helpful > 0 ? 'Helpful ($_helpful)' : 'Helpful'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.rating, this.size = 18, this.onTap});
  final int rating;
  final double size;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            onTap: onTap == null ? null : () => onTap!(i),
            child: Icon(
              i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
              size: size,
              color: AppColors.goldDark,
            ),
          ),
      ],
    );
  }
}

class _WriteReviewSheet extends ConsumerStatefulWidget {
  const _WriteReviewSheet({required this.productId});
  final String productId;

  @override
  ConsumerState<_WriteReviewSheet> createState() => _WriteReviewSheetState();
}

class _WriteReviewSheetState extends ConsumerState<_WriteReviewSheet> {
  int _rating = 0;
  final _comment = TextEditingController();
  bool _sending = false;

  static const _labels = ['', 'Poor', 'Fair', 'Good', 'Very good', 'Excellent'];

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'How was it?',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 14),
          Center(
            child: _Stars(
              rating: _rating,
              size: 40,
              onTap: (v) => setState(() => _rating = v),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _labels[_rating],
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.saffronDark,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _comment,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText:
                  'Tell other devotees about quality, packing, freshness…',
            ),
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: 'Submit review',
            loading: _sending,
            onPressed: _rating == 0
                ? null
                : () async {
                    setState(() => _sending = true);
                    final ok = await runWithFeedback(
                      context,
                      () => ref
                          .read(contentRepositoryProvider)
                          .reviewProduct(
                            widget.productId,
                            _rating,
                            _comment.text.trim(),
                          ),
                      success: 'Thank you for your review 🙏',
                    );
                    if (!context.mounted) return;
                    setState(() => _sending = false);
                    if (ok) Navigator.pop(context, true);
                  },
          ),
        ],
      ),
    );
  }
}

class _OverlayIcon extends StatelessWidget {
  const _OverlayIcon({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}
