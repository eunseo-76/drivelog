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
  const SavedAccount({required this.user, required this.token});

  final User user;
  final String token;

  factory SavedAccount.fromJson(Map<String, dynamic> json) {
    return SavedAccount(
      user: User.fromJson(json['user'] as Map<String, dynamic>),
      token: json['token'] as String,
    );
  }

  Map<String, dynamic> toJson() => {'user': user.toJson(), 'token': token};
}
