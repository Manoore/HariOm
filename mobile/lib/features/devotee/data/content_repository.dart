import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/json.dart';
import '../../../shared/content_models.dart';

final contentRepositoryProvider = Provider<ContentRepository>(
  (ref) => ContentRepository(ref.watch(apiClientProvider)),
);

/// Feed, live darshan, bhakti media, kundali and product reviews.
class ContentRepository {
  ContentRepository(this._api);
  final ApiClient _api;

  // -------------------------------------------------------------- feed

  /// `GET /api/posts/feed`
  Future<List<FeedPost>> feed({int skip = 0, int limit = 20}) async {
    final data = await _api.get(
      '/api/posts/feed',
      query: {'skip': skip, 'limit': limit},
    );
    return asJsonList(asJson(data)['posts']).map(FeedPost.fromJson).toList();
  }

  /// `POST /api/posts/{id}/like` — toggles; returns (liked, likes).
  Future<(bool, int)> toggleLike(String postId) async {
    final j = asJson(await _api.post('/api/posts/$postId/like'));
    return (boolean(j['liked']), integer(j['likes_count'] ?? j['likes']));
  }

  /// `GET /api/posts/{id}/like-status`
  Future<bool> likeStatus(String postId) async => boolean(
    asJson(await _api.get('/api/posts/$postId/like-status'))['liked'],
  );

  /// `GET /api/posts/{id}/comments`
  Future<List<PostComment>> comments(String postId) async {
    final data = await _api.get(
      '/api/posts/$postId/comments',
      query: {'limit': 50},
    );
    return asJsonList(
      asJson(data)['comments'],
    ).map(PostComment.fromJson).toList();
  }

  /// `POST /api/posts/{id}/comments`
  Future<void> addComment(String postId, String text) =>
      _api.post('/api/posts/$postId/comments', body: {'text': text});

  /// `DELETE /api/posts/{id}/comments/{commentId}`
  Future<void> deleteComment(String postId, String commentId) =>
      _api.delete('/api/posts/$postId/comments/$commentId');

  // ------------------------------------------------------ live darshan

  /// `GET /api/live-streams` (live and scheduled)
  Future<List<LiveStream>> liveStreams() async {
    final data = await _api.get('/api/live-streams', query: {'limit': 50});
    final list = asJsonList(
      asJson(data)['streams'],
    ).map(LiveStream.fromJson).toList();
    list.sort((a, b) {
      if (a.isLive != b.isLive) return a.isLive ? -1 : 1;
      final ta = a.scheduledAt ?? DateTime(2100);
      final tb = b.scheduledAt ?? DateTime(2100);
      return ta.compareTo(tb);
    });
    return list;
  }

  /// `GET /api/stream-reminders` → stream ids the user is reminded of.
  Future<Set<String>> reminders() async {
    final data = await _api.get('/api/stream-reminders');
    return {
      for (final r in asJsonList(asJson(data)['reminders']))
        str(r['stream_id']),
    };
  }

  /// `POST /api/stream-reminders`
  Future<void> remind(String streamId) =>
      _api.post('/api/stream-reminders', body: {'stream_id': streamId});

  /// `DELETE /api/stream-reminders/{id}`
  Future<void> unremind(String streamId) =>
      _api.delete('/api/stream-reminders/$streamId');

  // ------------------------------------------------------------- media

  /// `GET /api/video-library/categories`
  Future<List<LibraryCategory>> videoCategories() async {
    final data = asJson(await _api.get('/api/video-library/categories'));
    return [
      for (final c in asJsonList(data['data']))
        LibraryCategory(
          str(c['category']),
          str(c['label'], str(c['category'])),
          integer(c['count']),
        ),
    ];
  }

  /// `GET /api/video-library` → category → videos.
  Future<Map<String, List<BhaktiVideo>>> videos() async {
    final data = asJson(asJson(await _api.get('/api/video-library'))['data']);
    return {
      for (final e in data.entries)
        e.key: asJsonList(e.value).map(BhaktiVideo.fromJson).toList(),
    };
  }

  /// `GET /api/archive/library` → category → chants.
  Future<Map<String, List<AudioChant>>> chants() async {
    final data = asJson(asJson(await _api.get('/api/archive/library'))['data']);
    return {
      for (final e in data.entries)
        e.key: [
          for (final j in asJsonList(e.value)) AudioChant.fromJson(j, e.key),
        ],
    };
  }

  /// `GET /api/archive/play/{id}` → a playable mp3 URL.
  Future<String> chantUrl(String itemId) async {
    final j = asJson(await _api.get('/api/archive/play/$itemId'));
    final url = str(j['audio_url']);
    if (url.isEmpty) throw StateError('No recording found for this chant.');
    // archive.org file names often contain spaces.
    return url.contains(' ') ? Uri.encodeFull(url) : url;
  }

  // ----------------------------------------------------------- kundali

  /// `POST /api/astrology/birth-kundali`
  Future<Kundali> kundali(DateTime birth, BirthPlace place) async {
    final j = asJson(
      await _api.post(
        '/api/astrology/birth-kundali',
        body: {
          'datetime': isoWithOffset(birth),
          'latitude': place.lat,
          'longitude': place.lng,
        },
      ),
    );
    if (j['success'] == false || j['error'] != null) {
      throw StateError(str(j['error'], 'Could not prepare the kundali.'));
    }
    return Kundali.fromJson(j);
  }

  /// `POST /api/astrology/kundali-matching` — raw result (Prokerala).
  Future<Json> matching({
    required DateTime brideBirth,
    required BirthPlace bridePlace,
    required DateTime groomBirth,
    required BirthPlace groomPlace,
  }) async {
    final j = asJson(
      await _api.post(
        '/api/astrology/kundali-matching',
        body: {
          'bride_datetime': isoWithOffset(brideBirth),
          'bride_latitude': bridePlace.lat,
          'bride_longitude': bridePlace.lng,
          'groom_datetime': isoWithOffset(groomBirth),
          'groom_latitude': groomPlace.lat,
          'groom_longitude': groomPlace.lng,
        },
      ),
    );
    if (j['error'] != null) {
      throw StateError(
        'Kundali matching needs the astrology service, which isn’t '
        'reachable right now. Please try again later.',
      );
    }
    return j;
  }

  /// `GET /api/places/autocomplete?query=`
  Future<List<(String placeId, String name, String detail)>> searchPlaces(
    String q,
  ) async {
    final j = asJson(
      await _api.get('/api/places/autocomplete', query: {'query': q}),
    );
    return [
      for (final r in asJsonList(j['results']))
        (
          str(r['place_id']),
          str(r['main_text'], str(r['description'])),
          str(r['secondary_text']),
        ),
    ];
  }

  /// `GET /api/places/details/{id}`
  Future<BirthPlace> placeDetails(String placeId, String name) async {
    final raw = asJson(await _api.get('/api/places/details/$placeId'));
    final j = raw['data'] is Map ? asJson(raw['data']) : raw;
    return BirthPlace(
      str(j['formatted_address'], name),
      dbl(j['latitude'] ?? j['lat']),
      dbl(j['longitude'] ?? j['lng']),
    );
  }

  // ------------------------------------------------------------ reviews

  /// `GET /api/products/{id}/reviews`
  Future<ProductReviews> productReviews(String productId) async =>
      ProductReviews.fromJson(
        asJson(
          await _api.get(
            '/api/products/$productId/reviews',
            query: {'limit': 50},
          ),
        ),
      );

  /// `GET /api/products/{id}/can-review` → (canReview, reason).
  Future<(bool, String)> canReview(String productId) async {
    final j = asJson(await _api.get('/api/products/$productId/can-review'));
    return (boolean(j['can_review']), str(j['reason']));
  }

  /// `POST /api/products/{id}/reviews`
  Future<void> reviewProduct(String productId, int rating, String comment) =>
      _api.post(
        '/api/products/$productId/reviews',
        body: {'rating': rating, 'comment': comment},
      );

  /// `POST /api/reviews/{id}/helpful`
  Future<void> markHelpful(String reviewId) =>
      _api.post('/api/reviews/$reviewId/helpful');

  // ------------------------------------------------------------ uploads

  /// `POST /api/upload/image` → public URL of the stored image.
  Future<String> uploadImage(String path) async {
    final ext = path.split('.').last.toLowerCase();
    final type = switch (ext) {
      'png' => 'png',
      'gif' => 'gif',
      'webp' => 'webp',
      _ => 'jpeg',
    };
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        path,
        contentType: DioMediaType('image', type),
      ),
    });
    final j = asJson(await _api.post('/api/upload/image', body: form));
    final url = str(j['url'] ?? j['file_url']);
    final path0 = url.isNotEmpty ? url : '/api/uploads/${str(j['filename'])}';
    // Relative URLs are served by the API host.
    return path0.startsWith('http')
        ? path0
        : '${_api.dio.options.baseUrl}$path0';
  }
}

/// `2024-02-12T15:19:21+05:30` — the format the astrology API expects.
String isoWithOffset(DateTime t) {
  final local = t.toLocal();
  final off = local.timeZoneOffset;
  final sign = off.isNegative ? '-' : '+';
  final h = off.inHours.abs().toString().padLeft(2, '0');
  final m = (off.inMinutes.abs() % 60).toString().padLeft(2, '0');
  String two(int v) => v.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}'
      'T${two(local.hour)}:${two(local.minute)}:00$sign$h:$m';
}
