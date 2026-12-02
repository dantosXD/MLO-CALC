import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loan_ranger/src/features/updater/application/providers/update_notifier.dart';
import 'package:loan_ranger/src/features/updater/domain/models/release_info.dart';
import 'package:loan_ranger/src/features/updater/domain/models/update_check_result.dart';
import 'package:loan_ranger/src/features/updater/domain/services/update_service.dart';
import 'package:loan_ranger/src/features/updater/presentation/widgets/update_dialog.dart';
import 'package:provider/provider.dart';

class _PermissionDeniedUpdateService extends UpdateService {
  _PermissionDeniedUpdateService() : super(currentVersion: '1.0.1');

  @override
  Future<UpdateCheckResult> checkForUpdate() async =>
      UpdateCheckResult.available(
        const ReleaseInfo(
          version: '1.0.67',
          releaseNotes: 'Fixes',
          apkDownloadUrl: 'https://example.com/app.apk',
        ),
      );

  @override
  Future<bool> canInstallApk() async => false;

  @override
  Future<void> openInstallPermissionSetting() async {}
}

void main() {
  testWidgets(
    'UpdateDialog shows Permission Needed title when Settings required',
    (tester) async {
      final notifier = UpdateNotifier(
        service: _PermissionDeniedUpdateService(),
      );
      await notifier.checkForUpdate();
      await notifier.install();

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: notifier,
          child: const MaterialApp(home: Scaffold(body: UpdateDialog())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Permission Needed'), findsOneWidget);
      expect(find.text('Open Settings'), findsOneWidget);
      expect(find.text('Download Failed'), findsNothing);
    },
  );
}
