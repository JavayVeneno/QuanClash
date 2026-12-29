import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/common/qr_code.dart';

void main() {
  group('QrCodeEncoder', () {
    test('returns null for empty input or over-capacity payload', () {
      expect(QrCodeEncoder.encode(''), isNull);
      expect(QrCodeEncoder.encode('a' * 4000), isNull);
    });

    test('encodes short and medium proxy URIs with valid structural invariants', () {
      const payloads = [
        'HELLO WORLD',
        'trojan://secret@hk.example.com:443?sni=hk.example.com#HK-01',
        'vless://11111111-2222-3333-4444-555555555555@us.example.com:443?encryption=none&security=reality&pbk=PUBKEY&sid=0123&sni=www.microsoft.com&fp=chrome#🇺🇸 美国节点',
      ];
      for (final text in payloads) {
        final matrix = QrCodeEncoder.encode(text);
        expect(matrix, isNotNull, reason: 'Failed to encode $text');
        final m = matrix!;
        expect(m.size, m.version * 4 + 17);
        // Three finder pattern corners & centers are dark.
        expect(m.isDark(0, 0), isTrue);
        expect(m.isDark(3, 3), isTrue);
        expect(m.isDark(0, m.size - 1), isTrue);
        expect(m.isDark(m.size - 1, 0), isTrue);
        // Separator around top-left finder is light.
        expect(m.isDark(0, 7), isFalse);
        expect(m.isDark(7, 0), isFalse);
        // Mandatory dark module at (size - 8, 8).
        expect(m.isDark(m.size - 8, 8), isTrue);
      }
    });

    test('falls back to low ECC level for payloads exceeding medium capacity', () {
      final largePayload = 'A' * 2500;
      final matrix = QrCodeEncoder.encode(largePayload);
      expect(matrix, isNotNull);
      expect(matrix!.errorCorrectionLevel, QrErrorCorrectionLevel.low);
      expect(matrix.version, greaterThanOrEqualTo(37));
    });
  });
}
