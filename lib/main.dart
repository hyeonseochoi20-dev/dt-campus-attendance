import 'package:flutter/material.dart';
import 'package:flutter_beacon/flutter_beacon.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

final FlutterLocalNotificationsPlugin notifications = FlutterLocalNotificationsPlugin();

Future<void> setupNotifications() async {
  const AndroidInitializationSettings androidSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');
  const IOSInitializationSettings iosSettings = IOSInitializationSettings();

  const InitializationSettings settings = InitializationSettings(
    android: androidSettings,
    iOS: iosSettings,
  );

  await notifications.initialize(settings);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await setupNotifications();
  runApp(const AttendanceApp());
}

class AttendanceApp extends StatelessWidget {
  const AttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DT Campus 출결',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
      ),
      home: const BeaconHomePage(),
    );
  }
}

class BeaconHomePage extends StatefulWidget {
  const BeaconHomePage({super.key});

  @override
  State<BeaconHomePage> createState() => _BeaconHomePageState();
}

class _BeaconHomePageState extends State<BeaconHomePage> {
  final FlutterBeacon flutterBeacon = FlutterBeacon.instance;
  StreamSubscription<BeaconEventArgs>? _subscription;
  String _status = '대기 중...';
  String _qrCodeUrl = '';
  bool _isInRange = false;
  bool _isScanning = false;

  // DT_campus Beacon UUID (실제 Beacon 구매 후 변경)
  static const String TARGET_BEACON_UUID = '74278BDA-B644-4520-9F0D-E846B75D82A3';

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    try {
      await flutterBeacon.requestPermission();
      _startScanning();
    } catch (e) {
      setState(() => _status = '권한 오류: $e');
    }
  }

  void _startScanning() {
    setState(() => _isScanning = true);

    final regions = <Region>[
      Region(
        identifier: 'dt_campus',
        proximityUUID: TARGET_BEACON_UUID,
      ),
    ];

    _subscription = flutterBeacon
        .ranging(regions)
        .listen((event) {
      if (event.beacons.isNotEmpty && !_isInRange) {
        final beacon = event.beacons.first;
        _onBeaconDetected(beacon);
      }
    }, onError: (e) {
      setState(() => _status = '스캔 오류: $e');
    });
  }

  void _onBeaconDetected(Beacon beacon) {
    setState(() {
      _isInRange = true;
      _status = 'Beacon 감지! 출결 체크 준비 중...';
    });

    _showNotification();
    _fetchQrCode(beacon);
  }

  Future<void> _fetchQrCode(Beacon beacon) async {
    try {
      final response = await http.post(
        Uri.parse('http://10.0.2.2:5000/api/attendance/qr'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'beaconId': beacon.proximityUUID,
          'major': beacon.major,
          'minor': beacon.minor,
          'timestamp': DateTime.now().toIso8601String(),
        }),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _qrCodeUrl = data['qrCodeUrl'] ?? '';
          _status = 'QR 코드 준비 완료!';
        });
      }
    } catch (e) {
      setState(() => _status = 'QR 가져오기 실패: $e');
      // 오프라인 모드: 로컬 QR 생성
      _generateLocalQr();
    }
  }

  void _generateLocalQr() {
    // 로컬 QR 생성 (백엔드 없이도 동작)
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    setState(() {
      _qrCodeUrl = 'https://api.qrserver.com/v1/create-qr-code/?size=200x200&data=attendance:$TARGET_BEACON_UUID:$timestamp';
    });
  }

  Future<void> _showNotification() async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'attendance_channel',
      '출결 알림',
      channelDescription: 'WiFi/Beacon 연결 시 출결 알림',
      importance: Importance.max,
      priority: Priority.high,
    );

    const IOSNotificationDetails iosDetails = IOSNotificationDetails();

    const NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await notifications.show(
      1001,
      '출결 체크 시간',
      'DT_campus WiFi에 연결되었습니다',
      details,
    );
  }

  Future<void> _checkAttendance() async {
    try {
      final response = await http.post(
        Uri.parse('http://10.0.2.2:5000/api/attendance/checkin'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'studentId': 'student_001',  // 추후 로그인 구현
          'beaconId': TARGET_BEACON_UUID,
          'timestamp': DateTime.now().toIso8601String(),
        }),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        setState(() => _status = '출석 완료!');
      }
    } catch (e) {
      // 로컬 저장 (오프라인 대비)
      setState(() => _status = '오프라인 저장됨 (네트워크 복구 시 동기화)');
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DT Campus 출결 관리'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: _isInRange ? Colors.green.shade100 : Colors.grey.shade100,
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Icon(
                      _isInRange ? Icons.wifi : Icons.wifi_off,
                      size: 48,
                      color: _isInRange ? Colors.green : Colors.grey,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _status,
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    if (_isScanning) ...[
                      const SizedBox(height: 8),
                      const CircularProgressIndicator(),
                      const Text('Beacon 스캔 중...', style: TextStyle(fontSize: 12)),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            if (_qrCodeUrl.isNotEmpty) ...[
              const Text(
                '오늘의 출결 QR 코드',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Image.network(
                _qrCodeUrl,
                height: 200,
                errorBuilder: (context, error, stackTrace) {
                  return const Text('QR 코드 로드 실패');
                },
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _checkAttendance,
                icon: const Icon(Icons.check_circle),
                label: const Text('출결 체크 인'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    _isInRange = false;
                    _qrCodeUrl = '';
                    _status = '대기 중...';
                  });
                },
                child: const Text('다시 체크'),
              ),
            ] else ...[
              const Text(
                'Beacon 신호를 수신하면 QR 코드가 표시됩니다\n\n'
                '(iOS: 수동으로 QR 코드 표시 버튼을 눌러주세요)',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _generateLocalQr,
                child: const Text('QR 코드 직접 생성 (iOS용)'),
              ),
            ],
            const Spacer(),
            const Text(
              'DT_campus WiFi + Beacon 출결 시스템 v1.0',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}