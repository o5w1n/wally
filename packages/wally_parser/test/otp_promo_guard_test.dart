import 'package:test/test.dart';
import 'package:wally_parser/wally_parser.dart';

void main() {
  group('OtpPromoGuard.check', () {
    test('rejects OTP, verification code, and PIN messages', () {
      expect(
        OtpPromoGuard.check('Your OTP to approve GHS 500.00 is 491202'),
        isNotNull,
      );
      expect(OtpPromoGuard.check('Verification code: 839201'), isNotNull);
      expect(OtpPromoGuard.check('Do not share your MoMo PIN'), isNotNull);
      expect(
        OtpPromoGuard.check('Use this one-time password to continue'),
        isNotNull,
      );
    });

    test('rejects failed, declined, unsuccessful, and insufficient balance messages', () {
      expect(
        OtpPromoGuard.check(
          'Your payment of GHS 50.00 failed due to insufficient balance',
        ),
        isNotNull,
      );
      expect(OtpPromoGuard.check('Transaction declined'), isNotNull);
      expect(OtpPromoGuard.check('Your transfer was unsuccessful'), isNotNull);
      expect(
        OtpPromoGuard.check('Insufficient balance to complete request'),
        isNotNull,
      );
    });

    test('rejects promo and bonus messages', () {
      expect(OtpPromoGuard.check('Enjoy 50% bonus airtime today'), isNotNull);
      expect(
        OtpPromoGuard.check('New weekend promo on data bundles'),
        isNotNull,
      );
    });

    test('allows legitimate transaction messages and avoids word-boundary false positives', () {
      expect(
        OtpPromoGuard.check(
          'Payment made for GHS 40.00 to KOFI ADJEI MENSAH. '
          'Current Balance: GHS 801.53. Available Balance: GHS 801.53. '
          'Reference: Food. Transaction ID: 90007948831. '
          'Fee charged: GHS 0.00 TAX charged: GHS 0.00.',
        ),
        isNull,
      );
      expect(
        OtpPromoGuard.check(
          'Payment made for opinion survey and spinning class',
        ),
        isNull,
      );
    });

    test(
      'rejects none of the 103 real Quail MTN fixtures',
      () {},
      skip: 'Awaiting Task 4 Quail fixtures',
    );
  });
}
