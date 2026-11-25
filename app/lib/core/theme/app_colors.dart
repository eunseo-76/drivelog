import 'package:flutter/material.dart';

/// 앱에서 쓰는 색상 정리
abstract final class AppColors {
  /// 버튼, 입력 칸 테두리 같은 강조
  static const primary = Color(0xff1a1a1a);

  /// 기본 글자
  static const textPrimary = Color(0xff1a1a1a);

  /// 보조 글자
  static const textSecondary = Color(0xff666666);

  /// textPrimary보다 연하고 textSecondary보다 진한 글자: 현황의 지난 근무 줄, 근무 없는 차 이름
  static const textBody = Color(0xff444444);

  // primary 위의 글자, 아이콘
  static const textOnPrimary = Color(0xffffffff);

  /// 흐린 글자, 부제목
  static const textMuted = Color(0xff8a8a8a);

  /// 화면 배경
  static const background = Color(0xffffffff);

  /// 배경 위의 회색 면: 회색 버튼, 칩, 묶음 상자
  static const fill = Color(0xfff3f3ed);

  /// fill보다 진한 면: 여기서 내릴 물건 카드
  static const fillStrong = Color(0xffe6e4da);

  /// 보조 버튼 테두리
  static const border = Color(0xffc9c9c4);

  /// border보다 연한 테두리: 시트의 손잡이, 고르기 버튼
  static const borderSoft = Color(0xffdadad6);

  static const divider = Color(0xfff0f0ee);

  /// 달력·그래프의 토·일 날짜
  static const weekend = Color(0xffc8413b);

  static const error = Color(0xffd32f2f);

  /// 주의 꼬리표 (바탕, 글자). 예: 기지 다름
  static const warning = (bg: Color(0xfffdf0e1), text: Color(0xff8a4b00));

  /// 기록 종류 꼬리표 (바탕, 글자): 인수, 인계
  static const pickupTag = (bg: Color(0xffe6f1fb), text: Color(0xff0c447c));
  static const dropoffTag = (bg: Color(0xff444444), text: Color(0xffffffff));

  /// 근무 시간 막대(분석 · 기사): 칸 색과 그 위 글자 색.
  static const timeDrive = (bg: Color(0xff2f2f2d), text: Color(0xffffffff));
  static const timeEmpty = (bg: Color(0xff8e8c85), text: Color(0xffffffff));
  static const timeStay = (bg: Color(0xffc9c6bc), text: Color(0xff1a1a1a));
  static const timeBaseWait = (bg: Color(0xffefeeea), text: Color(0xff1a1a1a));

  /// 여러 사람을 나눈 막대의 칸 색 차례: 검정 → 회색 → 연회색. 분석 · 차량의 기사별 km.
  static const barShades = [timeDrive, timeEmpty, timeStay, timeBaseWait];

  /// 고객사 색 (칩 바탕, 칩 글자, 분석 막대). 서버 Customer.color 값과 짝.
  static const customerRed = (
    bg: Color(0xfffcebeb),
    text: Color(0xff791f1f),
    bar: Color(0xffc8413b),
  );
  static const customerOrange = (
    bg: Color(0xfffaece7),
    text: Color(0xff712b13),
    bar: Color(0xffd9622b),
  );
  static const customerGreen = (
    bg: Color(0xffe1f5ee),
    text: Color(0xff085041),
    bar: Color(0xff0f7a5f),
  );
  static const customerPurple = (
    bg: Color(0xffeeedfe),
    text: Color(0xff3c3489),
    bar: Color(0xff5b4fc4),
  );
  static const customerBlue = (
    bg: Color(0xffe6f1fb),
    text: Color(0xff0c447c),
    bar: Color(0xff2f74c0),
  );
  static const customerGray = (
    bg: Color(0xfff2f2ef),
    text: Color(0xff444444),
    bar: Color(0xff8a8a8a),
  );
}
