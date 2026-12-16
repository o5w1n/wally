import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../theme/wally_theme.dart';

/// Opens the redacted-preview and share/dismiss bottom sheet for an unrecognised SMS (FR-09, CLO-2).
Future<void> showRedactedPreviewSheet(
  BuildContext context, {
  required RawMessage raw,
}) {
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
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
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onDismiss() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final sortService = ref.read(sortServiceProvider);
      final messenger = ScaffoldMessenger.maybeOf(context);
      final token = await sortService.dismissUnrecognised(widget.raw.id);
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
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final redacted = AlertRedactor().redactWithRanges(widget.raw.body);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Cancel'),
                ),
                const Spacer(),
                Text(
                  'Unrecognised message',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                const SizedBox(width: 64),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'From ${widget.raw.sender} · ${AccraTime.formatDateTime(widget.raw.receivedAt)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.mutedText,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: brand.subtleTrack),
              ),
              child: Text.rich(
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
                  borderRadius: BorderRadius.circular(6),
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
            const SizedBox(height: 8),
            Text(
              'Highlighted parts have been hidden. Only what you share leaves this phone.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.mutedText,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const ValueKey('share_redacted_button'),
              onPressed: _busy ? null : () => _onShare(redacted.text),
              style: FilledButton.styleFrom(
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.share_outlined),
              label: const Text('Share redacted sample'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              key: const ValueKey('dismiss_unrecognised_button'),
              onPressed: _busy ? null : _onDismiss,
              style: OutlinedButton.styleFrom(
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Dismiss message'),
            ),
          ],
        ),
      ),
    );
  }
}
