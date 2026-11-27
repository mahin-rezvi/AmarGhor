import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';

import 'http_adapter_stub.dart'
    if (dart.library.js_interop) 'http_adapter_web.dart' as web_adapter;

typedef Json = Map<String, dynamic>;

Json _json(Object? value) => Map<String, dynamic>.from(value as Map);
int _int(Object? value, [int fallback = 0]) =>
    value is num ? value.toInt() : fallback;
String _str(Object? value, [String fallback = '']) =>
    value?.toString() ?? fallback;
DateTime? _date(Object? value) =>
    value == null ? null : DateTime.tryParse(value.toString());

class Property {
  const Property({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.title,
    required this.description,
    required this.division,
    required this.district,
    required this.city,
    required this.thana,
    required this.area,
    required this.neighborhood,
    required this.propertyType,
    required this.category,
    required this.rent,
    required this.advance,
    required this.deposit,
    required this.serviceCharge,
    required this.electricityCharge,
    required this.gasCharge,
    required this.waterCharge,
    required this.otherCharges,
    required this.beds,
    required this.baths,
    required this.sqft,
    required this.balconies,
    required this.floorNumber,
    required this.furnishing,
    required this.facilities,
    required this.images,
    required this.videos,
    required this.verified,
    required this.ownerVerified,
    required this.featured,
    required this.available,
    required this.status,
    required this.views,
    required this.createdAt,
    this.publicAddress,
    this.latitude,
    this.longitude,
    this.availableFrom,
    this.moderationNote,
  });

  final int id,
      ownerId,
      rent,
      advance,
      serviceCharge,
      beds,
      baths,
      sqft,
      balconies,
      views;
  final int? deposit,
      electricityCharge,
      gasCharge,
      waterCharge,
      otherCharges,
      floorNumber;
  final String ownerName,
      title,
      description,
      division,
      district,
      city,
      thana,
      area,
      neighborhood;
  final String propertyType, category, furnishing, status;
  final String? publicAddress, moderationNote;
  final double? latitude, longitude;
  final List<String> facilities, images, videos;
  final bool verified, ownerVerified, featured, available;
  final DateTime? availableFrom, createdAt;

  factory Property.fromJson(Json j) => Property(
        id: _int(j['id']),
        ownerId: _int(j['owner_id']),
        ownerName: _str(j['owner_name']),
        title: _str(j['title']),
        description: _str(j['description']),
        division: _str(j['division']),
        district: _str(j['district']),
        city: _str(j['city']),
        thana: _str(j['thana']),
        area: _str(j['area']),
        neighborhood: _str(j['neighborhood']),
        propertyType: _str(j['property_type'], 'Apartment'),
        category: _str(j['category'], 'Family'),
        rent: _int(j['rent_bdt']),
        advance: _int(j['advance_bdt']),
        deposit: j['deposit_bdt'] == null ? null : _int(j['deposit_bdt']),
        serviceCharge: _int(j['service_charge_bdt']),
        electricityCharge: j['electricity_charge_bdt'] == null
            ? null
            : _int(j['electricity_charge_bdt']),
        gasCharge:
            j['gas_charge_bdt'] == null ? null : _int(j['gas_charge_bdt']),
        waterCharge:
            j['water_charge_bdt'] == null ? null : _int(j['water_charge_bdt']),
        otherCharges: j['other_charges_bdt'] == null
            ? null
            : _int(j['other_charges_bdt']),
        beds: _int(j['bedrooms']),
        baths: _int(j['bathrooms']),
        sqft: _int(j['floor_area_sqft']),
        balconies: _int(j['balconies']),
        floorNumber: j['floor_number'] == null ? null : _int(j['floor_number']),
        furnishing: _str(j['furnishing'], 'Unfurnished'),
        facilities: List<String>.from(j['facilities'] ?? const []),
        images: List<String>.from(j['images'] ?? const []),
        videos: List<String>.from(j['videos'] ?? const []),
        verified: j['verified'] == true,
        ownerVerified: j['owner_verified'] == true,
        featured: j['featured'] == true,
        available: j['is_available'] == true,
        status: _str(j['status']),
        views: _int(j['views']),
        createdAt: _date(j['created_at']),
        publicAddress: j['public_address']?.toString(),
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        availableFrom: _date(j['available_from']),
        moderationNote: j['moderation_note']?.toString(),
      );
}

class PropertyPage {
  const PropertyPage(
      {required this.items,
      required this.total,
      required this.page,
      required this.pageSize});
  final List<Property> items;
  final int total, page, pageSize;
  factory PropertyPage.fromJson(Json j) => PropertyPage(
        items: (j['items'] as List)
            .map((item) => Property.fromJson(_json(item)))
            .toList(),
        total: _int(j['total']),
        page: _int(j['page'], 1),
        pageSize: _int(j['page_size'], 12),
      );
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.roles,
    required this.phoneVerified,
    required this.emailVerified,
    required this.identityVerified,
    required this.active,
    required this.language,
    required this.preferences,
    required this.createdAt,
    this.email,
    this.picture,
  });
  final int id;
  final String name, phone, role, language;
  final String? email, picture;
  final List<String> roles;
  final bool phoneVerified, emailVerified, identityVerified, active;
  final Json preferences;
  final DateTime? createdAt;
  factory UserProfile.fromJson(Json j) => UserProfile(
        id: _int(j['id']),
        name: _str(j['full_name']),
        phone: _str(j['phone']),
        email: j['email']?.toString(),
        picture: j['profile_picture_url']?.toString(),
        role: _str(j['role'], 'tenant'),
        roles: List<String>.from(j['roles'] ?? <String>[j['role'] ?? 'tenant']),
        phoneVerified: j['phone_verified'] == true,
        emailVerified: j['email_verified'] == true,
        identityVerified: j['identity_verified'] == true,
        active: j['is_active'] != false,
        language: _str(j['preferred_language'], 'en'),
        preferences:
            _json(j['notification_preferences'] ?? <String, dynamic>{}),
        createdAt: _date(j['created_at']),
      );
}

class OwnerProfile {
  const OwnerProfile({
    required this.userId,
    required this.about,
    required this.preferredContact,
    this.publicPhone,
    this.publicEmail,
    this.whatsapp,
    this.publicAddress,
    this.city,
    this.website,
  });
  final int userId;
  final String about, preferredContact;
  final String? publicPhone,
      publicEmail,
      whatsapp,
      publicAddress,
      city,
      website;

  factory OwnerProfile.fromJson(Json json) => OwnerProfile(
        userId: _int(json['user_id']),
        about: _str(json['about']),
        publicPhone: json['public_phone']?.toString(),
        publicEmail: json['public_email']?.toString(),
        whatsapp: json['whatsapp']?.toString(),
        publicAddress: json['public_address']?.toString(),
        city: json['city']?.toString(),
        website: json['website']?.toString(),
        preferredContact: _str(json['preferred_contact'], 'messages'),
      );
}

class CompanyProfile {
  const CompanyProfile({
    required this.userId,
    required this.businessName,
    required this.contactName,
    required this.city,
    required this.serviceAreas,
    required this.description,
    this.legalName,
    this.registrationNumber,
    this.publicPhone,
    this.publicEmail,
    this.website,
    this.officeAddress,
    this.logoUrl,
    this.foundedYear,
  });
  final int userId;
  final String businessName, contactName, city, description;
  final String? legalName,
      registrationNumber,
      publicPhone,
      publicEmail,
      website,
      officeAddress,
      logoUrl;
  final int? foundedYear;
  final List<String> serviceAreas;

  factory CompanyProfile.fromJson(Json json) => CompanyProfile(
        userId: _int(json['user_id']),
        businessName: _str(json['business_name']),
        legalName: json['legal_name']?.toString(),
        registrationNumber: json['registration_number']?.toString(),
        contactName: _str(json['contact_name']),
        publicPhone: json['public_phone']?.toString(),
        publicEmail: json['public_email']?.toString(),
        website: json['website']?.toString(),
        officeAddress: json['office_address']?.toString(),
        city: _str(json['city']),
        serviceAreas: List<String>.from(json['service_areas'] ?? const []),
        description: _str(json['description']),
        logoUrl: json['logo_url']?.toString(),
        foundedYear:
            json['founded_year'] == null ? null : _int(json['founded_year']),
      );
}

class PublicCompany {
  const PublicCompany({
    required this.userId,
    required this.businessName,
    required this.description,
    required this.city,
    required this.serviceAreas,
    required this.activeListingCount,
    this.publicPhone,
    this.publicEmail,
    this.website,
    this.officeAddress,
    this.logoUrl,
    this.foundedYear,
  });

  final int userId, activeListingCount;
  final String businessName, description, city;
  final List<String> serviceAreas;
  final String? publicPhone, publicEmail, website, officeAddress, logoUrl;
  final int? foundedYear;

  factory PublicCompany.fromJson(Json json) => PublicCompany(
        userId: _int(json['user_id']),
        businessName: _str(json['business_name']),
        description: _str(json['description']),
        city: _str(json['city']),
        serviceAreas: List<String>.from(json['service_areas'] ?? const []),
        publicPhone: json['public_phone']?.toString(),
        publicEmail: json['public_email']?.toString(),
        website: json['website']?.toString(),
        officeAddress: json['office_address']?.toString(),
        logoUrl: json['logo_url']?.toString(),
        foundedYear:
            json['founded_year'] == null ? null : _int(json['founded_year']),
        activeListingCount: _int(json['active_listing_count']),
      );
}

class CompanyDirectoryPage {
  const CompanyDirectoryPage({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  final List<PublicCompany> items;
  final int total, page, pageSize;

  factory CompanyDirectoryPage.fromJson(Json json) => CompanyDirectoryPage(
        items: (json['items'] as List)
            .map((item) => PublicCompany.fromJson(_json(item)))
            .toList(),
        total: _int(json['total']),
        page: _int(json['page'], 1),
        pageSize: _int(json['page_size'], 12),
      );
}

class Session {
  const Session(
      {required this.accessToken, required this.user, this.refreshToken});
  final String accessToken;
  final String? refreshToken;
  final UserProfile user;
  String get name => user.name;
  String get role => user.role;
  factory Session.fromJson(Json j) => Session(
        accessToken: _str(j['access_token']),
        refreshToken: j['refresh_token']?.toString(),
        user: UserProfile.fromJson(_json(j['user'])),
      );
}

class Conversation {
  const Conversation(
      {required this.id,
      required this.listingId,
      required this.title,
      required this.otherName,
      required this.updatedAt});
  final int id, listingId;
  final String title, otherName;
  final DateTime? updatedAt;
  factory Conversation.fromJson(Json j) => Conversation(
        id: _int(j['id']),
        listingId: _int(j['listing_id']),
        title: _str(j['listing_title'], 'Property inquiry'),
        otherName: _str(j['other_party_name'], 'AmarGhor member'),
        updatedAt: _date(j['updated_at']),
      );
}

class ChatMessage {
  const ChatMessage(
      {required this.id,
      required this.conversationId,
      required this.senderId,
      required this.body,
      required this.createdAt,
      this.readAt});
  final int id, conversationId, senderId;
  final String body;
  final DateTime? createdAt, readAt;
  factory ChatMessage.fromJson(Json j) => ChatMessage(
        id: _int(j['id']),
        conversationId: _int(j['conversation_id']),
        senderId: _int(j['sender_id']),
        body: _str(j['body']),
        createdAt: _date(j['created_at']),
        readAt: _date(j['read_at']),
      );
}

class VisitRequest {
  const VisitRequest(
      {required this.id,
      required this.listingId,
      required this.tenantId,
      required this.ownerId,
      required this.visitAt,
      required this.status,
      this.note});
  final int id, listingId, tenantId, ownerId;
  final DateTime? visitAt;
  final String status;
  final String? note;
  factory VisitRequest.fromJson(Json j) => VisitRequest(
        id: _int(j['id']),
        listingId: _int(j['listing_id']),
        tenantId: _int(j['tenant_id']),
        ownerId: _int(j['owner_id']),
        visitAt: _date(j['visit_at']),
        status: _str(j['status']),
        note: j['note']?.toString(),
      );
}

class Notice {
  const Notice(
      {required this.id,
      required this.kind,
      required this.title,
      required this.body,
      required this.createdAt,
      required this.readAt,
      required this.payload});
  final int id;
  final String kind, title, body;
  final DateTime? createdAt, readAt;
  final Json payload;
  factory Notice.fromJson(Json j) => Notice(
        id: _int(j['id']),
        kind: _str(j['kind']),
        title: _str(j['title']),
        body: _str(j['body']),
        createdAt: _date(j['created_at']),
        readAt: _date(j['read_at']),
        payload: _json(j['payload'] ?? <String, dynamic>{}),
      );
}

class ApiError implements Exception {
  const ApiError(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class AmarGhorApi {
  AmarGhorApi({Dio? dio, FlutterSecureStorage? secureStorage})
      : _storage = secureStorage ?? const FlutterSecureStorage() {
    final configured = const String.fromEnvironment('API_BASE_URL',
            defaultValue: 'http://localhost:8000')
        .replaceFirst(RegExp(r'/+$'), '');
    final root =
        configured.endsWith('/api/v1') ? configured : '$configured/api/v1';
    _dio = dio ??
        Dio(BaseOptions(
          baseUrl: root,
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 20),
          sendTimeout: const Duration(seconds: 30),
          headers: const {'Accept': 'application/json'},
        ));
    if (dio == null) web_adapter.configure(_dio);
    _dio.interceptors.add(InterceptorsWrapper(onError: _onError));
  }

  static const googleMapsApiKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY');
  static const googleOAuthClientId =
      String.fromEnvironment('GOOGLE_OAUTH_CLIENT_ID');
  static const _refreshKey = 'amargor.refresh_token';
  final FlutterSecureStorage _storage;
  late final Dio _dio;
  String? _accessToken;
  String? _refreshToken;
  Future<Session?>? _refreshing;
  String get baseUrl => _dio.options.baseUrl;
  String? get accessToken => _accessToken;

  Options get _auth => Options(
      headers: _accessToken == null
          ? const {}
          : {'Authorization': 'Bearer $_accessToken'});
  Json _body(Object? value) => _json(value);
  List<T> _list<T>(Object? value, T Function(Json) parse) =>
      (value as List).map((e) => parse(_json(e))).toList();

  Future<void> _onError(
      DioException error, ErrorInterceptorHandler handler) async {
    final request = error.requestOptions;
    if (error.response?.statusCode != 401 ||
        request.extra['retried'] == true ||
        request.extra['skipRefresh'] == true ||
        request.path.endsWith('/auth/refresh')) {
      handler.next(error);
      return;
    }
    try {
      final session = await refresh();
      if (session == null) {
        handler.next(error);
        return;
      }
      final retried = request.copyWith(
        headers: {
          ...request.headers,
          'Authorization': 'Bearer ${session.accessToken}'
        },
        extra: {...request.extra, 'retried': true},
      );
      handler.resolve(await _dio.fetch<dynamic>(retried));
    } on DioException {
      handler.next(error);
    }
  }

  Future<Session?> restoreSession() async {
    if (!kIsWeb) {
      _refreshToken = await _storage.read(key: _refreshKey);
      if (_refreshToken == null || _refreshToken!.isEmpty) return null;
    }
    try {
      return await refresh();
    } on DioException {
      await clearLocalSession();
      return null;
    }
  }

  Future<Session?> refresh() {
    return _refreshing ??=
        _refreshCore().whenComplete(() => _refreshing = null);
  }

  Future<Session?> _refreshCore() async {
    try {
      final response = await _dio.post<dynamic>(
        '/auth/refresh',
        data: _refreshToken == null
            ? <String, dynamic>{}
            : {'refresh_token': _refreshToken},
        options: Options(extra: const {'skipRefresh': true}),
      );
      return await _acceptSession(_body(response.data));
    } on DioException {
      return null;
    }
  }

  Future<Session> _acceptSession(Json json) async {
    final session = Session.fromJson(json);
    _accessToken = session.accessToken;
    _refreshToken = session.refreshToken ?? _refreshToken;
    if (!kIsWeb && _refreshToken != null) {
      await _storage.write(key: _refreshKey, value: _refreshToken);
    }
    return session;
  }

  Future<void> clearLocalSession() async {
    _accessToken = null;
    _refreshToken = null;
    if (!kIsWeb) await _storage.delete(key: _refreshKey);
  }

  Future<Session> login(String identifier, String password) async {
    final response = await _dio.post<dynamic>('/auth/login',
        data: {'identifier': identifier.trim(), 'password': password});
    return _acceptSession(_body(response.data));
  }

  Future<Session> googleAuth(
      {required String idToken,
      String? phone,
      required String role,
      required String language}) async {
    final response = await _dio.post<dynamic>('/auth/google', data: {
      'id_token': idToken,
      if (phone?.trim().isNotEmpty == true) 'phone': phone!.trim(),
      'role': role,
      'preferred_language': language,
    });
    return _acceptSession(_body(response.data));
  }

  Future<OwnerProfile> ownerProfile() async => OwnerProfile.fromJson(
      _body((await _dio.get<dynamic>('/profiles/owner', options: _auth)).data));
  Future<OwnerProfile> updateOwnerProfile(Json values) async =>
      OwnerProfile.fromJson(_body((await _dio.put<dynamic>('/profiles/owner',
              data: values, options: _auth))
          .data));
  Future<CompanyProfile> companyProfile() async =>
      CompanyProfile.fromJson(_body(
          (await _dio.get<dynamic>('/profiles/company', options: _auth)).data));
  Future<CompanyProfile> updateCompanyProfile(Json values) async =>
      CompanyProfile.fromJson(_body((await _dio
              .put<dynamic>('/profiles/company', data: values, options: _auth))
          .data));
  Future<CompanyDirectoryPage> companies({String? q, int page = 1}) async =>
      CompanyDirectoryPage.fromJson(
          _body((await _dio.get<dynamic>('/companies', queryParameters: {
        if (q?.trim().isNotEmpty == true) 'q': q!.trim(),
        'page': page,
        'page_size': 12,
      }))
              .data));
  Future<PublicCompany> publicCompany(int id) async => PublicCompany.fromJson(
      _body((await _dio.get<dynamic>('/companies/$id')).data));

  Future<Session> register(
      {required String name,
      required String phone,
      required String? email,
      required String password,
      required String role,
      required String language}) async {
    final response = await _dio.post<dynamic>('/auth/register', data: {
      'full_name': name.trim(),
      'phone': phone.trim(),
      'email': email?.trim().isEmpty == true ? null : email?.trim(),
      'password': password,
      'role': role,
      'preferred_language': language,
    });
    return _acceptSession(_body(response.data));
  }

  Future<void> logout() async {
    try {
      await _dio.post<dynamic>('/auth/logout',
          data: _refreshToken == null
              ? <String, dynamic>{}
              : {'refresh_token': _refreshToken},
          options: _auth);
    } finally {
      await clearLocalSession();
    }
  }

  Future<void> logoutAll() async {
    await _dio.post<dynamic>('/auth/logout-all', options: _auth);
    await clearLocalSession();
  }

  Future<UserProfile> me() async => UserProfile.fromJson(
      _body((await _dio.get<dynamic>('/auth/me', options: _auth)).data));
  Future<UserProfile> updateProfile(Json values) async =>
      UserProfile.fromJson(_body(
          (await _dio.patch<dynamic>('/auth/me', data: values, options: _auth))
              .data));
  Future<UserProfile> switchRole(String role) async =>
      UserProfile.fromJson(_body((await _dio.post<dynamic>('/auth/active-role',
              data: {'role': role}, options: _auth))
          .data));
  Future<void> changePassword(String current, String next) async {
    final result = _body((await _dio.post<dynamic>('/auth/password/change',
            data: {'current_password': current, 'new_password': next},
            options: _auth))
        .data);
    await _acceptSession(result);
  }

  Future<Json> sendOtp(String phone, String purpose) async =>
      _body((await _dio.post<dynamic>('/auth/otp/send',
              data: {'phone': phone, 'purpose': purpose}, options: _auth))
          .data);
  Future<UserProfile> verifyPhone(String phone, String code) async =>
      UserProfile.fromJson(_body((await _dio.post<dynamic>(
              '/auth/otp/verify-phone',
              data: {
                'phone': phone,
                'purpose': 'phone_verification',
                'code': code
              },
              options: _auth))
          .data));
  Future<Json> requestPasswordReset(String phone) async =>
      _body((await _dio.post<dynamic>('/auth/password/forgot',
              data: {'phone': phone, 'purpose': 'password_reset'}))
          .data);
  Future<void> resetPassword(String phone, String code, String next) async {
    await _dio.post<dynamic>('/auth/password/reset', data: {
      'phone': phone,
      'purpose': 'password_reset',
      'code': code,
      'new_password': next
    });
  }

  Future<List<Json>> sessions() async => _list<Json>(
      (await _dio.get<dynamic>('/auth/sessions', options: _auth)).data,
      (j) => j);
  Future<UserProfile> addRole(String role) async =>
      UserProfile.fromJson(_body((await _dio.post<dynamic>('/auth/roles',
              data: {'role': role}, options: _auth))
          .data));
  Future<void> revokeSession(String id) async {
    await _dio.delete<dynamic>('/auth/sessions/$id', options: _auth);
  }

  Future<PropertyPage> search({Json filters = const {}}) async =>
      PropertyPage.fromJson(_body((await _dio.get<dynamic>('/listings',
              queryParameters: filters,
              options: Options(listFormat: ListFormat.multi)))
          .data));
  Future<List<Property>> featured() async => _list(
      (await _dio.get<dynamic>('/listings/featured')).data, Property.fromJson);
  Future<List<Property>> myListings() async => _list(
      (await _dio.get<dynamic>('/listings/mine', options: _auth)).data,
      Property.fromJson);
  Future<PropertyPage> recommendations() async => PropertyPage.fromJson(_body(
      (await _dio.get<dynamic>('/listings/recommendations', options: _auth))
          .data));
  Future<List<Property>> recentlyViewed() async => _list(
      (await _dio.get<dynamic>('/listings/recently-viewed', options: _auth))
          .data,
      Property.fromJson);
  Future<List<Json>> popularLocations() async => _list<Json>(
      (await _dio.get<dynamic>('/listings/popular-locations')).data, (j) => j);
  Future<Property> property(int id) async => Property.fromJson(
      _body((await _dio.get<dynamic>('/listings/$id', options: _auth)).data));
  Future<List<Property>> favorites() async => _list(
      (await _dio.get<dynamic>('/listings/me/favorites', options: _auth)).data,
      Property.fromJson);
  Future<void> favorite(int id, bool enabled) async {
    if (enabled) {
      await _dio.put<dynamic>('/listings/$id/favorite', options: _auth);
    } else {
      await _dio.delete<dynamic>('/listings/$id/favorite', options: _auth);
    }
  }

  Future<Json> savePreferences(Json preferences) async =>
      _body((await _dio.put<dynamic>('/listings/me/preferences',
              data: preferences, options: _auth))
          .data);
  Future<Json> getPreferences() async => _body(
      (await _dio.get<dynamic>('/listings/me/preferences', options: _auth))
          .data);
  Future<Property> createListing(Json data) async => Property.fromJson(_body(
      (await _dio.post<dynamic>('/listings', data: data, options: _auth))
          .data));
  Future<Property> updateListing(int id, Json data) async =>
      Property.fromJson(_body((await _dio.patch<dynamic>('/listings/$id',
              data: data, options: _auth))
          .data));
  Future<Property> setAvailability(int id, bool available) async =>
      Property.fromJson(_body((await _dio.patch<dynamic>(
              '/listings/$id/availability',
              queryParameters: {'available': available},
              options: _auth))
          .data));
  Future<void> closeListing(int id) async {
    await _dio.delete<dynamic>('/listings/$id', options: _auth);
  }

  Future<Property> moderateListing(int id, String status, String? note) async =>
      Property.fromJson(_body((await _dio.patch<dynamic>(
              '/listings/$id/moderation',
              data: {'status': status, 'moderation_note': note},
              options: _auth))
          .data));
  Future<Property> setFeatured(int id, bool featured) async =>
      Property.fromJson(_body((await _dio.patch<dynamic>(
              '/listings/$id/featured',
              queryParameters: {'featured': featured},
              options: _auth))
          .data));
  Future<List<Property>> pendingListings() async => _list(
      (await _dio.get<dynamic>('/listings/admin/pending', options: _auth)).data,
      Property.fromJson);
  Future<PropertyPage> adminListings({String? status, int page = 1}) async =>
      PropertyPage.fromJson(_body((await _dio.get<dynamic>(
              '/listings/admin/listings',
              queryParameters: {
                if (status != null) 'status': status,
                'page': page,
                'page_size': 50
              },
              options: _auth))
          .data));
  Future<List<Json>> adminUsers() async => _list<Json>(
      (await _dio.get<dynamic>('/listings/admin/users', options: _auth)).data,
      (j) => j);
  Future<Json> adminStats() async => _body(
      (await _dio.get<dynamic>('/listings/admin/stats', options: _auth)).data);
  Future<List<Json>> adminReports() async => _list<Json>(
      (await _dio.get<dynamic>('/listings/admin/reports', options: _auth)).data,
      (j) => j);
  Future<Json> reviewReport(int id, String status, String? note) async =>
      _body((await _dio.patch<dynamic>('/listings/admin/reports/$id',
              data: {'status': status, 'admin_note': note}, options: _auth))
          .data);
  Future<Json> setUserActive(int id, bool active) async =>
      _body((await _dio.patch<dynamic>('/listings/admin/users/$id/status',
              queryParameters: {'active': active}, options: _auth))
          .data);
  Future<Json> verifyIdentity(int id) async => _body(
      (await _dio.post<dynamic>('/auth/admin/users/$id/verify', options: _auth))
          .data);
  Future<Json> reportListing(int id, String reason, String? details) async =>
      _body((await _dio.post<dynamic>('/listings/$id/report',
              data: {'reason': reason, 'details': details}, options: _auth))
          .data);
  Future<void> authorizeAgent(int listingId, int agentId) async {
    await _dio.post<dynamic>('/listings/$listingId/agents',
        data: {'agent_id': agentId}, options: _auth);
  }

  Future<void> removeAgent(int listingId, int agentId) async {
    await _dio.delete<dynamic>('/listings/$listingId/agents/$agentId',
        options: _auth);
  }

  Future<Json> signUpload(XFile file, String contentType,
          {String purpose = 'property'}) async =>
      _body((await _dio.post<dynamic>('/media/sign-upload',
              data: {
                'filename': file.name,
                'content_type': contentType,
                'size_bytes': await file.length(),
                'purpose': purpose
              },
              options: _auth))
          .data);
  Future<void> uploadSigned(XFile file, Json sign) async {
    final bytes = await file.readAsBytes();
    await Dio().put<dynamic>(
      _str(sign['upload_url']),
      data: bytes,
      options: Options(
          headers: Map<String, dynamic>.from(sign['headers'] as Map),
          contentType: sign['headers']['Content-Type']?.toString(),
          responseType: ResponseType.plain),
    );
  }

  Future<Property> attachMedia(int listingId, Json sign,
          {required bool video, bool cover = false, int position = 0}) async =>
      Property.fromJson(
          _body((await _dio.post<dynamic>('/listings/$listingId/media',
                  data: {
                    'storage_key': sign['storage_key'],
                    'media_type': video ? 'video' : 'image',
                    'position': position,
                    'is_cover': cover
                  },
                  options: _auth))
              .data));
  Future<UserProfile> setAvatar(Json sign) async =>
      UserProfile.fromJson(_body((await _dio.post<dynamic>('/media/avatar',
              queryParameters: {'storage_key': sign['storage_key']},
              options: _auth))
          .data));

  Future<List<Conversation>> conversations() async => _list(
      (await _dio.get<dynamic>('/conversations', options: _auth)).data,
      Conversation.fromJson);
  Future<Conversation> startConversation(int listingId, String message) async =>
      Conversation.fromJson(_body((await _dio.post<dynamic>('/conversations',
              data: {'listing_id': listingId, 'first_message': message},
              options: _auth))
          .data));
  Future<List<ChatMessage>> messages(int id, {int? beforeId}) async => _list(
      (await _dio.get<dynamic>('/conversations/$id/messages',
              queryParameters: {
                'limit': 100,
                if (beforeId != null) 'before_id': beforeId
              },
              options: _auth))
          .data,
      ChatMessage.fromJson);
  Future<ChatMessage> sendMessage(int id, String body) async =>
      ChatMessage.fromJson(_body((await _dio.post<dynamic>(
              '/conversations/$id/messages',
              data: {'body': body},
              options: _auth))
          .data));
  Uri conversationSocket(int id) {
    final root = Uri.parse(baseUrl);
    final scheme = root.scheme == 'https' ? 'wss' : 'ws';
    return root.replace(
        scheme: scheme,
        path: '${root.path}/ws/conversations/$id',
        queryParameters: {'token': _accessToken ?? ''});
  }

  Future<List<VisitRequest>> appointments() async => _list(
      (await _dio.get<dynamic>('/appointments', options: _auth)).data,
      (j) => VisitRequest.fromJson(j));
  Future<VisitRequest> requestVisit(
          int listingId, DateTime at, String? note) async =>
      VisitRequest.fromJson(_body((await _dio.post<dynamic>('/appointments',
              data: {
                'listing_id': listingId,
                'visit_at': at.toUtc().toIso8601String(),
                'note': note
              },
              options: _auth))
          .data));
  Future<VisitRequest> updateVisit(int id, String status) async =>
      VisitRequest.fromJson(_body((await _dio.patch<dynamic>(
              '/appointments/$id',
              data: {'status': status},
              options: _auth))
          .data));

  Future<List<Notice>> notifications({bool unreadOnly = false}) async => _list(
      (await _dio.get<dynamic>('/notifications',
              queryParameters: {'unread_only': unreadOnly}, options: _auth))
          .data,
      Notice.fromJson);
  Future<int> unreadCount() async => _int(_body(
      (await _dio.get<dynamic>('/notifications/unread-count', options: _auth))
          .data)['count']);
  Future<Notice> markRead(int id) async => Notice.fromJson(_body(
      (await _dio.patch<dynamic>('/notifications/$id/read', options: _auth))
          .data));
  Future<void> markAllRead() async {
    await _dio.post<dynamic>('/notifications/read-all', options: _auth);
  }

  Future<void> saveDeviceToken(String token, String platform) async {
    await _dio.put<dynamic>('/notifications/device-token',
        data: {'token': token, 'platform': platform}, options: _auth);
  }
}
