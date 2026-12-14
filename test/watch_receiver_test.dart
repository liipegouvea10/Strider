import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/watch/receptor_strider_watch.dart';

void main() {
  const owner = 'aaaaaaaa-aaaa-4111-8111-aaaaaaaaaaaa';
  const run = 'bbbbbbbb-bbbb-4111-8111-bbbbbbbbbbbb';
  Map<String, dynamic> envelope(Map<String, dynamic> data) => {
    'payload': base64Encode(utf8.encode(jsonEncode(data))),
  };
  test(
    'reads the signed payload identity without trusting filename or metadata',
    () {
      final e = envelope({'version': 1, 'owner': owner, 'run_id': run});
      e['owner'] = 'other-account';
      expect(identidadeEnvelope(e), {'owner': owner, 'run_id': run});
    },
  );
  test('rejects malformed, oversized and unsupported watch envelopes', () {
    for (final e in <Map<String, dynamic>>[
      {},
      {'payload': '%%%invalid'},
      {'payload': 'A' * 6000001},
      envelope({'version': 2, 'owner': owner, 'run_id': run}),
      envelope({'version': 1, 'owner': '../other', 'run_id': run}),
    ]) {
      expect(() => identidadeEnvelope(e), throwsFormatException);
    }
  });
}
