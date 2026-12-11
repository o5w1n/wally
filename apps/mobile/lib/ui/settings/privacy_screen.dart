import 'package:material_ui/material_ui.dart';

import '../theme/wally_theme.dart';

/// Plain-language privacy explanation (ETH-1, Act 843).
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);

    return Scaffold(
      key: const ValueKey('privacy_screen'),
      appBar: AppBar(title: const Text('Privacy')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Your money data stays on your phone',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          _PrivacyPoint(
            title: 'What Wally reads',
            body:
                'Wally only queries SMS messages from MTN\'s MoMo sender (MobileMoney). Personal messages, bank texts, and OTP codes from other senders are never read into memory.',
            mutedColor: semantic.mutedText,
          ),
          _PrivacyPoint(
            title: 'What is stored on your phone',
            body:
                'Your parsed MoMo transactions, categories, counterparty rules, and monthly budget are stored locally in an SQLite database on this device.',
            mutedColor: semantic.mutedText,
          ),
          _PrivacyPoint(
            title: 'Nothing is sent anywhere',
            body:
                'Release builds of Wally have no internet permission at all. No analytics, no crash reporters, and no cloud sync.',
            mutedColor: semantic.mutedText,
          ),
          _PrivacyPoint(
            title: 'What leaves only when you choose',
            body:
                'Data leaves your phone only if you explicitly tap Share on a redacted Unrecognised sample or export your ledger.',
            mutedColor: semantic.mutedText,
          ),
        ],
      ),
    );
  }
}

class _PrivacyPoint extends StatelessWidget {
  const _PrivacyPoint({
    required this.title,
    required this.body,
    required this.mutedColor,
  });

  final String title;
  final String body;
  final Color mutedColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: mutedColor,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
