import 'package:flutter/material.dart';

/// 앱에서 쓰는 색상 정리
abstract final class AppColors {
  /// 버튼, 입력 칸 테두리 같은 강조
  static const primary = Color(0xff1a1a1a);

  /// 기본 글자
  static const textPrimary = Color(0xff1a1a1a);

  /// 보조 글자
  static const textSecondary = Color(0xff666666);

  // primary 위의 글자, 아이콘
  static const textOnPrimary = Color(0xffffffff);

  /// 흐린 글자, 부제목
  static const textMuted = Color(0xff8a8a8a);

  /// 화면 배경
  static const background = Color(0xffffffff);

  /// 배경 위의 회색 면: 회색 버튼, 칩, 묶음 상자
  static const fill = Color(0xfff3f3ed);

  /// 보조 버튼 테두리
  static const border = Color(0xffc9c9c4);

  static const divider = Color(0xfff0f0ee);

  static const error = Color(0xffd32f2f);
}
