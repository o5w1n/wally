import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/wally_card.dart';
import '../shared/wally_page_header.dart';
import '../theme/wally_theme.dart';

/// Icon, one-line claim, and the detail it opens to.
typedef ExplainerClaim = (IconData, String, String);

/// A page of one-line claims, each opening to its full detail.
class ExplainerPage extends StatelessWidget {
  const ExplainerPage({
    super.key,
    required this.title,
    required this.headline,
    required this.claims,
    required this.claimKeyPrefix,
    this.footer,
  });

  final String title;
  final String headline;
  final List<ExplainerClaim> claims;
  final String claimKeyPrefix;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wallyPageOverlayStyle(context),
      child: Scaffold(
        backgroundColor: brand.page,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WallyPageHeader(
              title: title,
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(
                      headline,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  WallyCard(
                    child: Column(
                      children: [
                        for (var i = 0; i < claims.length; i++) ...[
                          if (i > 0) const WallyCardDivider(indent: 56),
                          _ExplainerRow(
                            key: ValueKey('${claimKeyPrefix}_$i'),
                            icon: claims[i].$1,
                            claim: claims[i].$2,
                            detail: claims[i].$3,
                          ),
                        ],
                      ],
                    ),
                  ),
                  ?footer,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExplainerRow extends StatefulWidget {
  const _ExplainerRow({
    super.key,
    required this.icon,
    required this.claim,
    required this.detail,
  });

  final IconData icon;
  final String claim;
  final String detail;

  @override
  State<_ExplainerRow> createState() => _ExplainerRowState();
}

class _ExplainerRowState extends State<_ExplainerRow> {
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
                        const SizedBox(height: 8),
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
