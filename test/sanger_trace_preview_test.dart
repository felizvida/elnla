import 'dart:convert';

import 'package:benchvault/src/sanger_trace_preview.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rejects non-ABIF bytes', () {
    expect(SangerTracePreview.fromBytes(utf8.encode('not a trace')), isNull);
  });

  test('uses a labeled fallback for marker-only ABIF bytes', () {
    final preview = SangerTracePreview.fromBytes(
      latin1.encode('ABIF synthetic trace PBAS PLOC DATA'),
    );

    expect(preview, isNotNull);
    expect(preview!.synthetic, isTrue);
    expect(preview.baseCount, greaterThan(10));
    expect(preview.channels, hasLength(4));
  });
}
