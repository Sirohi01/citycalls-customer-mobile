import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/catalog_repository.dart';
import '../models/catalog_models.dart';
import '../models/media_models.dart';
import 'auth_providers.dart';

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return CatalogRepository(ref.watch(catalogApiClientProvider));
});

/// Every active service category, sub-categories included. Refresh this
/// one; [serviceCategoriesProvider] follows it.
final allServiceCategoriesProvider =
    FutureProvider<List<ServiceCategory>>((ref) async {
  return ref.watch(catalogRepositoryProvider).listCategories();
});

/// Top-level categories only: tabs, rails, search and keyword lookups.
/// Sub-categories just label groups inside a category's page.
final serviceCategoriesProvider =
    FutureProvider<List<ServiceCategory>>((ref) async {
  final all = await ref.watch(allServiceCategoriesProvider.future);
  return all.where((c) => c.isTopLevel).toList(growable: false);
});
final categoryServicesPageProvider = FutureProvider.autoDispose.family<
    ({List<Service> items, bool hasMore}),
    ({String categoryId, int page})>((ref, args) {
  return ref.watch(catalogRepositoryProvider).listCategoryPage(args.categoryId, args.page);
});

const homeServicePreviewCount = 6;

final homeServicePreviewProvider =
    FutureProvider.family<List<Service>, String>((ref, categoryId) {
  return ref.watch(catalogRepositoryProvider).listServices(
        categoryId: categoryId,
        limit: homeServicePreviewCount + 1,
      );
});

final serviceDetailProvider =
    FutureProvider.family<Service, String>((ref, serviceId) async {
  return ref.watch(catalogRepositoryProvider).getService(serviceId);
});

final browseServicesProvider =
    FutureProvider.family<List<Service>, String?>((ref, categoryId) {
  return ref
      .watch(catalogRepositoryProvider)
      .listServices(categoryId: categoryId, allPages: true);
});

final catalogProductTypesProvider = FutureProvider<List<ServiceCategory>>((ref) {
  return ref.watch(catalogRepositoryProvider).listProductTypes();
});

final serviceMediaProvider =
    FutureProvider.family<List<MediaFile>, String>((ref, serviceId) async {
  return ref.watch(catalogRepositoryProvider).getServiceMedia(serviceId);
});

final masterMediaProvider =
    FutureProvider.family<List<MediaFile>, String>((ref, masterId) async {
  return ref.watch(catalogRepositoryProvider).getMasterMedia(masterId);
});

// Keyed by the banner list's public path (see CatalogRepository.listBanners).
final appBannersProvider =
    FutureProvider.family<List<AppBanner>, String>((ref, path) async {
  return ref.watch(catalogRepositoryProvider).listBanners(path);
});

final supportContactProvider = FutureProvider<SupportContact>((ref) async {
  return ref.watch(catalogRepositoryProvider).getSupportContact();
});
