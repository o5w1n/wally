import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../quick_log/amount_input_formatter.dart';
import '../theme/wally_theme.dart';

/// Optional monthly budget setup at the end of onboarding (ONB-5).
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
        _amountController.text =
            Money.formatPlain(existing.budgetPesewas!);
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
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);
    final raw = _amountController.text.trim();
    final parsed = Money.tryParsePesewas(raw);
    final canSave = parsed != null && parsed > 0;

    return Scaffold(
      key: const ValueKey('onboarding_budget_screen'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CircleAvatar(
                      radius: 28,
                      backgroundColor: colors.primaryContainer,
                      child: Icon(
                        Icons.savings_outlined,
                        color: colors.onPrimaryContainer,
                        size: 28,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Set a monthly budget',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Wally uses one monthly budget to show your daily Safe-to-Spend. You can change or skip this anytime.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: semantic.mutedText,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    key: const ValueKey('onboarding_budget_amount_field'),
                    controller: _amountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [AmountInputFormatter()],
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      labelText: 'Monthly budget (GH₵)',
                      prefixText: 'GH₵ ',
                      hintText: '1500.00',
                      border: const OutlineInputBorder(),
                      errorText: _errorText,
                    ),
                    onChanged: (_) {
                      setState(() {
                        _errorText = null;
                      });
                    },
                  ),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<int>(
                    key: const ValueKey('onboarding_cycle_day_field'),
                    // Lets long labels ellipsize instead of overflowing (A11Y-5).
                    isExpanded: true,
                    initialValue: _cycleStartDay,
                    decoration: const InputDecoration(
                      labelText: 'Cycle start day',
                      helperText: 'Day of month your budget resets (1–28)',
                      border: OutlineInputBorder(),
                    ),
                    items: List.generate(28, (i) => i + 1)
                        .map(
                          (day) => DropdownMenuItem<int>(
                            value: day,
                            child: Text(
                              day == 1
                                  ? '1st of every month'
                                  : 'Day $day of every month',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _saving
                        ? null
                        : (val) {
                            if (val != null) {
                              setState(() {
                                _cycleStartDay = val;
                              });
                            }
                          },
                  ),
                  if (!canSave && raw.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Enter an amount above GH₵0.00',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: semantic.mutedText,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  FilledButton(
                    key: const ValueKey('onboarding_save_budget_button'),
                    onPressed: _saving || !canSave ? null : _saveAndFinish,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Text(
                      canSave
                          ? 'Save ${Money.formatGhs(parsed)} budget'
                          : 'Save budget',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    key: const ValueKey('onboarding_skip_budget_button'),
                    onPressed: _saving ? null : _skipAndFinish,
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Skip for now'),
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
