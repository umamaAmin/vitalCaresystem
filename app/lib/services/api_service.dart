import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiException implements Exception {
  ApiException(this.message, [this.statusCode]);
  final String message;
  final int? statusCode;


  @override
  String toString() => message;
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  /// Asli phone par chalate waqt yahan laptop ka IP likho,
  /// jaise 'http://192.168.1.5:8000'. Emulator/Chrome ke liye khali rakho.
  static const String _customBaseUrl = '';

  static String get baseUrl {
    if (_customBaseUrl.isNotEmpty) return _customBaseUrl;
    if (kIsWeb) return 'http://localhost:8000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000'; // Android emulator -> laptop
    }
    return 'http://localhost:8000';
  }

  String? _token;
  String? role;
  String? fullName;
  bool get isLoggedIn => _token != null;

  // OTP screen ke liye (register ke baad)
  String? pendingContact;
  String? pendingDevOtp; // sirf development mein, asli SMS nahi hai
  String? pendingLinkCode; // caregiver signup par daala hua elder code
  static String roleKey(String uiRole) =>
      uiRole == 'Caregiver' ? 'caregiver' : 'elderly';

  Future<void> loadToken() async {
    final p = await SharedPreferences.getInstance();
    _token = p.getString('token');
    role = p.getString('role');
  }

  Future<void> _saveToken(String token, String r) async {
    _token = token;
    role = r;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('token', token);
      await p.setString('role', r);
    } catch (_) {
      // Storage na chale to bhi is session mein login chalta rahe.
    }
  }

  Future<void> loadMe() async {
    final data = await _send('GET', '/auth/me', auth: true);
    fullName = data['full_name'] as String?;
  }

  Future<void> logout() async {
    _token = null;
    role = null;
    pendingLinkCode = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('token');
    await p.remove('role');
  }

  Future<dynamic> _send(String method, String path,
      {Map<String, dynamic>? body, bool auth = false}) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (auth && _token != null) headers['Authorization'] = 'Bearer $_token';

    http.Response res;
    try {
      final encoded = body == null ? null : jsonEncode(body);
      switch (method) {
        case 'GET':
          res = await http.get(uri, headers: headers);
          break;
        case 'PUT':
          res = await http.put(uri, headers: headers, body: encoded);
          break;
        default:
          res = await http.post(uri, headers: headers, body: encoded);
      }
    } catch (_) {
      throw ApiException(
          'Server se connect nahi ho paya. Backend chal raha hai?');
    }

    dynamic data;
    try {
      data = res.body.isEmpty ? null : jsonDecode(res.body);
    } catch (_) {}

    if (res.statusCode >= 200 && res.statusCode < 300) return data;

    var msg = 'Something went wrong (${res.statusCode})';
    if (data is Map && data['detail'] != null) {
      final d = data['detail'];
      if (d is String) {
        msg = d;
      } else if (d is List && d.isNotEmpty && d.first is Map) {
        msg = (d.first['msg'] ?? msg).toString();
      }
    }
    throw ApiException(msg, res.statusCode);
  }

  // ---------- Auth ----------

  Future<void> register({
    required String fullName,
    required String contact,
    required String password,
    required String role,
  }) async {
    final data = await _send('POST', '/auth/register', body: {
      'full_name': fullName,
      'contact': contact,
      'password': password,
      'role': role,
    });
    pendingContact = contact.trim().toLowerCase();
    pendingDevOtp = data is Map ? data['dev_otp'] as String? : null;
  }

  /// Unverified account ko dobara OTP bhejta hai (register aur login dono use karte hain).
  Future<void> startVerification(String contact) async {
    pendingContact = contact.trim().toLowerCase();
    await resendOtp();
  }

  Future<void> resendOtp() async {
    final data = await _send('POST', '/auth/resend-otp',
        body: {'contact': pendingContact});
    pendingDevOtp = data is Map ? data['dev_otp'] as String? : null;
  }

  Future<String> verifyOtp(String code) async {
    final data = await _send('POST', '/auth/verify-otp',
        body: {'contact': pendingContact, 'code': code});
    final r = data['role'] as String;
    await _saveToken(data['access_token'] as String, r);
    pendingDevOtp = null;
    return r;
  }

  Future<String> login(String contact, String password) async {
    final data = await _send('POST', '/auth/login',
        body: {'contact': contact.trim().toLowerCase(), 'password': password});
    final r = data['role'] as String;
    await _saveToken(data['access_token'] as String, r);
    return r;
  }

  // ---------- Profile ----------

  Future<void> saveElderProfile({
    required String emergencyName,
    required String emergencyPhone,
    required String emergencyRelation,
    String? language,
    required bool largeFont,
    required bool highContrast,
  }) async {
    await _send('PUT', '/profile/elder', auth: true, body: {
      'emergency_name': emergencyName,
      'emergency_phone': emergencyPhone,
      'emergency_relation': emergencyRelation,
      'language': language,
      'large_font': largeFont,
      'high_contrast': highContrast,
    });
  }

  // ---------- Vitals ----------

  Future<Map<String, dynamic>?> getLatestVitals() async {
    try {
      final data = await _send('GET', '/vitals/latest', auth: true);
      return Map<String, dynamic>.from(data as Map);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  // ---------- Alerts ----------

  Future<void> sendSos() async {
    await _send('POST', '/alerts/sos', auth: true);
  }

    // ---------- Caregiver linking ----------

  Future<String> getLinkCode() async {
    final d = await _send('GET', '/link/code', auth: true);
    return d['code'] as String;
  }

  Future<String> joinElder(String code) async {
    final d = await _send('POST', '/link/join',
        auth: true, body: {'code': code.trim().toUpperCase()});
    return d['message'] as String;
  }

  Future<List<Map<String, dynamic>>> getLinkedElders() async {
    final d = await _send('GET', '/link/elders', auth: true);
    return (d as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}