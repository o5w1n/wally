import 'package:material_ui/material_ui.dart';

import 'explainer_page.dart';

/// Plain-language privacy explanation (ETH-1, Act 843): four one-line claims,
/// each opening to the full detail behind it.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const List<ExplainerClaim> _claims = [
    (
      Icons.sms_outlined,
      'Reads only MoMo alerts',
      "Wally only queries SMS messages from MTN's MoMo sender (MobileMoney). "
          'Personal messages, bank texts, and OTP codes from other senders are '
          'never read into memory.',
    ),
    (
      Icons.smartphone_outlined,
      'Stays on this phone',
      'Your parsed MoMo transactions, categories, counterparty rules, and '
          'monthly budget are stored locally in an SQLite database on this '
          'device.',
    ),
    (
      Icons.wifi_off_outlined,
      'Sends nothing anywhere',
      'Release builds of Wally have no internet permission at all. No '
          'analytics, no crash reporters, and no cloud sync.',
    ),
    (
      Icons.ios_share_outlined,
      'Shares only if you ask',
      'Data leaves your phone only if you explicitly tap Share on a redacted '
          'Unrecognised sample or export your ledger.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return const ExplainerPage(
      key: ValueKey('privacy_screen'),
      title: 'Privacy',
      headline: 'Your money data stays on your phone',
      claimKeyPrefix: 'privacy_claim',
      claims: _claims,
    );
  }
}
