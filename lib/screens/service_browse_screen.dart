import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalog_search.dart';
import '../storefront/pricing.dart';
import '../storefront/service_groups.dart';
import '../storefront/store_defaults.dart';
import '../storefront/store_layout.dart';
import '../storefront/store_providers.dart';
import '../storefront/store_theme.dart';
import '../storefront/widgets/store_kit.dart';
import '../models/catalog_models.dart';
import '../providers/catalog_providers.dart';
import '../widgets/state_views.dart';
import 'notifications_screen.dart';
import 'service_detail_screen.dart';

class ServiceBrowseScreen extends ConsumerStatefulWidget {
  final String? initialCategoryId;
  final String title;
  final VoidCallback? onBack;
  final String? initialQuery;
  final bool autofocusSearch;

  const ServiceBrowseScreen({
    super.key,
    this.initialCategoryId,
    this.title = 'Explore Services',
    this.onBack,
    this.initialQuery,
    this.autofocusSearch = false,
  });

  @override
  ConsumerState<ServiceBrowseScreen> createState() =>
      _ServiceBrowseScreenState();
}

class _ServiceBrowseScreenState extends ConsumerState<ServiceBrowseScreen> {
  late String? _selectedCategoryId = widget.initialCategoryId;
  late final _searchController = TextEditingController(
    text: widget.initialQuery?.trim() ?? '',
  );
  final _resultsController = ScrollController();
  late String _query = _searchController.text;

  void _updateQuery(String query) {
    setState(() => _query = query.trim());
    if (_resultsController.hasClients) _resultsController.jumpTo(0);
  }

  void _openCategory(ServiceCategory category) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ServiceBrowseScreen(initialCategoryId: category.id),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _resultsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(serviceCategoriesProvider);
    final search = CatalogSearch(_query);
    final isSearching = !search.isEmpty;
    final services = ref.watch(browseServicesProvider(_selectedCategoryId));
    final productTypes = isSearching
        ? ref.watch(catalogProductTypesProvider)
        : null;
    final canGoBack = widget.onBack != null || Navigator.canPop(context);
    final categoryList = categories.valueOrNull ?? const <ServiceCategory>[];
    final selectedCategory = _findCategory(categoryList, _selectedCategoryId);
    final isCategoryPage = widget.initialCategoryId != null;
    final headerTitle = isCategoryPage
        ? selectedCategory == null
              ? 'Services'
              : StoreBrands.displayLabel(selectedCategory.label)
        : widget.title;
    final matchingCategories = isSearching && _selectedCategoryId == null
        ? search.matchingCategories(categoryList)
        : const <ServiceCategory>[];
    final categoryError = isSearching && !categories.hasValue
        ? categories.error
        : null;
    final headerSubtitle = isSearching
        ? selectedCategory == null
              ? 'Searching across all categories'
              : 'Searching in ${StoreBrands.displayLabel(selectedCategory.label)}'
        : isCategoryPage
        ? _categoryPageSubtitle(selectedCategory)
        : 'Professional help for your home';

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      body: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 370,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFEAF7EF),
                    Color(0xFFF5FBF7),
                    Color(0xFFF6F8FA),
                  ],
                  stops: [0, 0.55, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: Row(
                    children: [
                      if (canGoBack) ...[
                        _IconButtonShell(
                          icon: Icons.arrow_back_rounded,
                          onTap: () => widget.onBack != null
                              ? widget.onBack!()
                              : Navigator.pop(context),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              headerTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              headerSubtitle,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF64748B),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _IconButtonShell(
                        icon: Icons.notifications_none_rounded,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const NotificationsScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.035),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      autofocus: widget.autofocusSearch,
                      textInputAction: TextInputAction.search,
                      onChanged: _updateQuery,
                      decoration: InputDecoration(
                        hintText: 'Search categories or services',
                        hintStyle: const TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 13.5,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: Color(0xFF64748B),
                          size: 21,
                        ),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  _updateQuery('');
                                },
                              ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: CustomScrollView(
                    controller: _resultsController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      if (!isSearching && !isCategoryPage)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(0, 8, 0, 14),
                            child: categories.when(
                              data: (cats) => _CategoryDirectory(
                                categories: cats,
                                selectedCategoryId: _selectedCategoryId,
                                onSelect: (id) =>
                                    setState(() => _selectedCategoryId = id),
                              ),
                              loading: () => const SizedBox(
                                height: 132,
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                              error: (error, _) => AppErrorView(
                                error: error,
                                compact: true,
                                onRetry: () => ref.invalidate(
                                  allServiceCategoriesProvider,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (matchingCategories.isNotEmpty)
                        SliverToBoxAdapter(
                          child: _MatchingCategories(
                            categories: matchingCategories,
                            onSelect: _openCategory,
                          ),
                        ),
                      if (categoryError != null && services.hasValue)
                        SliverToBoxAdapter(
                          child: AppErrorView(
                            error: categoryError,
                            compact: true,
                            onRetry: () =>
                                ref.invalidate(allServiceCategoriesProvider),
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                          child: _CatalogSummary(
                            isSearching: isSearching,
                            category: selectedCategory,
                          ),
                        ),
                      ),
                      services.when(
                        data: (allItems) {
                          final items = search.matchingServices(
                            allItems,
                            categories: categoryList,
                            productTypes: productTypes?.valueOrNull ?? const [],
                          );
                          if (items.isEmpty) {
                            if (isSearching &&
                                (categories.isLoading ||
                                    productTypes?.isLoading == true)) {
                              return const _CatalogLoading();
                            }
                            final metadataError = productTypes?.error;
                            if (metadataError != null) {
                              return SliverToBoxAdapter(
                                child: AppErrorView(
                                  error: metadataError,
                                  onRetry: () => ref.invalidate(
                                    catalogProductTypesProvider,
                                  ),
                                ),
                              );
                            }
                            return SliverToBoxAdapter(
                              child: AppEmptyView(
                                icon: isSearching
                                    ? Icons.search_off_rounded
                                    : Icons.home_repair_service_outlined,
                                title: isSearching
                                    ? 'No services match "$_query"'
                                    : 'Nothing here yet',
                                subtitle: isSearching
                                    ? 'Try a category, appliance or service name.'
                                    : 'No services are listed here right now.',
                              ),
                            );
                          }
                          // A category page lists its services under
                          // sub-category headings; search stays one list.
                          final groups =
                              !isSearching && selectedCategory != null
                              ? groupServices(
                                  items,
                                  category: selectedCategory,
                                  allCategories:
                                      ref
                                          .watch(allServiceCategoriesProvider)
                                          .valueOrNull ??
                                      const [],
                                )
                              : const <ServiceGroup>[];
                          final rows = <Object>[
                            if (groups.length > 1)
                              for (final g in groups) ...[g, ...g.services]
                            else
                              ...items,
                          ];
                          return SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: SliverList.builder(
                              itemCount: rows.length,
                              itemBuilder: (context, index) {
                                final row = rows[index];
                                if (row is ServiceGroup) {
                                  return _GroupTitle(
                                    group: row,
                                    first: index == 0,
                                  );
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: _ServiceCard(service: row as Service),
                                );
                              },
                            ),
                          );
                        },
                        loading: () => const _CatalogLoading(),
                        error: (error, _) => SliverToBoxAdapter(
                          child: AppErrorView(
                            error: error,
                            onRetry: () => ref.invalidate(
                              browseServicesProvider(_selectedCategoryId),
                            ),
                          ),
                        ),
                      ),
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(16, 18, 16, 24),
                          child: _TrustStrip(),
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
    );
  }
}

class _GroupTitle extends StatelessWidget {
  final ServiceGroup group;
  final bool first;
  const _GroupTitle({required this.group, required this.first});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(2, first ? 2 : 14, 2, 10),
    child: Row(
      children: [
        Icon(group.icon, size: 18, color: const Color(0xFF16A34A)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            group.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '${group.services.length}',
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF94A3B8),
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(child: Divider(height: 1, color: Color(0xFFE2E8F0))),
      ],
    ),
  );
}

class _CatalogLoading extends StatelessWidget {
  const _CatalogLoading();

  @override
  Widget build(BuildContext context) {
    return const SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _MatchingCategories extends StatelessWidget {
  const _MatchingCategories({required this.categories, required this.onSelect});

  final List<ServiceCategory> categories;
  final ValueChanged<ServiceCategory> onSelect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Matching categories',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
          SizedBox(
            height: 36 + MediaQuery.textScalerOf(context).scale(14),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = categories[index];
                return Center(
                  child: ActionChip(
                    label: Text(StoreBrands.displayLabel(category.label)),
                    avatar: const Icon(Icons.chevron_right_rounded, size: 18),
                    onPressed: () => onSelect(category),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _IconButtonShell extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _IconButtonShell({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Stack(
          children: [
            Container(
              height: 48,
              width: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.035),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Icon(icon, color: const Color(0xFF0F172A), size: 21),
            ),
          ],
        ),
      ),
    );
  }
}

String _categoryPageSubtitle(ServiceCategory? category) {
  if (category == null) return 'Choose the right service option';
  final brand = StoreBrands.brandFor(category.label);
  if (brand != null) return StoreBrands.tagline(brand);
  return 'Choose the right ${category.label.toLowerCase()} option';
}

ServiceCategory? _findCategory(List<ServiceCategory> categories, String? id) {
  if (id == null) return null;
  for (final category in categories) {
    if (category.id == id) return category;
  }
  return null;
}

/// The All Categories directory: the two brands as photo cards (they open
/// their own themed store), then every other category as a grid that
/// filters the list below.
class _CategoryDirectory extends ConsumerWidget {
  final List<ServiceCategory> categories;
  final String? selectedCategoryId;
  final ValueChanged<String?> onSelect;

  const _CategoryDirectory({
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (categories.isEmpty) return const SizedBox.shrink();
    final brands = <String, ServiceCategory>{};
    final others = <ServiceCategory>[];
    for (final c in categories) {
      final brand = StoreBrands.brandFor(c.label);
      if (brand == null) {
        others.add(c);
      } else {
        brands.putIfAbsent(brand, () => c);
      }
    }
    final layout = ref.watch(storefrontLayoutProvider);
    final brandIds = [
      for (final id in [StoreBrands.clapPro, StoreBrands.hiGlow])
        if (brands.containsKey(id)) id,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (brandIds.isNotEmpty) ...[
          const _DirectoryTitle('Our brands'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final (i, id) in brandIds.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _BrandCard(
                      brand: id,
                      theme: layout.theme(id),
                      onTap: () {
                        FocusScope.of(context).unfocus();
                        runStoreAction(
                          context,
                          ref,
                          StoreAction(StoreActionType.tab, id),
                        );
                        Navigator.of(context).popUntil((r) => r.isFirst);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        if (others.isNotEmpty) ...[
          _DirectoryTitle(
            'Categories',
            trailing: selectedCategoryId == null ? null : 'Show all',
            onTrailing: () => onSelect(null),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LayoutBuilder(
              builder: (context, c) {
                const gap = 10.0;
                final columns = others.length <= 3
                    ? 3
                    : c.maxWidth < 340
                    ? 3
                    : 4;
                final w = (c.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final category in others)
                      SizedBox(
                        width: w,
                        child: _CategoryTile(
                          category: category,
                          selected: selectedCategoryId == category.id,
                          onTap: () => onSelect(
                            selectedCategoryId == category.id
                                ? null
                                : category.id,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _DirectoryTitle extends StatelessWidget {
  final String text;
  final String? trailing;
  final VoidCallback? onTrailing;
  const _DirectoryTitle(this.text, {this.trailing, this.onTrailing});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 8, 10),
    child: SizedBox(
      height: 30,
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
                letterSpacing: -0.3,
              ),
            ),
          ),
          if (trailing != null)
            TextButton(
              onPressed: onTrailing,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF16A34A),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(trailing!),
            ),
        ],
      ),
    ),
  );
}

class _BrandCard extends StatelessWidget {
  final String brand;
  final StoreTheme theme;
  final VoidCallback onTap;
  const _BrandCard({
    required this.brand,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final base = theme.header.first;
    return Semantics(
      button: true,
      label: '${StoreBrands.label(brand)}, ${StoreBrands.tagline(brand)}',
      child: Material(
        color: base,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 150,
            child: Stack(
              fit: StackFit.expand,
              children: [
                StoreImage(
                  StoreBrands.art(brand),
                  alignment: StoreBrands.artAlignment(brand),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.3, 0.76],
                      colors: [base.withValues(alpha: 0), base],
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 11,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        StoreBrands.label(brand),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 19,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                          color: theme.onHeader,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              StoreBrands.tagline(brand),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: theme.onHeader.withValues(alpha: 0.82),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: theme.tag,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: theme.onTag,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryTile extends ConsumerWidget {
  final ServiceCategory category;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryTile({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = _getCategoryColor(category.label);
    final media = ref.watch(masterMediaProvider(category.id)).valueOrNull;
    final photo =
        media
            ?.where((f) => !f.isVideo && f.category == 'CATALOG_IMAGE')
            .firstOrNull ??
        media?.where((f) => !f.isVideo).firstOrNull;
    final url = photo == null
        ? null
        : ref
              .read(catalogRepositoryProvider)
              .resolveMediaThumbnailUrl(photo, size: 256);
    const green = Color(0xFF16A34A);

    return Semantics(
      button: true,
      selected: selected,
      label: category.label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFF0FDF4) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? green : const Color(0xFFE2E8F0),
              width: selected ? 1.6 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: selected ? 0.07 : 0.035),
                blurRadius: selected ? 14 : 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 1.15,
                    child: Container(
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      padding: const EdgeInsets.all(6),
                      child: StoreImage(
                        url,
                        fit: BoxFit.contain,
                        cacheWidth: 256,
                        fallback: Icon(
                          _getCategoryIcon(category.label),
                          color: color,
                          size: 34,
                        ),
                      ),
                    ),
                  ),
                  if (selected)
                    const Positioned(
                      top: 4,
                      right: 4,
                      child: CircleAvatar(
                        radius: 9,
                        backgroundColor: green,
                        child: Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 7),
              SizedBox(
                height: 2 * MediaQuery.textScalerOf(context).scale(12.5) * 1.2,
                child: Center(
                  child: Text(
                    category.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? const Color(0xFF15803D)
                          : const Color(0xFF1E293B),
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

class _CatalogSummary extends StatelessWidget {
  final bool isSearching;
  final ServiceCategory? category;

  const _CatalogSummary({required this.isSearching, required this.category});

  @override
  Widget build(BuildContext context) {
    final c = category;
    final title = isSearching
        ? 'Services'
        : c == null
        ? 'All Services'
        : StoreBrands.displayLabel(c.label);
    final subtitle = c == null
        ? 'Browse every available CityCalls service'
        : 'Handpicked services in this category';

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.2,
                ),
              ),
              if (!isSearching) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(999),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: 14,
                color: Color(0xFF2563EB),
              ),
              SizedBox(width: 5),
              Text(
                'Verified',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2563EB),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrustStrip extends StatelessWidget {
  const _TrustStrip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _BottomInfoItem(
            icon: Icons.verified_user,
            color: Color(0xFF2563EB),
            text: 'Verified\nPros',
          ),
          _BottomInfoItem(
            icon: Icons.schedule_rounded,
            color: Color(0xFF16A34A),
            text: 'On-time\nVisit',
          ),
          _BottomInfoItem(
            icon: Icons.payments_outlined,
            color: Color(0xFFF97316),
            text: 'Clear\nPricing',
          ),
        ],
      ),
    );
  }
}

class _BottomInfoItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _BottomInfoItem({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 19),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0F172A),
            height: 1.1,
          ),
        ),
      ],
    );
  }
}

// Whole word "ac" (or "air conditioner"), so "Facial" doesn't get the AC look.
bool _isAc(String label) => searchWords(label).contains('ac');

IconData _getCategoryIcon(String label) {
  final l = label.toLowerCase();
  if (_isAc(label)) {
    return Icons.ac_unit_rounded;
  }
  if (l.contains('clean')) {
    return Icons.cleaning_services_rounded;
  }
  if (l.contains('pest') || l.contains('bug')) {
    return Icons.pest_control_rounded;
  }
  if (l.contains('paint')) {
    return Icons.format_paint_rounded;
  }
  if (l.contains('salon') || l.contains('beauty')) {
    return Icons.content_cut_rounded;
  }
  if (l.contains('wash')) {
    return Icons.local_laundry_service_rounded;
  }
  if (l.contains('help')) {
    return Icons.soap_rounded;
  }
  return Icons.handyman_rounded;
}

Color _getCategoryColor(String label) {
  final l = label.toLowerCase();
  if (_isAc(label) || l.contains('appliance')) {
    return const Color(0xFF2563EB);
  }
  if (l.contains('clean')) {
    return const Color(0xFF16A34A);
  }
  if (l.contains('pest') || l.contains('bug')) {
    return const Color(0xFF7C3AED);
  }
  if (l.contains('paint')) {
    return const Color(0xFFF97316);
  }
  if (l.contains('salon') || l.contains('beauty')) {
    return const Color(0xFFD4AF37);
  }
  if (l.contains('help')) {
    return const Color(0xFFFCC423);
  }
  return const Color(0xFF0F766E);
}

class _ServiceCard extends ConsumerWidget {
  final Service service;
  const _ServiceCard({required this.service});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = ref.watch(serviceMediaProvider(service.id));
    final catalogRepo = ref.read(catalogRepositoryProvider);
    final thumbnailUrl = media.maybeWhen(
      data: (files) {
        final images = files.where((f) => !f.isVideo);
        return images.isEmpty
            ? null
            : catalogRepo.resolveMediaThumbnailUrl(images.first, size: 320);
      },
      orElse: () => null,
    );
    final themeColor = _getCategoryColor(service.name);
    final themeIcon = _getCategoryIcon(service.name);
    final price = PriceInfo.of(service.pricing);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                ServiceDetailScreen(serviceId: service.id, initial: service),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 96,
                height: 72,
                decoration: BoxDecoration(
                  color: themeColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: thumbnailUrl != null
                      ? Image.network(
                          thumbnailUrl,
                          fit: BoxFit.cover,
                          cacheWidth: 320,
                          errorBuilder: (_, __, ___) =>
                              Icon(themeIcon, color: themeColor, size: 34),
                          loadingBuilder: (context, child, progress) =>
                              progress == null
                              ? child
                              : Icon(themeIcon, color: themeColor, size: 34),
                        )
                      : Icon(themeIcon, color: themeColor, size: 34),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: Color(0xFF0F172A),
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: themeColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '~${service.expectedDurationMinutes} min',
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: Color(0xFF16A34A),
                        ),
                        const SizedBox(width: 4),
                        const Expanded(
                          child: Text(
                            'Verified',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        RichText(
                          text: TextSpan(
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 11,
                            ),
                            children: [
                              TextSpan(
                                text: price.lead.isEmpty
                                    ? 'Starts at '
                                    : '${price.lead} ',
                              ),
                              TextSpan(
                                text: price.display,
                                style: TextStyle(
                                  color: themeColor,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              if (price.hasDiscount) ...[
                                const TextSpan(text: '  '),
                                TextSpan(
                                  text: price.compareAtDisplay,
                                  style: const TextStyle(
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const Spacer(),
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: themeColor.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            color: themeColor,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
