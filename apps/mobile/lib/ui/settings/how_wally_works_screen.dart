import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/app_providers.dart';
import 'explainer_page.dart';

/// What Wally does, what it can't do, and what its words and colours mean.
class HowWallyWorksScreen extends ConsumerWidget {
  const HowWallyWorksScreen({super.key});

  static const List<ExplainerClaim> _claims = [
    (
      Icons.sms_outlined,
      'Reads MTN MoMo alerts only',
      "Banks, Telecel Cash and AT Money aren't read. Log those yourself "
          'with the + button.',
    ),
    (
      Icons.block_outlined,
      "Can't touch your money",
      "Wally can't send money, reply to messages or see your PIN. It only "
          'reads the alerts MTN sends you.',
    ),
    (
      Icons.savings_outlined,
      'Safe-to-Spend',
      'Your monthly budget, minus money out so far, shared over the days '
          'left. Fees count as money out.',
    ),
    (
      Icons.trending_up,
      'On track or over pace',
      'An even pace is the same share of your budget every day. "On track" '
          "means you've spent that much or less so far. Paying something big "
          'early, like rent, puts you over pace until the days catch up.',
    ),
    (
      Icons.label_outline,
      'To sort',
      "MoMo doesn't say what a send was for, so Wally asks. Pick a category "
          'once and choose "Always use" to sort that person from then on.',
    ),
    (
      Icons.help_outline,
      'Unrecognised',
      "MoMo messages worded in a way Wally can't read yet. They aren't in "
          'your totals. You can share a copy with your details hidden to '
          'help fix that.',
    ),
    (
      Icons.payments_outlined,
      'Cash',
      'Cash counts as money out when you withdraw it. Log what you spend it '
          'on and Wally takes it from your cash on hand, so nothing is '
          'counted twice.',
    ),
    (
      Icons.save_alt_outlined,
      'Back up with Export',
      'Everything lives on this phone. Uninstalling Wally or losing the phone '
          'loses your sorting and cash entries. Export saves a copy you can '
          "open elsewhere, but Wally can't load it back in.",
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ExplainerPage(
      key: const ValueKey('how_wally_works_screen'),
      title: 'How Wally works',
      headline: 'What Wally does, and what it leaves to you',
      claimKeyPrefix: 'how_claim',
      claims: _claims,
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: OutlinedButton(
          key: const ValueKey('show_tips_again_button'),
          onPressed: () {
            unawaited(ref.read(databaseProvider).appStateDao.resetGuides());
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Tips will show again')),
            );
          },
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Show tips again'),
        ),
      ),
    );
  }
}
