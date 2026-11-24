import 'package:drivelog/features/auth/pin_hash.dart';

/// 로그인 한 사용자
class User {
  const User({
    required this.id,
    required this.username,
    required this.name,
    required this.groups,
    required this.permissions,
  });

  final String id;
  final String username;
  final String name;
  final List<String> groups;
  final List<String> permissions;

  /// 관리자(대표). 화면을 나누는 데만 쓰고, 권한 검사는 서버가 한다.
  bool get isAdmin => groups.contains('admin');
  bool get isViewer => groups.contains('viewer');

  /// 운행 기록을 남기는 사람(기사, 대표)
  bool get canDrive => groups.contains('driver');

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as String,
      username: json['username'] as String,
      name: json['name'] as String,
      groups: List<String>.from(json['groups'] as List),
      permissions: List<String>.from(json['permissions'] as List),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'name': name,
    'groups': groups,
    'permissions': permissions,
  };
}

/// 로그인 응답. 토큰은 기기/계정마다 하나.
class LoginResult {
  const LoginResult({
    required this.token,
    required this.expiry,
    required this.user,
  });

  final String token;
  final DateTime expiry;
  final User user;

  factory LoginResult.fromJson(Map<String, dynamic> json) {
    return LoginResult(
      token: json['token'] as String,
      expiry: DateTime.parse(json['expiry'] as String),
      user: User.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}

/// 이 폰에 로그인 해 둔 계정. 여러 개를 저장해 두고 PIN으로 바꿔 씀
class SavedAccount {
  const SavedAccount({
    required this.user,
    required this.token,
    this.pin,
    this.pinFails = 0,
  });

  final User user;

  /// 서버 토큰. PIN 5번 틀리면 버려서 null(비밀번호로 다시 로그인해야 함).
  final String? token;

  /// null이면 아직 PIN을 만들지 않음.
  final PinHash? pin;
  final int pinFails;

  bool get isLocked => token == null;
  bool get hasPin => pin != null;

  SavedAccount copyWith({PinHash? pin, int? pinFails}) {
    return SavedAccount(
      user: user,
      token: token,
      pin: pin ?? this.pin,
      pinFails: pinFails ?? this.pinFails,
    );
  }

  /// 토큰과 PIN을 버린 잠긴 계정. 이름·아이디만 남는다.
  SavedAccount locked() => SavedAccount(user: user, token: null);

  factory SavedAccount.fromJson(Map<String, dynamic> json) {
    final pin = json['pin'] as Map<String, dynamic>?;
    return SavedAccount(
      user: User.fromJson(json['user'] as Map<String, dynamic>),
      token: json['token'] as String?,
      pin: pin == null ? null : PinHash.fromJson(pin),
      pinFails: json['pin_fails'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'user': user.toJson(),
    'token': token,
    'pin': pin?.toJson(),
    'pin_fails': pinFails,
  };
}
