import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../quick_log/amount_input_formatter.dart';
import '../theme/wally_theme.dart';
import 'onboarding_illustrations.dart';

/// Optional single-question monthly budget setup at the end of onboarding (09).
class OnboardingBudgetScreen extends ConsumerStatefulWidget {
  const OnboardingBudgetScreen({super.key});

  @override
  ConsumerState<OnboardingBudgetScreen> createState() =>
      _OnboardingBudgetScreenState();
}

class _OnboardingBudgetScreenState
    extends ConsumerState<OnboardingBudgetScreen> {
  final _amountController = TextEditingController();
  int _cycleStartDay = 1;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(budgetPlanStreamProvider).asData?.value;
    if (existing != null) {
      _cycleStartDay = existing.cycleStartDay;
      if (existing.budgetPesewas != null) {
        _amountController.text = Money.formatPlain(existing.budgetPesewas!);
      }
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _saveAndFinish() async {
    if (_saving) return;
    final raw = _amountController.text.trim();
    final pesewas = Money.tryParsePesewas(raw);
    if (pesewas == null || pesewas <= 0) {
      setState(() {
        _errorText = 'Enter an amount above GH₵0.00';
      });
      return;
    }
    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      final db = ref.read(databaseProvider);
      await db.budgetPlanDao.updatePlan(
        cycleStartDay: _cycleStartDay,
        budgetPesewas: pesewas,
      );
      await db.appStateDao.setOnboardingDone(true);
      if (!mounted) return;
      context.go('/today');
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _skipAndFinish() async {
    if (_saving) return;
    setState(() {
      _saving = true;
    });
    try {
      await ref.read(databaseProvider).appStateDao.setOnboardingDone(true);
      if (!mounted) return;
      context.go('/today');
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final refOutflow = ref.watch(onboardingReferenceOutflowProvider);
    final raw = _amountController.text.trim();
    final parsed = Money.tryParsePesewas(raw);
    final canSave = parsed != null && parsed > 0;
    final preview = canSave
        ? ref.watch(safeToSpendPreviewProvider(parsed))
        : null;
    final String helper;
    if (!canSave && raw.isNotEmpty) {
      helper = 'Enter an amount above GH₵0.00';
    } else if (preview == null) {
      helper = 'Resets on the 1st. Set your payday in Settings';
    } else if (preview.safeTodayPesewas <= 0) {
      helper =
          'You\'ve already spent ${Money.formatGhs(preview.totals.totalOutflow)} this cycle';
    } else {
      final days = preview.daysLeft;
      helper =
          'About ${Money.formatGhs(preview.safeTodayPesewas)} a day for the next $days ${days == 1 ? 'day' : 'days'}';
    }

    final overlayStyle =
        (theme.brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        key: const ValueKey('onboarding_budget_screen'),
        backgroundColor: brand.surface,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 40, 24, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(
                            child: BudgetWalletCoinIllustration(size: 88),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Set a monthly budget',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontSize: 28,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: brand.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'It sets your daily Safe\u2011to\u2011Spend',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontSize: 16,
                              height: 1.45,
                              color: brand.mutedInk,
                            ),
                          ),
                          const SizedBox(height: 32),
                          TextField(
                            key: const ValueKey(
                              'onboarding_budget_amount_field',
                            ),
                            controller: _amountController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [AmountInputFormatter()],
                            // Keeps GH₵ beside the first digit.
                            textAlign: TextAlign.start,
                            style: theme.textTheme.displaySmall?.copyWith(
                              fontSize: 40,
                              fontWeight: FontWeight.w600,
                              color: brand.ink,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                            decoration: InputDecoration(
                              labelText: 'Monthly budget',
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.never,
                              floatingLabelAlignment:
                                  FloatingLabelAlignment.center,
                              labelStyle: TextStyle(
                                fontSize: 16,
                                color: brand.mutedInk,
                              ),
                              prefixText: 'GH₵ ',
                              prefixStyle: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w500,
                                color: brand.mutedInk,
                              ),
                              filled: true,
                              fillColor: brand.raisedSurface,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(
                                  color: brand.subtleBorder,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(
                                  color: brand.subtleBorder,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(
                                  color: brand.primaryFill,
                                  width: 2,
                                ),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(
                                  color: theme.colorScheme.error,
                                  width: 1.5,
                                ),
                              ),
                              focusedErrorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(
                                  color: theme.colorScheme.error,
                                  width: 2,
                                ),
                              ),
                              errorText: _errorText,
                            ),
                            onChanged: (_) {
                              setState(() {
                                _errorText = null;
                              });
                            },
                          ),
                          if (refOutflow != null && refOutflow.isFullMonth) ...[
                            const SizedBox(height: 16),
                            Center(
                              child: TextButton.icon(
                                key: const ValueKey(
                                  'onboarding_use_reference_button',
                                ),
                                onPressed: _saving
                                    ? null
                                    : () {
                                        setState(() {
                                          _amountController.text =
                                              Money.formatPlain(
                                                refOutflow.outflowPesewas,
                                              );
                                          _errorText = null;
                                        });
                                      },
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  shape: const StadiumBorder(),
                                  backgroundColor: brand.stepBadgeBg,
                                  foregroundColor: brand.ink,
                                  textStyle: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                icon: const Icon(Icons.history, size: 18),
                                label: Text(
                                  'Same as last month: ${Money.formatGhs(refOutflow.outflowPesewas)}',
                                  semanticsLabel:
                                      'Use the same as last month: ${spokenCedis(refOutflow.outflowPesewas)}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Text(
                            helper,
                            key: const ValueKey('onboarding_budget_helper'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontSize: 14,
                              height: 1.4,
                              color: brand.mutedInk,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          key: const ValueKey('onboarding_save_budget_button'),
                          onPressed: _saving || !canSave
                              ? null
                              : _saveAndFinish,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(56),
                            shape: const StadiumBorder(),
                            backgroundColor: brand.primaryFill,
                            foregroundColor: brand.onPrimaryFill,
                            textStyle: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: Text(
                            canSave
                                ? 'Save ${Money.formatGhs(parsed)} budget'
                                : 'Save budget',
                            semanticsLabel: canSave
                                ? 'Save ${spokenCedis(parsed)} budget'
                                : null,
                            style: const TextStyle(
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          key: const ValueKey('onboarding_skip_budget_button'),
                          onPressed: _saving ? null : _skipAndFinish,
                          style: TextButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            foregroundColor: brand.ink,
                            textStyle: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          child: const Text('Skip for now'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
