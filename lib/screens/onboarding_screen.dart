import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/glass.dart';

/// First launch: asks what to call the user, then asks permission for the
/// one-time model download. Nothing is downloaded before the user says yes.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});

  /// Called with the name (may be empty if skipped) and whether to download the model.
  final void Function(String name, bool download) onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _name = TextEditingController();
  int _step = 0;

  // A model already on the phone (installed before onboarding existed) needs no consent step.
  bool get _hasModel => AppState.instance.modelOnDevice;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_hasModel) {
      widget.onDone(_name.text, false);
    } else {
      setState(() => _step = 1);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!_hasModel) _dots(),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: SingleChildScrollView(
                    key: ValueKey(_step),
                    child: _step == 0 ? _nameStep() : _modelStep(),
                  ),
                ),
              ),
              // Pinned, so "Download now" / "Not now" never sit below the fold.
              if (_step == 1) _modelActions(),
            ]),
          ),
        ),
      );

  Widget _modelActions() => Column(children: [
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: Center(
            child: PillButton(
                label: 'Download now',
                icon: SolarIconsBold.downloadMinimalistic,
                onPressed: () => widget.onDone(_name.text, true)),
          ),
        ),
        TextButton(
            onPressed: () => widget.onDone(_name.text, false),
            child: const Text('Not now',
                style: TextStyle(color: AppColors.muted))),
        const Text(
            'Until you download it, entries go to "Others". You can do it later from Home.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.faint, fontSize: 12)),
      ]);

  Widget _dots() => Row(children: [
        for (var i = 0; i < 2; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.only(right: 6),
            width: i == _step ? 26 : 8,
            height: 8,
            decoration: BoxDecoration(
                color: i == _step ? AppColors.ink : AppColors.glass(0.18),
                borderRadius: BorderRadius.circular(4)),
          ),
      ]);

  Widget _nameStep() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 56),
        const IconTile(
            icon: SolarIconsBold.smileCircle,
            color: AppColors.accent,
            size: 60,
            round: false),
        const SizedBox(height: 28),
        const TwoToneTitle('What should', 'we call you?'),
        const SizedBox(height: 14),
        const Text(
            'A first name or a nickname. It only greets you on the home screen and stays on this phone.',
            style: TextStyle(color: AppColors.muted, height: 1.4)),
        const SizedBox(height: 28),
        TextField(
          controller: _name,
          autofocus: true,
          maxLength: 30,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            if (_name.text.trim().isNotEmpty) _next();
          },
          style: const TextStyle(fontSize: 20),
          decoration:
              const InputDecoration(hintText: 'Your name', counterText: ''),
        ),
        const SizedBox(height: 24),
        Row(children: [
          PillButton(
              label: 'Continue',
              onPressed: _name.text.trim().isEmpty ? null : _next),
          const SizedBox(width: 8),
          TextButton(
              onPressed: () {
                _name.clear();
                _next();
              },
              child:
                  const Text('Skip', style: TextStyle(color: AppColors.muted))),
        ]),
      ]);

  Widget _modelStep() {
    final name = _name.text.trim();
    Widget point(IconData icon, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(icon: icon, color: AppColors.accent, size: 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(body,
                        style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                            height: 1.35)),
                  ]),
            ),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 56),
      const IconTile(
          icon: SolarIconsBold.cloudDownload,
          color: AppColors.accent,
          size: 60,
          round: false),
      const SizedBox(height: 28),
      TwoToneTitle(name.isEmpty ? 'One small' : 'Nice to meet you,',
          name.isEmpty ? 'download' : '$name.'),
      const SizedBox(height: 14),
      const Text(
          'To sort your expenses, Money Manager needs a small offline model.',
          style: TextStyle(color: AppColors.muted, height: 1.4)),
      const SizedBox(height: 24),
      GlassCard(
        child: Column(children: [
          point(SolarIconsBold.downloadMinimalistic, 'About 23 MB, once',
              'Best on Wi-Fi. It comes from Hugging Face; nothing else is sent.'),
          point(SolarIconsBold.shieldCheck, 'Your money stays here',
              'Expenses are stored only on this phone, never uploaded.'),
          point(SolarIconsBold.wifiRouterRound, 'Then fully offline',
              'After the download it works with no internet at all.'),
        ]),
      ),
    ]);
  }
}
