import 'package:flutter_test/flutter_test.dart';
import 'package:strata_remote/wol.dart';
import 'package:strata_remote/api.dart';

void main() {
  group('Wake-on-LAN', () {
    test('packet structure: 6x0xFF + 16xMAC = 102 bytes', () {
      final p = Wol.buildPacket('AA:BB:CC:DD:EE:FF');
      expect(p.length, 102);
      for (var i = 0; i < 6; i++) {
        expect(p[i], 0xFF);
      }
      expect(p.sublist(6, 12), [0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0xFF]);
      expect(p.sublist(96, 102), [0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0xFF]);
    });

    test('MAC validation accepts common formats', () {
      expect(Wol.validate('AA:BB:CC:DD:EE:FF'), isTrue);
      expect(Wol.validate('aa-bb-cc-dd-ee-ff'), isTrue);
      expect(Wol.validate('AABBCCDDEEFF'), isTrue);
      expect(Wol.validate('12345'), isFalse);
      expect(Wol.validate(''), isFalse);
    });
  });

  group('SpeedResult', () {
    test('generation time excludes TTFT, tok/s computed', () {
      const r = SpeedResult(0.5, 3.0, 120, true);
      expect(r.genSeconds, 2.5);
      expect(r.tokPerSec, closeTo(48.0, 0.001));
    });

    test('TTFT >= total falls back to total', () {
      const r = SpeedResult(3.0, 3.0, 30, false);
      expect(r.genSeconds, 3.0);
      expect(r.tokPerSec, closeTo(10.0, 0.001));
    });

    test('zero tokens gives zero speed', () {
      const r = SpeedResult(1.0, 2.0, 0, false);
      expect(r.tokPerSec, 0);
    });
  });
}