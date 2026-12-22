import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../data/db/default_categories.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/wally_guide.dart';
import '../../providers/app_providers.dart';
import '../shared/wally_card.dart';
import '../shared/wally_hint.dart';
import '../theme/wally_theme.dart';

/// Today's guidance, one piece at a time: what Safe-to-Spend means as soon as
/// a budget exists, otherwise the Get started steps still open.
class TodayGuides extends ConsumerWidget {
  const TodayGuides({
    super.key,
    required this.hasBudget,
    required this.toSortCount,
    required this.transactions,
    required this.permissionState,
    required this.onSetBudget,
    required this.onSort,
    required this.onQuickLog,
    required this.onEnableCapture,
  });

  final bool hasBudget;
  final int toSortCount;
  final List<TransactionWithCategory> transactions;
  final SmsPermissionState? permissionState;
  final VoidCallback onSetBudget;
  final VoidCallback onSort;
  final VoidCallback onQuickLog;
  final VoidCallback onEnableCapture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (hasBudget && ref.watch(showGuideProvider(WallyGuide.safeToSpend))) {
      return const Padding(
        padding: EdgeInsets.only(top: 16),
        child: WallyHint(
          guide: WallyGuide.safeToSpend,
          gapBelow: 0,
          title: 'What Safe-to-Spend means',
          body:
              "It's what's left of your budget, shared over the days left. "
              'Spend less today and tomorrow goes up.',
        ),
      );
    }
    if (!ref.watch(showGuideProvider(WallyGuide.getStarted))) {
      return const SizedBox.shrink();
    }

    final captureOn = permissionState == SmsPermissionState.granted;
    final sorted = transactions.any(
      (t) =>
          t.transaction.type == TransactionType.transferOut &&
          t.transaction.userEdited &&
          t.category.id != DefaultCategoryIds.notSortedYet,
    );
    final logged = transactions.any(
      (t) =>
          t.transaction.source == TxnSource.quickLog ||
          t.transaction.source == TxnSource.manual,
    );
    final steps = [
      // Once refused, the capture banner above already offers this.
      if (permissionState == SmsPermissionState.notAsked)
        _Step(
          id: 'capture',
          title: 'Turn on MoMo capture',
          detail: 'Wally logs your MTN MoMo alerts by itself',
          done: false,
          onTap: onEnableCapture,
        ),
      _Step(
        id: 'budget',
        title: 'Set a monthly budget',
        detail: "See what's safe to spend each day",
        done: hasBudget,
        onTap: onSetBudget,
      ),
      if (sorted || toSortCount > 0)
        _Step(
          id: 'sort',
          title: 'Sort your first send',
          detail: 'Tell Wally what the money was for',
          done: sorted,
          onTap: onSort,
        ),
      _Step(
        id: 'log',
        title: 'Log something you paid in cash',
        detail: 'Tap + beside the tabs any time',
        done: logged,
        onTap: onQuickLog,
      ),
    ];
    void finish() => unawaited(
      ref
          .read(databaseProvider)
          .appStateDao
          .markGuideSeen(WallyGuide.getStarted),
    );

    if (steps.every((s) => s.done)) {
      // Remember it, so removing the budget later doesn't bring the card back.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) finish();
      });
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: WallyCard(
        key: const ValueKey('get_started_card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Get started',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('get_started_dismiss'),
                    tooltip: 'Hide Get started',
                    onPressed: finish,
                    icon: Icon(Icons.close, color: semantic.mutedText),
                  ),
                ],
              ),
            ),
            if (!captureOn)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'Wally works without MoMo alerts too. Log what you spend '
                  'and it does the sums.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: semantic.mutedText,
                  ),
                ),
              ),
            for (var i = 0; i < steps.length; i++) ...[
              if (i > 0) const WallyCardDivider(indent: 52),
              _StepRow(step: steps[i]),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _Step {
  const _Step({
    required this.id,
    required this.title,
    required this.detail,
    required this.done,
    required this.onTap,
  });

  final String id;
  final String title;
  final String detail;
  final bool done;
  final VoidCallback onTap;
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step});

  final _Step step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final onTap = step.done ? null : step.onTap;
    return Semantics(
      container: true,
      button: !step.done,
      label: step.done
          ? '${step.title}, done'
          : '${step.title}, ${step.detail}',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('get_started_${step.id}'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
            child: Row(
              children: [
                Icon(
                  step.done ? Icons.check_circle : Icons.circle_outlined,
                  size: 24,
                  color: step.done ? semantic.positive : semantic.mutedText,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: step.done ? semantic.mutedText : null,
                        ),
                      ),
                      if (!step.done)
                        Text(
                          step.detail,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: semantic.mutedText,
                          ),
                        ),
                    ],
                  ),
                ),
                if (!step.done)
                  Icon(Icons.chevron_right, color: semantic.mutedText),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
