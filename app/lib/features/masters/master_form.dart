import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/widgets/form_body.dart';
import 'package:drivelog/core/widgets/submit_button.dart';
import 'package:flutter/material.dart';

/// 기준 정보 추가·수정 화면 틀(설계서 47~51): ‹ 제목, 칸들, 맨 아래 저장.
class MasterFormScaffold extends StatelessWidget {
  const MasterFormScaffold({
    super.key,
    required this.title,
    required this.fields,
    required this.canSave,
    required this.saving,
    required this.onSave,
    this.error,
  });

  final String title;
  final List<Widget> fields;
  final bool canSave;
  final bool saving;
  final VoidCallback onSave;

  /// 칸에 붙지 않는 오류. 예: 서버에 연결할 수 없습니다.
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: FormBody(
            fields: fields,
            bottom: SubmitButton(
              label: saving ? '저장 중…' : '저장',
              onPressed: saving || !canSave ? null : onSave,
              error: error,
            ),
          ),
        ),
      ),
    );
  }
}

/// 기준 정보 저장 실패를 칸별 안내와 화면 안내로 나눈다.
class MasterSaveErrors {
  const MasterSaveErrors({this.fields = const {}, this.general});

  /// 칸 이름(name 등) → 칸 아래에 띄울 안내
  final Map<String, String> fields;
  final String? general;

  factory MasterSaveErrors.from(ApiError error) {
    if (error.kind == ApiErrorKind.network) {
      return const MasterSaveErrors(general: '서버에 연결할 수 없습니다.');
    }
    final fields = <String, String>{};
    for (final item in error.items) {
      final field = item.field;
      if (field == null) continue;
      fields[field.split('.').first] = _messageFor(item);
    }
    if (fields.isEmpty) {
      return const MasterSaveErrors(general: '저장하지 못했습니다. 잠시 후 다시 시도해 주세요.');
    }
    return MasterSaveErrors(fields: fields);
  }

  static String _messageFor(ApiErrorItem item) => switch (item.code) {
    'unique' => '이미 있는 이름입니다.',
    'vehicle_in_use' => '근무 중인 차량은 사용 중지할 수 없습니다.',
    _ => item.message,
  };
}
