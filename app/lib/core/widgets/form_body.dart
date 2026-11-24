import 'package:flutter/material.dart';

/// 입력 화면 틀: 위쪽 칸들은 스크롤, [bottom](제출 버튼)은 맨 아래 고정.
/// 키보드가 올라와도 칸이 넘치지 않고 버튼은 키보드 바로 위에 남는다.
class FormBody extends StatelessWidget {
  const FormBody({super.key, required this.fields, required this.bottom});

  final List<Widget> fields;
  final Widget bottom;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: fields,
            ),
          ),
        ),
        const SizedBox(height: 16),
        bottom,
      ],
    );
  }
}
