import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../quick_log/quick_log_sheet.dart';
import '../shared/wally_sheet.dart';
import '../shared/wally_motion_widgets.dart';
import '../theme/wally_theme.dart';

/// Opens an unrecognised SMS: the full message as received, why it isn't in
/// the ledger, and three actions. Sharing goes through a redacted preview step
/// first, so masked spans are visible before the share sheet opens (§6.4,
/// FR-09, CLO-2).
Future<void> showRedactedPreviewSheet(
  BuildContext context, {
  required RawMessage raw,
}) {
  return showWallySheet<void>(
    context: context,
    builder: (sheetContext) =>
        _RedactedPreviewSheetBody(raw: raw, parentContext: context),
  );
}

class _RedactedPreviewSheetBody extends ConsumerStatefulWidget {
  const _RedactedPreviewSheetBody({
    required this.raw,
    required this.parentContext,
  });

  final RawMessage raw;
  final BuildContext parentContext;

  @override
  ConsumerState<_RedactedPreviewSheetBody> createState() =>
      _RedactedPreviewSheetBodyState();
}

class _RedactedPreviewSheetBodyState
    extends ConsumerState<_RedactedPreviewSheetBody> {
  bool _busy = false;
  bool _previewing = false;
  bool _revealed = false;

  List<InlineSpan> _buildHighlightedSpans(
    BuildContext context,
    RedactedAlert redacted,
  ) {
    final semantic = WallyTheme.semanticOf(context);
    final text = redacted.text;
    final ranges = redacted.hiddenRanges;
    if (ranges.isEmpty) {
      return [TextSpan(text: text)];
    }

    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final range in ranges) {
      if (range.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, range.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(range.start, range.end),
          style: TextStyle(
            backgroundColor: semantic.warningContainer,
            color: semantic.onWarningContainer,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      cursor = range.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return spans;
  }

  Future<void> _onShare(String redactedText) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(smsBridgeProvider)
          .shareText(text: redactedText, subject: 'Wally redacted MoMo sample');
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onRecord() {
    if (_busy) return;
    Navigator.of(context).pop();
    if (widget.parentContext.mounted) {
      showRecordMessageSheet(widget.parentContext, raw: widget.raw);
    }
  }

  Future<void> _onDismiss() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final sortService = ref.read(sortServiceProvider);
      final messenger = ScaffoldMessenger.maybeOf(context);
      final token = await sortService.dismissUnrecognised([widget.raw.id]);
      if (!mounted) return;
      Navigator.of(context).pop();
      showWallyUndoSnackBarWithMessenger(
        messenger,
        message: 'Unrecognised message dismissed',
        onUndo: () => sortService.undo(token),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _previewing ? _previewStep(context) : _messageStep(context),
        ),
      ),
    );
  }

  Widget _messageBox(BuildContext context, Widget child) {
    final brand = WallyTheme.brandOf(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: brand.inset,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }

  List<Widget> _messageStep(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final nowUtc = ref.watch(clockProvider)();
    final blur =
        ref.watch(appStateStreamProvider).asData?.value.balanceBlur ?? false;
    final hidden = blur && !_revealed;
    final bodyStyle = theme.textTheme.bodyLarge?.copyWith(height: 1.45);

    return [
      WallySheetHeader(
        leading: WallySheetDismissButton(
          label: 'Cancel',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: "Wally couldn't read this",
      ),
      const SizedBox(height: 4),
      Text(
        "This wording is new to Wally, so it isn't in your totals",
        style: theme.textTheme.bodyMedium?.copyWith(color: semantic.mutedText),
      ),
      const SizedBox(height: 16),
      Text(
        '${widget.raw.sender} · ${AccraTime.formatRelativeDateTime(widget.raw.receivedAt, nowUtc: nowUtc)}',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: semantic.mutedText,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      const SizedBox(height: 8),
      _messageBox(
        context,
        hidden
            // Hide amounts is on: the message holds amounts, so it stays
            // covered until the user asks for it.
            ? Row(
                children: [
                  Expanded(
                    child: Text(
                      'Message hidden',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: semantic.mutedText,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('unrecognised_reveal_button'),
                    onPressed: () => setState(() => _revealed = true),
                    style: TextButton.styleFrom(
                      foregroundColor: brand.primaryFill,
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('Show'),
                  ),
                ],
              )
            : Text(
                widget.raw.body,
                key: const ValueKey('unrecognised_full_text'),
                style: bodyStyle,
              ),
      ),
      const SizedBox(height: 24),
      WallyTactilePress(
        enabled: !_busy,
        child: FilledButton(
          key: const ValueKey('record_unrecognised_button'),
          onPressed: _busy ? null : _onRecord,
          style: FilledButton.styleFrom(
            backgroundColor: brand.primaryFill,
            foregroundColor: brand.onPrimaryFill,
            shape: const StadiumBorder(),
            minimumSize: const Size.fromHeight(48),
          ),
          child: const Text('Record it myself'),
        ),
      ),
      const SizedBox(height: 8),
      WallyTactilePress(
        enabled: !_busy,
        child: OutlinedButton.icon(
          key: const ValueKey('share_redacted_start_button'),
          onPressed: _busy ? null : () => setState(() => _previewing = true),
          style: OutlinedButton.styleFrom(
            foregroundColor: brand.primaryFill,
            side: WallyTheme.cardOutline(context),
            shape: const StadiumBorder(),
            minimumSize: const Size.fromHeight(48),
          ),
          icon: const Icon(Icons.ios_share, size: 20),
          label: const Text('Share a redacted sample'),
        ),
      ),
      const SizedBox(height: 4),
      TextButton(
        key: const ValueKey('dismiss_unrecognised_button'),
        onPressed: _busy ? null : _onDismiss,
        style: TextButton.styleFrom(
          foregroundColor: semantic.mutedText,
          minimumSize: const Size.fromHeight(48),
        ),
        child: const Text('Dismiss'),
      ),
    ];
  }

  List<Widget> _previewStep(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final redacted = AlertRedactor().redactWithRanges(widget.raw.body);

    return [
      WallySheetHeader(
        title: 'Redacted sample',
        leading: IconButton(
          key: const ValueKey('redacted_back_button'),
          tooltip: 'Back',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => setState(() => _previewing = false),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        'Only what you share leaves this phone',
        style: theme.textTheme.bodyMedium?.copyWith(color: semantic.mutedText),
      ),
      const SizedBox(height: 16),
      _messageBox(
        context,
        Text.rich(
          TextSpan(
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
            children: _buildHighlightedSpans(context, redacted),
          ),
          key: const ValueKey('redacted_preview_text'),
        ),
      ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: Container(
          key: const ValueKey('redacted_legend_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: semantic.warningContainer,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            'Hidden before sharing',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.onWarningContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      const SizedBox(height: 24),
      WallyTactilePress(
        enabled: !_busy,
        child: FilledButton.icon(
          key: const ValueKey('share_redacted_button'),
          onPressed: _busy ? null : () => _onShare(redacted.text),
          style: FilledButton.styleFrom(
            backgroundColor: brand.primaryFill,
            foregroundColor: brand.onPrimaryFill,
            shape: const StadiumBorder(),
            minimumSize: const Size.fromHeight(48),
          ),
          icon: const Icon(Icons.ios_share, size: 20),
          label: const Text('Share'),
        ),
      ),
    ];
  }
}
