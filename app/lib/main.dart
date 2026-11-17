import 'package:drivelog/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router.dart';

void main() {
  runApp(const ProviderScope(child: DrivelogApp()));
}

class DrivelogApp extends ConsumerWidget {
  const DrivelogApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: '두발 운행 기록',
      routerConfig: ref.watch(routerProvider),
      theme: AppTheme.light,
    );
  }
}
