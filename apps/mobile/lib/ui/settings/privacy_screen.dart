import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/wally_card.dart';
import '../shared/wally_page_header.dart';
import '../theme/wally_theme.dart';

/// Plain-language privacy explanation (ETH-1, Act 843): four one-line claims,
/// each opening to the full detail behind it.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const List<(IconData, String, String)> _claims = [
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
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wallyPageOverlayStyle(context),
      child: Scaffold(
        key: const ValueKey('privacy_screen'),
        backgroundColor: brand.page,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WallyPageHeader(
              title: 'Privacy',
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: Text(
                      'Your money data stays on your phone',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  WallyCard(
                    child: Column(
                      children: [
                        for (var i = 0; i < _claims.length; i++) ...[
                          if (i > 0) const WallyCardDivider(indent: 56),
                          _PrivacyClaim(
                            key: ValueKey('privacy_claim_$i'),
                            icon: _claims[i].$1,
                            claim: _claims[i].$2,
                            detail: _claims[i].$3,
                          ),
                        ],
                      ],
                    ),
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

class _PrivacyClaim extends StatefulWidget {
  const _PrivacyClaim({
    super.key,
    required this.icon,
    required this.claim,
    required this.detail,
  });

  final IconData icon;
  final String claim;
  final String detail;

  @override
  State<_PrivacyClaim> createState() => _PrivacyClaimState();
}

class _PrivacyClaimState extends State<_PrivacyClaim> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    void toggle() => setState(() => _open = !_open);
    return Semantics(
      button: true,
      expanded: _open,
      hint: _open ? 'Tap to collapse' : 'Tap to expand',
      onTap: toggle,
      child: InkWell(
        onTap: toggle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                child: Icon(widget.icon, size: 22, color: semantic.mutedText),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: AnimatedSize(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  curve: WallyMotion.easeOut,
                  alignment: Alignment.topLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.claim,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (_open) ...[
                        const SizedBox(height: 6),
                        Text(
                          widget.detail,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: semantic.mutedText,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AnimatedRotation(
                turns: _open ? 0.5 : 0,
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                child: Icon(Icons.expand_more, color: semantic.mutedText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
