import 'package:dio/dio.dart';

import 'api_client.dart';
import 'session_http.dart';
import '../models/catalog_models.dart';
import '../models/media_models.dart';

// One repository class per module, per docs/12-frontend-data-contracts.md §3.
// Categories, services, their media and the tab banners all come from
// [_client] — the live server (see auth_providers' catalog client).
class CatalogRepository {
  final ApiTarget _client;
  CatalogRepository(this._client);

  Future<List<ServiceCategory>> listCategories() =>
      _listActive('/masters/SERVICE_CATEGORY', ServiceCategory.fromJson);

  Future<List<ServiceCategory>> listProductTypes() =>
      _listActive('/masters/PRODUCT_TYPE', ServiceCategory.fromJson);

  Future<List<Service>> listServices({
    String? categoryId,
    bool allPages = false,
    int limit = 100,
  }) =>
      _listActive(
        '/services',
        Service.fromJson,
        filters: {if (categoryId != null) 'categoryId': categoryId},
        allPages: allPages,
        limit: limit,
      );

  Future<({List<Service> items, bool hasMore})> listCategoryPage(
    String categoryId,
    int page,
  ) async {
    const limit = 20;
    final res = await _client.dio.get('/services', queryParameters: {
      'active': true,
      'categoryId': categoryId,
      'limit': limit,
      'page': page,
    });
    final rows = (res.data['data'] as List).cast<Map<String, dynamic>>();
    final totalPages = (res.data['meta'] as Map?)?['totalPages'] as int? ?? page;
    return (
      items: rows.map(Service.fromJson).toList(),
      hasMore: rows.isNotEmpty && page < totalPages,
    );
  }

  Future<List<T>> _listActive<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson, {
    Map<String, dynamic> filters = const {},
    bool allPages = true,
    int limit = 100,
  }) async {
    final items = <String, T>{};
    for (var page = 1;; page++) {
      final res = await _client.dio.get(path, queryParameters: {
        'active': true,
        'limit': limit,
        'page': page,
        ...filters,
      });
      final rows = (res.data['data'] as List).cast<Map<String, dynamic>>();
      for (final row in rows) {
        items[row['_id'] as String] = fromJson(row);
      }
      final totalPages = (res.data['meta'] as Map?)?['totalPages'] as int? ?? 1;
      if (!allPages || page >= totalPages || rows.isEmpty) {
        return items.values.toList();
      }
    }
  }

  Future<Service> getService(String id) async {
    final res = await _client.dio.get('/services/$id');
    return Service.fromJson(res.data['data'] as Map<String, dynamic>);
  }

  Future<CoverageResult> checkCoverage(String serviceId, String pinCode) async {
    final res = await _client.dio.get('/services/$serviceId/coverage', queryParameters: {'pinCode': pinCode});
    return CoverageResult.fromJson(res.data['data'] as Map<String, dynamic>);
  }

  // Same generic Files entity-attachment system admin-web's MediaGallery.tsx
  // uploads into (entityType: 'SERVICE') — no service-specific media endpoint
  // exists or is needed.
  Future<List<MediaFile>> getServiceMedia(String serviceId) async {
    final res = await _client.dio.get('/files',
        queryParameters: {'entityType': 'SERVICE', 'entityId': serviceId},
        options: Options(extra: {SessionHttp.backgroundMedia: true}));
    return (res.data['data'] as List).map((f) => MediaFile.fromJson(f as Map<String, dynamic>)).toList();
  }

  Future<List<MediaFile>> getMasterMedia(String masterId) async {
    final res = await _client.dio.get('/files',
        queryParameters: {'entityType': 'MASTER', 'entityId': masterId},
        options: Options(extra: {SessionHttp.backgroundMedia: true}));
    return (res.data['data'] as List).map((f) => MediaFile.fromJson(f as Map<String, dynamic>)).toList();
  }

  // Public (no login needed) list of a tab's admin-managed banners, e.g.
  // '/public/customer-app/salon-banners' — only active ones with an image,
  // in admin order.
  Future<List<AppBanner>> listBanners(String path) async {
    final res = await _client.dio.get(path);
    return (res.data['data'] as List)
        .cast<Map<String, dynamic>>()
        .map((b) => AppBanner.fromJson(b, _bannerImageUrl(b['image'] as String)))
        .toList();
  }

  // Cloudinary originals are large; ask for a phone-sized, auto-format copy.
  // Local uploads are served as-is.
  String _bannerImageUrl(String url) =>
      _cloudinaryImageUrl(_client.resolveUrl(url), 'w_1000,f_auto,q_auto');

  String resolveMediaThumbnailUrl(MediaFile file, {required int size}) {
    return _cloudinaryImageUrl(
      resolveMediaUrl(file),
      'c_limit,w_$size,h_$size,f_auto,q_auto',
    );
  }

  String _cloudinaryImageUrl(String url, String transformation) {
    if (Uri.tryParse(url)?.host != 'res.cloudinary.com') return url;
    return url.replaceFirst('/image/upload/', '/image/upload/$transformation/');
  }

  // Public contact details shown on Help & Support.
  Future<SupportContact> getSupportContact() async {
    final res = await _client.dio.get('/public/websites/city-calls/social-links');
    final data = res.data['data'];
    return data is Map<String, dynamic>
        ? SupportContact.fromJson(data)
        : SupportContact.fallback;
  }

  String resolveMediaUrl(MediaFile file) => file.provider == 'LOCAL' ? '${_client.apiOrigin}${file.url}' : file.url;
}
