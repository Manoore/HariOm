import '../core/api/json.dart';

/// A priest's post in the spiritual feed (`/api/posts`).
class FeedPost {
  const FeedPost({
    required this.id,
    required this.content,
    this.priestId = '',
    this.priestName = '',
    this.imageUrl,
    this.likes = 0,
    this.comments = 0,
    this.createdAt,
  });

  final String id;
  final String priestId;
  final String priestName;
  final String content;
  final String? imageUrl;
  final int likes;
  final int comments;
  final DateTime? createdAt;

  FeedPost copyWith({int? likes, int? comments}) => FeedPost(
    id: id,
    priestId: priestId,
    priestName: priestName,
    content: content,
    imageUrl: imageUrl,
    likes: likes ?? this.likes,
    comments: comments ?? this.comments,
    createdAt: createdAt,
  );

  factory FeedPost.fromJson(Json j) => FeedPost(
    id: str(j['id']),
    priestId: str(j['priest_id']),
    priestName: str(j['priest_name']),
    content: str(j['content']),
    imageUrl: strOrNull(j['image_url']),
    // The feed uses `likes_count`; the priest's own list uses `likes`.
    likes: integer(j['likes_count'] ?? j['likes']),
    comments: integer(j['comments_count']),
    createdAt: date(j['created_at']),
  );
}

class PostComment {
  const PostComment({
    required this.id,
    required this.userName,
    required this.text,
    this.userId = '',
    this.createdAt,
  });

  final String id;
  final String userId;
  final String userName;
  final String text;
  final DateTime? createdAt;

  factory PostComment.fromJson(Json j) => PostComment(
    id: str(j['id']),
    userId: str(j['user_id']),
    userName: str(j['user_name'], 'Devotee'),
    text: str(j['text']),
    createdAt: date(j['created_at']),
  );
}

/// A live or scheduled stream (`/api/live-streams`, `/api/priest/streams`).
class LiveStream {
  const LiveStream({
    required this.id,
    required this.title,
    this.description = '',
    this.priestName = '',
    this.priestPhoto,
    this.status = 'scheduled',
    this.streamType = 'puja',
    this.scheduledAt,
    this.youtubeUrl = '',
    this.thumbnail,
    this.viewers = 0,
  });

  final String id;
  final String title;
  final String description;
  final String priestName;
  final String? priestPhoto;
  final String status;
  final String streamType;
  final DateTime? scheduledAt;
  final String youtubeUrl;
  final String? thumbnail;
  final int viewers;

  bool get isLive => status == 'live';
  bool get isEnded => status == 'ended';

  factory LiveStream.fromJson(Json j) {
    final videoId = str(j['youtube_video_id']);
    return LiveStream(
      id: str(j['id']),
      title: str(j['title'], 'Live darshan'),
      description: str(j['description']),
      priestName: str(j['priest_name']),
      priestPhoto: strOrNull(j['priest_photo']),
      status: str(j['status'], 'scheduled'),
      streamType: str(j['stream_type'], 'puja'),
      scheduledAt: date(j['scheduled_time'] ?? j['scheduled_at']),
      youtubeUrl: str(j['youtube_url']),
      thumbnail: videoId.isNotEmpty
          // maxresdefault (the server's choice) is missing for many videos.
          ? 'https://img.youtube.com/vi/$videoId/hqdefault.jpg'
          : strOrNull(j['thumbnail']),
      viewers: integer(j['viewer_count']),
    );
  }
}

/// A devotional video from the YouTube-backed library.
class BhaktiVideo {
  const BhaktiVideo({
    required this.videoId,
    required this.title,
    this.id = '',
    this.artist = '',
    this.duration = '',
    this.category = '',
    this.thumbnail,
  });

  final String id;
  final String videoId;
  final String title;
  final String artist;
  final String duration;
  final String category;
  final String? thumbnail;

  String get watchUrl => 'https://www.youtube.com/watch?v=$videoId';
  String get thumb =>
      thumbnail ?? 'https://img.youtube.com/vi/$videoId/hqdefault.jpg';

  factory BhaktiVideo.fromJson(Json j) => BhaktiVideo(
    id: str(j['id']),
    videoId: str(j['video_id']),
    title: str(j['title']),
    artist: str(j['artist']),
    duration: str(j['duration']),
    category: str(j['category']),
    thumbnail: strOrNull(j['thumbnail']),
  );
}

class LibraryCategory {
  const LibraryCategory(this.key, this.label, this.count);
  final String key;
  final String label;
  final int count;
}

/// A chant in the Internet Archive-backed audio library.
class AudioChant {
  const AudioChant({
    required this.id,
    required this.title,
    required this.category,
    this.searchQuery = '',
    this.dbId = '',
  });

  /// The library's `item_id` (used to resolve the stream URL).
  final String id;

  /// Mongo id, for admin edits.
  final String dbId;
  final String title;
  final String category;
  final String searchQuery;

  factory AudioChant.fromJson(Json j, [String? category]) => AudioChant(
    id: str(j['item_id'] ?? j['id']),
    dbId: str(j['item_id'] != null ? j['id'] : ''),
    title: str(j['title']),
    category: category ?? str(j['category']),
    searchQuery: str(j['search_query']),
  );
}

class ProductReview {
  const ProductReview({
    required this.id,
    required this.userName,
    required this.rating,
    this.comment = '',
    this.verified = false,
    this.helpful = 0,
    this.createdAt,
  });

  final String id;
  final String userName;
  final int rating;
  final String comment;
  final bool verified;
  final int helpful;
  final DateTime? createdAt;

  factory ProductReview.fromJson(Json j) => ProductReview(
    id: str(j['id']),
    userName: str(j['user_name'], 'Devotee'),
    rating: integer(j['rating']),
    comment: str(j['comment']),
    verified: boolean(j['is_verified_purchase']),
    helpful: integer(j['helpful_count']),
    createdAt: date(j['created_at']),
  );
}

class ProductReviews {
  const ProductReviews({
    required this.reviews,
    required this.total,
    required this.distribution,
    this.average = 0,
  });

  final List<ProductReview> reviews;
  final int total;

  /// Stars (1–5) → count.
  final Map<int, int> distribution;
  final double average;

  factory ProductReviews.fromJson(Json j) {
    final dist = <int, int>{};
    final summary = j['rating_summary'];
    if (summary is Map) {
      final counts = summary['distribution'] is Map
          ? summary['distribution'] as Map
          : summary;
      counts.forEach((k, v) {
        final star = int.tryParse(k.toString());
        if (star != null && star >= 1 && star <= 5) dist[star] = integer(v);
      });
    } else if (summary is List) {
      for (final e in asJsonList(summary)) {
        dist[integer(e['_id'] ?? e['rating'])] = integer(e['count']);
      }
    }
    final reviews = asJsonList(j['reviews']).map(ProductReview.fromJson);
    final total = integer(j['total'], reviews.length);
    var avg = dbl(asJson(j['product'])['rating']);
    if (avg == 0 && dist.isNotEmpty) {
      final n = dist.values.fold<int>(0, (a, b) => a + b);
      if (n > 0) {
        avg = dist.entries.fold<int>(0, (a, e) => a + e.key * e.value) / n;
      }
    }
    return ProductReviews(
      reviews: reviews.toList(),
      total: total,
      distribution: dist,
      average: avg,
    );
  }
}

/// A place picked for a birth chart.
class BirthPlace {
  const BirthPlace(this.name, this.lat, this.lng);
  final String name;
  final double lat;
  final double lng;
}

/// Planet → (rashi, degree) from the kundali endpoints.
class PlanetPosition {
  const PlanetPosition(this.planet, this.rashi, this.degree);
  final String planet;
  final String rashi;
  final double degree;
}

/// Birth chart summary, read from either Prokerala's response or the
/// backend's local Swiss Ephemeris fallback.
class Kundali {
  const Kundali({
    required this.ascendant,
    required this.moonSign,
    required this.nakshatra,
    required this.planets,
    this.sunSign = '',
    this.mangalDosha,
    this.yogas = const [],
    this.local = false,
  });

  final String ascendant;
  final String moonSign;
  final String sunSign;
  final String nakshatra;
  final List<PlanetPosition> planets;
  final String? mangalDosha;
  final List<String> yogas;
  final bool local;

  static const rashis = [
    'Aries',
    'Taurus',
    'Gemini',
    'Cancer',
    'Leo',
    'Virgo',
    'Libra',
    'Scorpio',
    'Sagittarius',
    'Capricorn',
    'Aquarius',
    'Pisces',
  ];

  factory Kundali.fromJson(Json raw) {
    // Prokerala wraps everything in `data`.
    final j = raw['data'] is Map ? asJson(raw['data']) : raw;
    final planets = <PlanetPosition>[];
    final p = j['planets'] ?? j['planet_positions'];
    if (p is Map) {
      p.forEach((k, v) {
        final m = asJson(v);
        planets.add(
          PlanetPosition(
            k.toString(),
            v is Map ? str(m['rashi'] ?? nameOf(m['rasi'])) : str(v),
            dbl(m['degree']),
          ),
        );
      });
    } else if (p is List) {
      for (final m in asJsonList(p)) {
        planets.add(
          PlanetPosition(
            str(m['name']),
            nameOf(m['rasi'] ?? m['rashi']),
            dbl(m['degree']),
          ),
        );
      }
    }
    final nd = asJson(j['nakshatra_details']);
    final md = j['mangal_dosha'];
    return Kundali(
      ascendant: nameOf(j['ascendant'] ?? nd['lagna'] ?? ''),
      moonSign: nameOf(j['moon_sign'] ?? nd['chandra_rasi'] ?? ''),
      sunSign: nameOf(j['sun_sign'] ?? nd['soorya_rasi'] ?? ''),
      nakshatra: nameOf(j['nakshatra'] ?? nd['nakshatra'] ?? ''),
      planets: planets,
      mangalDosha: md is Map ? strOrNull(md['description']) : null,
      yogas: [
        for (final y in asJsonList(j['yoga_details']))
          if (str(y['name']).isNotEmpty) str(y['name']),
      ],
      local: boolean(j['generated_locally']),
    );
  }
}
