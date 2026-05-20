import 'package:benchvault/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('BenchVault shell renders', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const BenchVaultApp());
    await tester.pump();

    expect(find.text('BenchVault'), findsOneWidget);
    expect(find.byTooltip('BenchVault help'), findsOneWidget);
    expect(find.textContaining('Back Up'), findsWidgets);
  });
}
