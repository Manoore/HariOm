import '../../../core/api/json.dart';

enum UserRole {
  devotee('devotee'),
  priest('priest'),
  astrologer('astrologer'),
  shopOwner('shop_owner'),
  admin('admin'),
  superAdmin('super_admin');

  const UserRole(this.apiValue);
  final String apiValue;

  static UserRole fromApi(String? v) => UserRole.values.firstWhere(
        (r) => r.apiValue == v,
        orElse: () => UserRole.devotee,
      );

  bool get isAdmin => this == admin || this == superAdmin;

  /// Roles a user may pick when signing up (matches AuthScreen.js).
  static const selfRegistrable = [devotee, priest, astrologer, shopOwner];
}

/// User record returned by `/api/auth/firebase-sync` and `/api/auth/me`.
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.role,
    this.email,
    this.phone,
    this.photoUrl,
    this.firebaseUid,
    this.city,
    this.address,
    this.pincode,
    this.gotra,
    this.nakshatra,
    this.profileCompleted = false,
  });

  final String id;
  final String name;
  final UserRole role;
  final String? email;
  final String? phone;
  final String? photoUrl;
  final String? firebaseUid;
  final String? city;
  final String? address;
  final String? pincode;
  final String? gotra;
  final String? nakshatra;
  final bool profileCompleted;

  factory AppUser.fromJson(Json j) => AppUser(
        id: str(j['id']),
        name: str(j['name'], 'Devotee'),
        role: UserRole.fromApi(strOrNull(j['role'])),
        email: strOrNull(j['email']),
        phone: strOrNull(j['phone']),
        photoUrl: strOrNull(j['photo_url'] ?? j['profile_photo']),
        firebaseUid: strOrNull(j['firebase_uid']),
        city: strOrNull(j['city']),
        address: strOrNull(j['address']),
        pincode: strOrNull(j['pincode']),
        gotra: strOrNull(j['gotra']),
        nakshatra: strOrNull(j['nakshatra']),
        profileCompleted: boolean(j['profile_completed']),
      );
}

/// Identity from the auth provider (Firebase), before backend sync.
class AuthIdentity {
  const AuthIdentity({
    required this.uid,
    this.email,
    this.displayName,
    this.photoUrl,
    this.phoneNumber,
  });

  final String uid;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final String? phoneNumber;
}
