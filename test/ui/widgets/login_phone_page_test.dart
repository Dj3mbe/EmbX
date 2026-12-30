import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/ui/widgets/login_scaffold.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final size in const [
    Size(360, 640),
    Size(384, 832),
    Size(832, 384),
    Size(800, 1280),
  ]) {
    testWidgets('a phone sign-in page fits ${size.width} x ${size.height}', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      expect(PlatformDetection.isTV, isFalse);
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: LoginPhonePage(
            onBack: () {},
            footer: const Text('EmbX'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < 5; i++)
                  LoginPhoneCard(
                    icon: Icons.dns_rounded,
                    title: 'Server $i',
                    subtitle: 'Found on your network',
                    onTap: () => opened++,
                  ),
                LoginPhoneButton(label: 'Sign In', onPressed: () {}),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Server 4'));
      await tester.pump();
      await tester.tap(find.text('Server 4'));
      expect(opened, 1);
    });
  }
}
