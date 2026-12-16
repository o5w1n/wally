import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/tables.dart';
import '../../ingest/sms_bridge.dart';
import '../../providers/app_providers.dart';
import '../theme/wally_theme.dart';
import 'wally_motion_widgets.dart';

/// Explains why capture is off and walks the user back to SMS access.
///
/// Shared by Today and Activity. After a denial Android stops showing the
/// prompt, so a bare "Turn on" that silently fails or drops the user into
/// App info with no steps reads as broken. This sheet says what to tap,
/// re-checks when the user returns from Settings, and confirms success.
Future<void> showEnableCaptureSheet(
  BuildContext context, {
  required SmsPermissionState? permissionState,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
    builder: (_) => _EnableCaptureSheet(
      parentContext: context,
      initialState: permissionState,
    ),
  );
}

enum _Stage { ask, settings, restrictedSettings }

class _EnableCaptureSheet extends ConsumerStatefulWidget {
  const _EnableCaptureSheet({
    required this.parentContext,
    required this.initialState,
  });

  final BuildContext parentContext;
  final SmsPermissionState? initialState;

  @override
  ConsumerState<_EnableCaptureSheet> createState() =>
      _EnableCaptureSheetState();
}

class _EnableCaptureSheetState extends ConsumerState<_EnableCaptureSheet>
    with WidgetsBindingObserver {
  late _Stage _stage;
  bool _busy = false;
  bool _sentToSettings = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _stage = switch (widget.initialState) {
      SmsPermissionState.revoked => _Stage.settings,
      SmsPermissionState.restricted => _Stage.restrictedSettings,
      _ => _Stage.ask,
    };
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _sentToSettings) {
      _sentToSettings = false;
      _recheck();
    }
  }

  Future<void> _onGranted() async {
    final messenger = ScaffoldMessenger.maybeOf(widget.parentContext);
    await ref
        .read(databaseProvider)
        .appStateDao
        .setSmsPermissionState(SmsPermissionState.granted);
    if (!mounted) return;
    Navigator.of(context).pop();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Capture is on. Reading your MoMo messages'),
      ),
    );
    await ref.read(scanProgressProvider.notifier).runCatchUp();
  }

  Future<void> _recheck() async {
    final granted = await ref.read(smsBridgeProvider).checkPermission();
    if (!mounted) return;
    if (granted) {
      await _onGranted();
    } else {
      setState(() {
        _status = 'SMS access is still off. Follow the steps above.';
      });
    }
  }

  Future<void> _allow() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    final dao = ref.read(databaseProvider).appStateDao;
    try {
      final outcome = await ref.read(smsBridgeProvider).requestPermission();
      if (!mounted) return;
      switch (outcome) {
        case PermissionRequestOutcome.granted:
          await _onGranted();
        case PermissionRequestOutcome.denied:
          await dao.setSmsPermissionState(SmsPermissionState.denied);
          if (!mounted) return;
          // A repeat denial returns at once with no prompt shown, so the
          // only way left is through Settings.
          setState(() {
            _stage = _Stage.settings;
            _status = 'Android did not allow SMS access.';
          });
        case PermissionRequestOutcome.restricted:
          await dao.setSmsPermissionState(SmsPermissionState.restricted);
          if (!mounted) return;
          setState(() => _stage = _Stage.restrictedSettings);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Could not ask for SMS access. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSettings() async {
    if (_busy) return;
    setState(() => _status = null);
    try {
      _sentToSettings = true;
      await ref.read(smsBridgeProvider).openAppSettings();
    } catch (_) {
      _sentToSettings = false;
      if (mounted) {
        setState(() {
          _status = 'Could not open App info. Open your phone Settings › Apps › Wally.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final steps = switch (_stage) {
      _Stage.ask => const <String>[],
      _Stage.settings => const [
        'Tap Open settings below.',
        'Tap Permissions, then SMS.',
        'Choose Allow, then come back to Wally.',
      ],
      _Stage.restrictedSettings => const [
        'Tap Open settings below.',
        'Tap the three-dot menu (⋮), then Allow restricted settings.',
        'Tap Permissions, then SMS, and choose Allow.',
        'Come back to Wally.',
      ],
    };

    return Padding(
      key: const ValueKey('enable_capture_sheet'),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 0,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: brand.primaryFill.withValues(alpha: 0.14),
                  child: Icon(
                    Icons.sms_outlined,
                    size: 20,
                    color: legibleIconColor(
                      brand.primaryFill,
                      theme.cardTheme.color ?? theme.colorScheme.surface,
                      theme.brightness,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Turn on MoMo capture',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Wally reads only MobileMoney messages, on this phone, to keep '
              'your spending up to date. Nothing leaves your phone.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.mutedText,
              ),
            ),
            if (steps.isNotEmpty) ...[
              const SizedBox(height: 16),
              for (var i = 0; i < steps.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: brand.stepBadgeBg.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${i + 1}. ',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: brand.primaryFill,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          TextSpan(
                            text: steps[i],
                            style: theme.textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
            if (_status != null) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  _status!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: semantic.negative,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            if (_stage == _Stage.ask)
              WallyTactilePress(
                child: FilledButton(
                  key: const ValueKey('enable_capture_allow_button'),
                  onPressed: _allow,
                  style: FilledButton.styleFrom(
                    backgroundColor: brand.primaryFill,
                    foregroundColor: brand.onPrimaryFill,
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(50),
                  ),
                  child: const Text('Allow SMS access'),
                ),
              )
            else
              WallyTactilePress(
                child: FilledButton(
                  key: const ValueKey('enable_capture_settings_button'),
                  onPressed: _openSettings,
                  style: FilledButton.styleFrom(
                    backgroundColor: brand.primaryFill,
                    foregroundColor: brand.onPrimaryFill,
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(50),
                  ),
                  child: const Text('Open settings'),
                ),
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('Not now'),
            ),
          ],
        ),
      ),
    );
  }
}
