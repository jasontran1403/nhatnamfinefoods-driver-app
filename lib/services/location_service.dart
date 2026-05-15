// lib/services/location_service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as status;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import '../models/models.dart';

class LocationPingService {
  // Thay bằng URL ngrok thực tế
  static const String wsBaseUrl = 'wss://dollop-heritage-unvisited.ngrok-free.dev';
  static const int pingIntervalSeconds = 10;
  static const int reconnectDelaySeconds = 5;
  static const int maxBufferSize = 100;

  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  final _battery = Battery();

  WebSocketChannel? _channel;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  int? _activeAssignmentId;
  bool _isRunning = false;
  bool _isConnected = false;

  int _totalBytesSent = 0;
  int get totalBytesSent => _totalBytesSent;

  late Database _db;
  bool _dbReady = false;

  // Singleton
  static final LocationPingService _instance = LocationPingService._internal();
  factory LocationPingService() => _instance;
  LocationPingService._internal();

  Function(bool)? onConnectionChanged;
  Function(double, double)? onLocationUpdate;
  Function(int)? onBatteryUpdate;

  Future<void> init() async {
    await _initDb();
  }

  Future<void> _initDb() async {
    final dbPath = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dbPath, 'ping_buffer.db'),
      version: 1,
      onCreate: (db, version) {
        return db.execute('''
          CREATE TABLE pings(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            assignment_id INTEGER,
            lat REAL,
            lng REAL,
            acc REAL,
            spd REAL,
            bat INTEGER,
            ts INTEGER
          )
        ''');
      },
    );
    _dbReady = true;
  }

  Future<bool> requestPermissions() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }
    if (permission == LocationPermission.deniedForever) return false;
    return true;
  }

  Future<void> startTracking(int assignmentId) async {
    if (_isRunning) return;

    _activeAssignmentId = assignmentId;
    _isRunning = true;

    await _connectWebSocket();
    _startPingTimer();
  }

  void stopTracking() {
    _isRunning = false;
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();
    _channel?.sink.close(status.normalClosure);
    _channel = null;
    _isConnected = false;
    _activeAssignmentId = null;
  }

  Future<void> _connectWebSocket() async {
    if (!_isRunning) return;

    try {
      final token = await _storage.read(key: 'jwt_token');
      if (token == null) return;

      final uri = Uri.parse('$wsBaseUrl/ws/driver/location?token=$token');
      _channel = WebSocketChannel.connect(uri);

      _channel!.stream.listen(
            (message) {
          _isConnected = true;
          onConnectionChanged?.call(true);
          _flushOfflineBuffer();
        },
        onError: (error) {
          _isConnected = false;
          onConnectionChanged?.call(false);
          _scheduleReconnect();
        },
        onDone: () {
          _isConnected = false;
          onConnectionChanged?.call(false);
          if (_isRunning) _scheduleReconnect();
        },
      );

      _isConnected = true;
      onConnectionChanged?.call(true);
    } catch (e) {
      _isConnected = false;
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(
      const Duration(seconds: reconnectDelaySeconds),
      _connectWebSocket,
    );
  }

  void _startPingTimer() {
    _pingTimer?.cancel();
    // Ping ngay lập tức
    _pingLocation();
    // Sau đó mỗi 30s
    _pingTimer = Timer.periodic(
      const Duration(seconds: pingIntervalSeconds),
          (_) => _pingLocation(),
    );
  }

  Future<void> _pingLocation() async {
    if (!_isRunning || _activeAssignmentId == null) return;

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 10),
      );

      int? batteryLevel;
      try {
        batteryLevel = await _battery.batteryLevel;
        onBatteryUpdate?.call(batteryLevel);
      } catch (_) {}

      onLocationUpdate?.call(position.latitude, position.longitude);

      final ping = PingBuffer(
        assignmentId: _activeAssignmentId!,
        lat: position.latitude,
        lng: position.longitude,
        accuracy: position.accuracy,
        speed: position.speed >= 0 ? position.speed * 3.6 : null,
        battery: batteryLevel,
        timestamp: DateTime.now().millisecondsSinceEpoch,
      );

      final jsonData = ping.toJson();
      final jsonStr = jsonEncode(jsonData);
      final bytes = utf8.encode(jsonStr).length;
      _totalBytesSent += bytes;

      if (_isConnected && _channel != null) {
        try {
          _channel!.sink.add(jsonStr);
        } catch (e) {
          await _bufferPing(ping);
        }
      } else {
        await _bufferPing(ping);
      }
    } catch (e) {
      // Timeout hoặc lỗi GPS, bỏ qua ping này
    }
  }

  Future<void> _bufferPing(PingBuffer ping) async {
    if (!_dbReady) return;
    final count = Sqflite.firstIntValue(
      await _db.rawQuery('SELECT COUNT(*) FROM pings'),
    );
    if (count != null && count >= maxBufferSize) {
      await _db.rawDelete('DELETE FROM pings WHERE id = (SELECT MIN(id) FROM pings)');
    }
    await _db.insert('pings', {
      'assignment_id': ping.assignmentId,
      'lat': ping.lat,
      'lng': ping.lng,
      'acc': ping.accuracy,
      'spd': ping.speed,
      'bat': ping.battery,
      'ts': ping.timestamp,
    });
  }

  Future<void> _flushOfflineBuffer() async {
    if (!_dbReady || !_isConnected || _channel == null) return;

    final rows = await _db.query('pings', orderBy: 'ts ASC', limit: 10);
    if (rows.isEmpty) return;

    for (final row in rows) {
      try {
        final ping = PingBuffer(
          assignmentId: row['assignment_id'] as int,
          lat: row['lat'] as double,
          lng: row['lng'] as double,
          accuracy: row['acc'] as double?,
          speed: row['spd'] as double?,
          battery: row['bat'] as int?,
          timestamp: row['ts'] as int,
        );
        final jsonStr = jsonEncode(ping.toJson());
        _channel!.sink.add(jsonStr);
        await _db.delete('pings', where: 'id = ?', whereArgs: [row['id']]);
        await Future.delayed(const Duration(milliseconds: 100));
      } catch (_) {
        break;
      }
    }
  }

  String get bandwidthFormatted {
    if (_totalBytesSent < 1024) return '$_totalBytesSent B';
    if (_totalBytesSent < 1024 * 1024) {
      return '${(_totalBytesSent / 1024).toStringAsFixed(1)} KB';
    }
    return '${(_totalBytesSent / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}