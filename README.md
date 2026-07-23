# DT Campus 출결 관리 앱

WiFi SSID 또는 Beacon 감지를 통한 자동 출결 체크 모바일 앱

## 기능
- DT_campus WiFi 연결 감지 시 자동 QR 코드 표시 (Android)
- Beacon 신호 감지로 출결 체크 (iOS/Android)
- 오프라인 모드 지원
- 실시간 출결 알림

## 실행 방법

### 백엔드 서버 (Python)
```bash
cd backend
pip install flask qrcode
python qr_server.py
```

### Flutter 앱
```bash
flutter pub get
flutter run
```

## 프로젝트 구조
```
attendance_app/
├── lib/
│   └── main.dart          # 메인 앱 코드
├── pubspec.yaml           # 의존성
└── README.md
```

## 포트폴리오용
- Android WiFi SSID 감지로 출결 자동화
- Beacon 기반 위치 인식
- MVP 아키텍처 적용