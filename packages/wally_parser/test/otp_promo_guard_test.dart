import 'package:test/test.dart';
import 'package:wally_parser/wally_parser.dart';

import 'support/fixture_loader.dart';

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

    test('allows completed MoMo receipts even when reference or counterparty contains guard words', () {
      const staffBonusReceipt =
          'Payment received for GHS 250.00 from ACME LTD '
          'Current Balance: GHS 1,250.00 . Available Balance: GHS 1,250.00. '
          'Reference: Staff bonus. Transaction ID: 90007948832. '
          'TRANSACTION FEE: 0.00';
      const promoRefReceipt =
          'Payment made for GHS 45.00 to KOFI MENSAH. '
          'Current Balance: GHS 800.00. Available Balance: GHS 800.00. '
          'Reference: promo. Transaction ID: 90007948833. '
          'Fee charged: GHS 0.00 TAX charged: GHS 0.00.';
      const pinClinicReceipt =
          'Payment made for GHS 120.00 to PIN CLINIC. '
          'Current Balance: GHS 680.00. Available Balance: GHS 680.00. '
          'Reference: Checkup. Transaction ID: 90007948834. '
          'Fee charged: GHS 0.00 TAX charged: GHS 0.00.';

      expect(OtpPromoGuard.check(staffBonusReceipt), isNull);
      expect(OtpPromoGuard.check(promoRefReceipt), isNull);
      expect(OtpPromoGuard.check(pinClinicReceipt), isNull);
    });

    test('keeps an unread receipt that only mentions a PIN, bonus or promo', () {
      const receipt =
          'New wording for GHS 5.00 to SOMEBODY. Transaction Id: 90000000009. ';
      for (final tail in [
        'Never share your PIN.',
        'You got a bonus.',
        'Join our promo.',
      ]) {
        expect(OtpPromoGuard.check('$receipt$tail'), isNull, reason: tail);
      }
    });

    test('still drops codes and failures that carry an amount and an id', () {
      const base = 'GHS 5.00 to SOMEBODY. Transaction Id: 90000000009. ';
      for (final text in [
        '${base}Your OTP is 491202.',
        '${base}Verification code 491202.',
        '${base}Payment failed. Never share your PIN.',
        '${base}Bonus not applied, transaction declined.',
      ]) {
        expect(OtpPromoGuard.check(text), isNotNull, reason: text);
      }
    });

    test('needs both an amount and a transaction id to keep a message', () {
      expect(
        OtpPromoGuard.check('Enter your PIN to approve GHS 5.00'),
        isNotNull,
      );
      expect(
        OtpPromoGuard.check('Bonus! Transaction Id: 90000000009'),
        isNotNull,
      );
    });

    test('rejects none of the 112 real MTN fixtures', () {
      final fixtures = loadMomoFixtures();
      expect(fixtures.length, 112);

      final transactionalFixtures = fixtures
          .where((fixture) => fixture.folderName != 'unrecognised')
          .toList();
      expect(transactionalFixtures.length, 109);

      final coveredFolders = transactionalFixtures
          .map((fixture) => fixture.folderName)
          .toSet();
      expect(coveredFolders, {
        'transfer_in',
        'transfer_out',
        'cash_out',
        'cash_in',
        'bill_payment',
        'airtime_data',
        'bank_transfer_in',
        'bank_transfer_out',
        'interest',
        'reversal',
      });

      for (final fixture in transactionalFixtures) {
        expect(
          OtpPromoGuard.check(fixture.body),
          isNull,
          reason: 'fixture ${fixture.relativePath}',
        );
      }
    });
  });
}
