import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/wally_theme.dart';

/// Plain-language privacy explanation (ETH-1, Act 843).
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    const headerBrand = WallyBrandPalette.light;
    final canvas = theme.scaffoldBackgroundColor;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        key: const ValueKey('privacy_screen'),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: headerBrand.deepGreen,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(4, topInset + 4, 16, 10),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            Icons.arrow_back,
                            color: headerBrand.paper,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  'Privacy',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: headerBrand.paper,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                'Nothing leaves your phone',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: headerBrand.onGreenMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: 16,
                    decoration: BoxDecoration(
                      color: canvas,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  Text(
                    'Your money data stays on your phone',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _PrivacyPoint(
                    icon: Icons.sms_outlined,
                    tint: brand.primaryFill,
                    title: 'What Wally reads',
                    body: 'Wally only queries SMS messages from MTN\'s MoMo sender (MobileMoney). Personal messages, bank texts, and OTP codes from other senders are never read into memory.',
                    mutedColor: semantic.mutedText,
                  ),
                  const Divider(height: 1, indent: 56),
                  const SizedBox(height: 16),
                  _PrivacyPoint(
                    icon: Icons.storage_outlined,
                    tint: const Color(0xFF3B8296),
                    title: 'What is stored on your phone',
                    body: 'Your parsed MoMo transactions, categories, counterparty rules, and monthly budget are stored locally in an SQLite database on this device.',
                    mutedColor: semantic.mutedText,
                  ),
                  const Divider(height: 1, indent: 56),
                  const SizedBox(height: 16),
                  _PrivacyPoint(
                    icon: Icons.wifi_off_outlined,
                    tint: const Color(0xFF2F7D6E),
                    title: 'Nothing is sent anywhere',
                    body: 'Release builds of Wally have no internet permission at all. No analytics, no crash reporters, and no cloud sync.',
                    mutedColor: semantic.mutedText,
                  ),
                  const Divider(height: 1, indent: 56),
                  const SizedBox(height: 16),
                  _PrivacyPoint(
                    icon: Icons.ios_share_outlined,
                    tint: const Color(0xFF8E6BBF),
                    title: 'What leaves only when you choose',
                    body: 'Data leaves your phone only if you explicitly tap Share on a redacted Unrecognised sample or export your ledger.',
                    mutedColor: semantic.mutedText,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyPoint extends StatelessWidget {
  const _PrivacyPoint({
    required this.icon,
    required this.tint,
    required this.title,
    required this.body,
    required this.mutedColor,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String body;
  final Color mutedColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: tint.withValues(alpha: 0.14),
            child: Icon(
              icon,
              size: 20,
              color: legibleIconColor(
                tint,
                theme.scaffoldBackgroundColor,
                theme.brightness,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: mutedColor,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
