// lib/services/app_provider.dart
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../models/models.dart';
import 'api_service.dart';
import 'location_service.dart';

class AppProvider extends ChangeNotifier {
  final _api = ApiService();
  final _locationService = LocationPingService();
  final _storage = const FlutterSecureStorage();

  UserModel? _user;
  List<AssignmentModel> _assignments = [];
  AssignmentModel? _activeAssignment;
  bool _isLoading = false;
  String? _error;
  bool _isConnected = true;
  int _batteryLevel = 100;
  double? _currentLat;
  double? _currentLng;

  // Battery tracking - chỉ tính từ lúc bắt đầu đến kết thúc
  int? _batteryAtStart;   // % pin lúc bấm Bắt đầu
  int? _batteryAtEnd;     // % pin lúc bấm Kết thúc
  int get batteryUsed => (_batteryAtStart != null && _batteryAtEnd != null)
      ? (_batteryAtStart! - _batteryAtEnd!).clamp(0, 100)
      : 0;

  UserModel? get user => _user;
  List<AssignmentModel> get assignments => _assignments;
  AssignmentModel? get activeAssignment => _activeAssignment;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isConnected => _isConnected;
  int get batteryLevel => _batteryLevel;
  double? get currentLat => _currentLat;
  double? get currentLng => _currentLng;
  String get bandwidthUsed => _locationService.bandwidthFormatted;

  Future<void> init() async {
    await _locationService.init();
    _locationService.onConnectionChanged = (connected) {
      _isConnected = connected;
      notifyListeners();
    };
    _locationService.onLocationUpdate = (lat, lng) {
      _currentLat = lat;
      _currentLng = lng;
      notifyListeners();
    };
    _locationService.onBatteryUpdate = (level) {
      _batteryLevel = level;
      notifyListeners();
    };
  }

  Future<bool> login(String username, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _user = await _api.login(username, password);
      await loadAssignments();
      return true;
    } catch (e) {
      _error = e.toString().replaceAll('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Returns true if success (kể cả empty list), false nếu lỗi kết nối
  Future<bool> loadAssignments() async {
    try {
      final newList = await _api.getMyAssignments();

      // Merge: giữ order cũ, thêm mới vào đầu
      final existingIds = _assignments.map((a) => a.id).toSet();
      final added = newList.where((a) => !existingIds.contains(a.id)).toList();
      final updated = newList.where((a) => existingIds.contains(a.id)).toList();

      for (final u in updated) {
        final idx = _assignments.indexWhere((a) => a.id == u.id);
        if (idx >= 0) _assignments[idx] = u;
      }
      if (added.isNotEmpty) {
        _assignments.insertAll(0, added);
      }

      // Tìm active assignment
      try {
        _activeAssignment = _assignments.firstWhere((a) => a.isActive);
      } catch (_) {
        try {
          _activeAssignment = _assignments.firstWhere((a) => a.isPending);
        } catch (_) {
          _activeAssignment = _assignments.isEmpty ? null : _assignments.first;
        }
      }

      notifyListeners();
      return true; // thành công dù list rỗng
    } catch (e) {
      // Chỉ là lỗi kết nối thực sự (timeout, network error...)
      notifyListeners();
      return false;
    }
  }

  Future<void> startDelivery(int assignmentId) async {
    _isLoading = true;
    notifyListeners();
    try {
      final hasPermission = await _locationService.requestPermissions();
      if (!hasPermission) {
        _error = 'Cần cấp quyền vị trí để bắt đầu giao hàng';
        return;
      }

      // Ghi nhận % pin lúc bắt đầu
      _batteryAtStart = _batteryLevel;
      _batteryAtEnd = null;

      final updated = await _api.startAssignment(assignmentId, _batteryLevel);
      _activeAssignment = updated;

      await WakelockPlus.enable();
      await _locationService.startTracking(assignmentId);
      await loadAssignments();
    } catch (e) {
      _error = e.toString().replaceAll('Exception: ', '');
      print('❌ startDelivery error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> completeOrder(int orderId) async {
    try {
      await _api.completeOrder(orderId);
      await loadAssignments();
    } catch (e) {
      _error = 'Không thể xác nhận giao hàng';
      notifyListeners();
    }
  }

  Future<void> completeAssignment(int assignmentId) async {
    _isLoading = true;
    notifyListeners();
    try {
      // Ghi nhận % pin lúc kết thúc
      _batteryAtEnd = _batteryLevel;

      await _api.completeAssignment(assignmentId, _batteryLevel);
      _locationService.stopTracking();
      await WakelockPlus.disable();
      _activeAssignment = null;
      await loadAssignments();
    } catch (e) {
      _error = 'Không thể kết thúc chuyến';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _locationService.stopTracking();
    await WakelockPlus.disable();
    _batteryAtStart = null;
    _batteryAtEnd = null;
    await _api.clearToken();
    _user = null;
    _assignments = [];
    _activeAssignment = null;
    notifyListeners();
  }
}