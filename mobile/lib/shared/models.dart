// Entity models shared across roles. Field names follow the JSON returned by
// the FastAPI routers (see comments on each class for the source endpoint).
import '../core/api/json.dart';

/// `GET /api/priests` items (`backend/routes/priests_new.py`).
class Priest {
  const Priest({
    required this.id,
    required this.userId,
    required this.name,
    this.specializations = const [],
    this.languages = const [],
    this.experienceYears = 0,
    this.services = const [],
    this.bio = '',
    this.rating = 0,
    this.totalReviews = 0,
    this.isVerified = false,
    this.city = '',
    this.state = '',
    this.photo,
  });

  final String id;
  final String userId;
  final String name;
  final List<String> specializations;
  final List<String> languages;
  final int experienceYears;
  final List<PriestService> services;
  final String bio;
  final double rating;
  final int totalReviews;
  final bool isVerified;
  final String city;
  final String state;
  final String? photo;

  String get location => [city, state].where((s) => s.isNotEmpty).join(', ');

  factory Priest.fromJson(Json j) => Priest(
        id: str(j['id']),
        userId: str(j['user_id']),
        name: str(j['user_name'] ?? j['name'], 'Priest'),
        specializations: strList(j['specializations']),
        languages: strList(j['languages']),
        experienceYears: integer(j['experience_years']),
        services: asJsonList(j['services']).map(PriestService.fromJson).toList(),
        bio: str(j['bio']),
        rating: dbl(j['rating']),
        totalReviews: integer(j['total_reviews']),
        isVerified: boolean(j['is_verified']),
        city: str(j['city']),
        state: str(j['state']),
        photo: strOrNull(j['profile_photo'] ?? j['photo_url']),
      );
}

/// Priest service (`/api/priests` embedded, `/api/priest/services`).
class PriestService {
  const PriestService({
    required this.id,
    required this.name,
    required this.price,
    this.description = '',
    this.duration = '',
    this.durationMinutes = 60,
    this.category = 'general',
    this.locationType = 'online',
    this.samagri = const [],
  });

  final String id;
  final String name;
  final double price;
  final String description;
  final String duration;
  final int durationMinutes;
  final String category;
  final String locationType;
  final List<String> samagri;

  factory PriestService.fromJson(Json j) => PriestService(
        id: str(j['id']),
        name: str(j['name']),
        price: dbl(j['price']),
        description: str(j['description']),
        duration: str(j['duration']),
        durationMinutes: integer(j['duration_minutes'], 60),
        category: str(j['category'], 'general'),
        locationType: str(j['location_type'], 'online'),
        samagri: strList(j['samagri_list']),
      );

  Json toJson() => {
        'name': name,
        'description': description,
        'price': price,
        'duration': duration,
        'duration_minutes': durationMinutes,
        'category': category,
        'location_type': locationType,
        'samagri_list': samagri,
      };
}

/// `GET /api/priests/{id}/available-slots` → `slots[]`.
class TimeSlot {
  const TimeSlot(this.start, this.end);
  final String start;
  final String end;

  factory TimeSlot.fromJson(Json j) =>
      TimeSlot(str(j['start']), str(j['end']));

  String get label => '$start – $end';
}

/// Booking, as returned by `GET /api/bookings` (devotee) and
/// `GET /api/priest/bookings` (priest; has user_name/user_phone).
class Booking {
  const Booking({
    required this.id,
    required this.serviceName,
    required this.price,
    required this.status,
    this.priestId = '',
    this.priestName = '',
    this.userName = '',
    this.userPhone,
    this.bookingDate,
    this.bookingType = 'online',
    this.slotStart,
    this.slotEnd,
    this.address,
    this.notes,
    this.samagri = const [],
  });

  final String id;
  final String serviceName;
  final double price;
  final String status;
  final String priestId;
  final String priestName;
  final String userName;
  final String? userPhone;
  final DateTime? bookingDate;
  final String bookingType;
  final String? slotStart;
  final String? slotEnd;
  final String? address;
  final String? notes;
  final List<String> samagri;

  factory Booking.fromJson(Json j) => Booking(
        id: str(j['id']),
        serviceName: str(j['service_name'], 'Puja'),
        price: dbl(j['price']),
        status: str(j['status'], 'pending'),
        priestId: str(j['priest_id']),
        priestName: str(j['priest_name']),
        userName: str(j['user_name']),
        userPhone: strOrNull(j['user_phone']),
        bookingDate: localDate(j['booking_date']),
        bookingType: str(j['booking_type'], 'online'),
        slotStart: strOrNull(j['slot_start']),
        slotEnd: strOrNull(j['slot_end']),
        address: strOrNull(j['address']),
        notes: strOrNull(j['notes']),
        samagri: strList(j['samagri_list']),
      );
}

/// `GET /api/products` items (`backend/routes/shop.py` marketplace router)
/// and `GET /api/shop/my-products` / `inventory`.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.price,
    this.description = '',
    this.category = '',
    this.stock = 0,
    this.images = const [],
    this.shopName = '',
    this.shopId = '',
    this.rating = 0,
  });

  final String id;
  final String name;
  final double price;
  final String description;
  final String category;
  final int stock;
  final List<String> images;
  final String shopName;
  final String shopId;
  final double rating;

  String? get image => images.isEmpty ? null : images.first;

  factory Product.fromJson(Json j) => Product(
        id: str(j['id']),
        name: str(j['name']),
        price: dbl(j['price']),
        description: str(j['description']),
        category: str(j['category']),
        stock: integer(j['stock']),
        images: strList(j['images']),
        shopName: str(j['shop_name']),
        shopId: str(j['shop_id']),
        rating: dbl(j['rating']),
      );
}

/// `GET /api/cart` items.
class CartItem {
  const CartItem({
    required this.productId,
    required this.name,
    required this.price,
    required this.quantity,
    this.image,
    this.stock = 0,
  });

  final String productId;
  final String name;
  final double price;
  final int quantity;
  final String? image;
  final int stock;

  double get subtotal => price * quantity;

  factory CartItem.fromJson(Json j) => CartItem(
        productId: str(j['product_id']),
        name: str(j['name']),
        price: dbl(j['price']),
        quantity: integer(j['quantity'], 1),
        image: strOrNull(j['image']),
        stock: integer(j['stock']),
      );
}

class Cart {
  const Cart(this.items, this.total);
  final List<CartItem> items;
  final double total;

  factory Cart.fromJson(Json j) => Cart(
        asJsonList(j['items']).map(CartItem.fromJson).toList(),
        dbl(j['total']),
      );
}

/// Order (`GET /api/orders` for devotees, `GET /api/shop/orders` for shops).
class Order {
  const Order({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.total,
    this.items = const [],
    this.paymentStatus = '',
    this.customerName = '',
    this.customerPhone = '',
    this.shippingAddress = '',
    this.trackingLink,
    this.createdAt,
  });

  final String id;
  final String orderNumber;
  final String status;
  final double total;
  final List<Json> items;
  final String paymentStatus;
  final String customerName;
  final String customerPhone;
  final String shippingAddress;
  final String? trackingLink;
  final DateTime? createdAt;

  factory Order.fromJson(Json j) => Order(
        id: str(j['id']),
        orderNumber: str(j['order_number']),
        status: str(j['status'], 'pending'),
        total: dbl(j['total_amount'] ?? j['shop_total'] ?? j['total']),
        items: asJsonList(j['items']),
        paymentStatus: str(j['payment_status']),
        customerName: str(j['customer_name']),
        customerPhone: str(j['customer_phone']),
        shippingAddress: str(j['shipping_address']),
        trackingLink: strOrNull(j['tracking_link']),
        createdAt: date(j['created_at']),
      );

  String get itemSummary => items
      .map((i) => '${str(i['name'])} × ${integer(i['quantity'], 1)}')
      .join(', ');
}

/// Order statuses accepted by `PUT /api/orders/{id}/status`.
const orderStatuses = [
  'pending',
  'paid',
  'received',
  'accepted',
  'processing',
  'shipping',
  'delivered',
  'cancelled',
];

/// `GET /api/astrologers/available` items (`video_consultation.py`).
class Astrologer {
  const Astrologer({
    required this.id,
    required this.userId,
    required this.name,
    required this.ratePerMinute,
    this.photo,
    this.specializations = const [],
    this.languages = const [],
    this.experienceYears = 0,
    this.totalConsultations = 0,
    this.rating = 0,
  });

  final String id;
  final String userId;
  final String name;
  final double ratePerMinute;
  final String? photo;
  final List<String> specializations;
  final List<String> languages;
  final int experienceYears;
  final int totalConsultations;
  final double rating;

  factory Astrologer.fromJson(Json j) => Astrologer(
        id: str(j['id']),
        userId: str(j['user_id']),
        name: str(j['name'], 'Astrologer'),
        ratePerMinute: dbl(j['rate_per_minute'], 10),
        photo: strOrNull(j['profile_photo']),
        specializations: strList(j['specializations']),
        languages: strList(j['languages']),
        experienceYears: integer(j['experience_years']),
        totalConsultations: integer(j['total_consultations']),
        rating: dbl(j['avg_rating']),
      );
}

/// `GET /api/wallet`.
class Wallet {
  const Wallet({
    this.balance = 0,
    this.freeMinutes = 0,
    this.totalRecharged = 0,
    this.totalSpent = 0,
  });
  final double balance;
  final int freeMinutes;
  final double totalRecharged;
  final double totalSpent;

  factory Wallet.fromJson(Json j) => Wallet(
        balance: dbl(j['balance']),
        freeMinutes: integer(j['free_minutes']),
        totalRecharged: dbl(j['total_recharged']),
        totalSpent: dbl(j['total_spent']),
      );
}

/// Vedic class (`GET /api/classes`, `/api/priest/classes`).
class VedicClass {
  const VedicClass({
    required this.id,
    required this.title,
    this.description = '',
    this.category = 'General',
    this.priestId = '',
    this.priestName = '',
    this.scheduleTime,
    this.durationMinutes = 60,
    this.price = 0,
    this.isFree = true,
    this.maxStudents = 50,
    this.enrolledCount = 0,
    this.availableSlots = 0,
    this.meetingLink = '',
    this.frequency = 'one_time',
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final String priestId;
  final String priestName;
  final DateTime? scheduleTime;
  final int durationMinutes;
  final double price;
  final bool isFree;
  final int maxStudents;
  final int enrolledCount;
  final int availableSlots;
  final String meetingLink;
  final String frequency;

  factory VedicClass.fromJson(Json j) {
    final price = dbl(j['price']);
    final max = integer(j['max_students'], 50);
    final enrolled = integer(j['enrolled_count']);
    return VedicClass(
      id: str(j['id']),
      title: str(j['title'], 'Vedic Class'),
      description: str(j['description']),
      category: str(j['category'], 'General'),
      priestId: str(j['priest_id']),
      priestName: str(j['priest_name']),
      scheduleTime: date(j['schedule_time']),
      durationMinutes: integer(j['duration_minutes'], 60),
      price: price,
      isFree: j['is_free'] == null ? price == 0 : boolean(j['is_free']),
      maxStudents: max,
      enrolledCount: enrolled,
      availableSlots: integer(j['available_slots'], max - enrolled),
      meetingLink: str(j['meeting_link']),
      frequency: str(j['frequency'], 'one_time'),
    );
  }
}

/// `GET /api/notifications` items.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    this.type,
    this.isRead = false,
    this.createdAt,
  });

  final String id;
  final String title;
  final String message;
  final String? type;
  final bool isRead;
  final DateTime? createdAt;

  factory AppNotification.fromJson(Json j) => AppNotification(
        id: str(j['id']),
        title: str(j['title'], 'Notification'),
        message: str(j['message']),
        type: strOrNull(j['type']),
        isRead: boolean(j['is_read']),
        createdAt: date(j['created_at']),
      );
}

/// `GET /api/chat/rooms` items.
class ChatRoom {
  const ChatRoom({
    required this.id,
    required this.otherName,
    required this.otherRole,
    this.context = '',
    this.isActive = true,
    this.unread = 0,
    this.lastMessage,
    this.lastMessageAt,
  });

  final String id;
  final String otherName;
  final String otherRole;
  final String context;
  final bool isActive;
  final int unread;
  final String? lastMessage;
  final DateTime? lastMessageAt;

  factory ChatRoom.fromJson(Json j) {
    final other = asJson(j['other_participant']);
    final last = asJson(j['last_message']);
    return ChatRoom(
      id: str(j['id']),
      otherName: str(other['name'], 'User'),
      otherRole: str(other['role']),
      context: str(j['context']),
      isActive: boolean(j['is_active'], true) && !boolean(j['chat_expired']),
      unread: integer(j['unread_count']),
      lastMessage: strOrNull(last['content']),
      lastMessageAt: date(j['last_message_at']),
    );
  }
}

/// `GET /api/chat/rooms/{id}/messages` items.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.content,
    this.createdAt,
  });

  final String id;
  final String senderId;
  final String senderName;
  final String content;
  final DateTime? createdAt;

  factory ChatMessage.fromJson(Json j) => ChatMessage(
        id: str(j['id']),
        senderId: str(j['sender_id']),
        senderName: str(j['sender_name'], 'User'),
        content: str(j['content']),
        createdAt: date(j['created_at']),
      );
}

/// `GET /api/temples/list` items.
class Temple {
  const Temple({
    required this.id,
    required this.name,
    this.deity = '',
    this.city = '',
    this.state = '',
    this.description = '',
    this.story = '',
    this.visitingGuide = '',
    this.architecture = '',
    this.mentionInScripture = '',
    this.image,
  });

  final String id;
  final String name;
  final String deity;
  final String city;
  final String state;

  /// Overview (`info` on the API).
  final String description;
  final String story;
  final String visitingGuide;
  final String architecture;
  final String mentionInScripture;
  final String? image;

  bool get hasDetails => [
    description,
    story,
    visitingGuide,
    architecture,
    mentionInScripture,
  ].any((s) => s.trim().isNotEmpty);

  factory Temple.fromJson(Json j) => Temple(
    id: str(j['id'] ?? j['_id']),
    name: str(j['name']),
    deity: str(j['deity'] ?? j['main_deity']),
    city: str(j['city'] ?? j['location']),
    state: str(j['state']),
    description: str(j['info'] ?? j['description']),
    story: str(j['story']),
    visitingGuide: str(j['visiting_guide']),
    architecture: str(j['architecture']),
    mentionInScripture: str(j['mention_in_scripture']),
    image: strOrNull(j['image_url'] ?? j['image']),
  );
}

/// A name with a count, e.g. a state or deity filter (`/api/temples/states`).
class NamedCount {
  const NamedCount(this.name, this.count);
  final String name;
  final int count;

  factory NamedCount.fromJson(Json j) =>
      NamedCount(str(j['name']), integer(j['count']));
}

/// Scripture metadata (`GET /api/scriptures`, `/api/scriptures/{id}`).
class Scripture {
  const Scripture({
    required this.id,
    required this.name,
    this.nameHindi = '',
    this.description = '',
    this.category = '',
    this.totalVerses = 0,
    this.sections = const [],
  });

  final String id;
  final String name;
  final String nameHindi;
  final String description;

  /// `veda` or `itihasa`.
  final String category;
  final int totalVerses;
  final List<ScriptureSection> sections;

  factory Scripture.fromJson(Json j) => Scripture(
    id: str(j['scripture_id'] ?? j['id']),
    name: str(j['name']),
    nameHindi: str(j['name_hindi']),
    description: str(j['description']),
    category: str(j['category']),
    totalVerses: integer(j['total_verses']),
    sections: asJsonList(j['sections']).map(ScriptureSection.fromJson).toList(),
  );
}

class ScriptureSection {
  const ScriptureSection({
    required this.number,
    required this.name,
    this.nameHindi = '',
    this.type = 'section',
    this.verseCount = 0,
  });

  final int number;
  final String name;
  final String nameHindi;

  /// chapter, kanda, mandala, book…
  final String type;
  final int verseCount;

  factory ScriptureSection.fromJson(Json j) => ScriptureSection(
    number: integer(j['section_num']),
    name: str(j['section_name'], 'Section ${integer(j['section_num'])}'),
    nameHindi: str(j['section_name_hindi']),
    type: str(j['section_type'], 'section'),
    verseCount: integer(j['verse_count']),
  );
}

/// One verse (`scripture_verses` collection).
class Verse {
  const Verse({
    required this.scriptureId,
    required this.text,
    this.scriptureName = '',
    this.sectionNum = 0,
    this.sectionName = '',
    this.verseNum = 0,
    this.sargaNum = 0,
    this.chapterNum = 0,
    this.suktaNum = 0,
    this.verseType = '',
    this.translations = const {},
    this.commentaries = const {},
  });

  final String scriptureId;
  final String scriptureName;
  final int sectionNum;
  final String sectionName;
  final int verseNum;
  final int sargaNum;
  final int chapterNum;
  final int suktaNum;
  final String verseType;
  final String text;

  /// Author/translator → text.
  final Map<String, String> translations;
  final Map<String, String> commentaries;

  /// "Sarga 3, Verse 12", "Sukta 4", "Verse 7"… (same rules as the web).
  String get reference {
    final parts = <String>[
      if (sargaNum > 0) 'Sarga $sargaNum',
      if (chapterNum > 0) 'Ch $chapterNum',
      if (suktaNum > 0) 'Sukta $suktaNum',
      if (verseNum > 0) 'Verse $verseNum',
    ];
    return parts.join(', ');
  }

  static Map<String, String> _texts(Object? v) {
    final out = <String, String>{};
    asJson(v).forEach((k, val) {
      final t = val is Map
          ? str(val['text'] ?? val.values.join('\n'))
          : str(val);
      if (t.trim().isNotEmpty) out[k] = t.trim();
    });
    return out;
  }

  factory Verse.fromJson(Json j) => Verse(
    scriptureId: str(j['scripture_id']),
    scriptureName: str(j['scripture_name']),
    sectionNum: integer(j['section_num']),
    sectionName: str(j['section_name']),
    verseNum: integer(j['verse_num']),
    sargaNum: integer(j['sarga_num']),
    chapterNum: integer(j['chapter_num']),
    suktaNum: integer(j['sukta_num']),
    verseType: str(j['verse_type']),
    text: str(j['text']).trim(),
    translations: _texts(j['translations']),
    commentaries: _texts(j['commentaries']),
  );
}

/// A page of verses from `/api/scriptures/{id}/sections/{n}`.
class VersePage {
  const VersePage({
    required this.verses,
    required this.total,
    required this.hasMore,
  });
  final List<Verse> verses;
  final int total;
  final bool hasMore;
}
