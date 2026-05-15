// lib/services/api_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/models.dart';

class ApiService {
  // Thay bằng IP server thực tế
  static const String baseUrl = 'https://dollop-heritage-unvisited.ngrok-free.dev';

  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  // Singleton
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  Future<String?> getToken() => _storage.read(key: 'jwt_token');
  Future<void> saveToken(String token) => _storage.write(key: 'jwt_token', value: token);
  Future<void> clearToken() => _storage.delete(key: 'jwt_token');

  Future<Map<String, String>> _authHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      'ngrok-skip-browser-warning': 'true',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<UserModel> login(String username, String password) async {
    final response = await http
        .post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json', 'ngrok-skip-browser-warning': 'true'},
      body: jsonEncode({'username': username, 'password': password}),
    )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final user = UserModel.fromJson(data);
      await saveToken(user.token);
      return user;
    }
    throw Exception('Đăng nhập thất bại: ${response.body}');
  }

  Future<List<AssignmentModel>> getMyAssignments() async {
    final headers = await _authHeaders();
    final response = await http
        .get(Uri.parse('$baseUrl/api/driver/assignments'), headers: headers)
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => AssignmentModel.fromJson(e)).toList(); // trả về [] cũng OK
    }
    // Chỉ throw khi thực sự lỗi server (4xx, 5xx)
    throw Exception('Lỗi server: ${response.statusCode}');
  }

  Future<AssignmentModel> startAssignment(int assignmentId, int batteryLevel) async {
    final headers = await _authHeaders();
    final response = await http
        .post(
      Uri.parse('$baseUrl/api/driver/assignments/$assignmentId/start'),
      headers: headers,
      body: jsonEncode({'battery': batteryLevel}),
    )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      return AssignmentModel.fromJson(jsonDecode(response.body));
    }
    throw Exception('Không thể bắt đầu giao hàng');
  }

  Future<void> completeOrder(int orderId) async {
    final headers = await _authHeaders();
    await http
        .post(
      Uri.parse('$baseUrl/api/driver/orders/$orderId/complete'),
      headers: headers,
    )
        .timeout(const Duration(seconds: 10));
  }

  Future<void> completeAssignment(int assignmentId, int batteryLevel) async {
    final headers = await _authHeaders();
    await http
        .post(
      Uri.parse('$baseUrl/api/driver/assignments/$assignmentId/complete'),
      headers: headers,
      body: jsonEncode({'battery': batteryLevel}),
    )
        .timeout(const Duration(seconds: 10));
  }
}