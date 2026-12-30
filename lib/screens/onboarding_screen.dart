import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../state/app_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/confetti.dart';
import '../widgets/event_form.dart';
import '../widgets/paper.dart';
import '../widgets/party_background.dart';

/// Premier écran : crée le livre d'or de l'anniversaire.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final EventFormController _form = EventFormController();
  String _themeId = 'confetti';
  bool _submitting = false;

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_form.isValid) return;
    setState(() => _submitting = true);
    final state = AppStateScope.read(context);
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(showConfettiBurst(context, count: 90));
    await state.successHaptic();
    await state.createEvent(
      name: _form.nameController.text,
      age: _form.parsedAge,
      date: _form.date,
      themeId: _form.themeId,
      hostMessage: _form.messageController.text,
    );
  }

  Future<void> _startDemo() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final state = AppStateScope.read(context);
    await state.successHaptic();
    await state.createDemoEvent();
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.byId(_themeId);
    final cream = AppTheme.cream;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return AppThemeScope(
      theme: theme,
      child: Scaffold(
        backgroundColor: theme.bgBottom,
        resizeToAvoidBottomInset: false,
        body: PartyBackground(
          child: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.only(bottom: bottomInset + 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Bunting(height: 64, colors: theme.buntingColors, flags: 9),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Souffle',
                              style: AppText.display(
                                27,
                                weight: 650,
                                italic: true,
                                color: cream,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Container(
                              width: 7,
                              height: 7,
                              margin: const EdgeInsets.only(top: 10),
                              decoration: BoxDecoration(
                                color: theme.sun,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const Spacer(),
                            PillTag(
                              label: 'Bienvenue',
                              icon: LucideIcons.sparkles,
                              background: cream.withValues(alpha: 0.08),
                              border: cream.withValues(alpha: 0.14),
                              foreground: cream.withValues(alpha: 0.9),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Un anniversaire,\n',
                                style: AppText.display(
                                  38,
                                  weight: 800,
                                  color: cream,
                                  height: 1.03,
                                ),
                              ),
                              TextSpan(
                                text: 'mille voix réunies.',
                                style: AppText.display(
                                  38,
                                  weight: 600,
                                  italic: true,
                                  color: theme.sun,
                                  height: 1.06,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Faites circuler le téléphone : chaque invité laisse un vocal ou un petit mot, et le livre d\'or se remplit de souvenirs.',
                          style: AppText.body(
                            14.5,
                            weight: 500,
                            color: cream.withValues(alpha: 0.72),
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 24),
                        PaperCard(
                          color: AppTheme.cream,
                          radius: 24,
                          padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
                          showTape: true,
                          tapeColor: theme.sun,
                          tapeWidth: 74,
                          tapeAngle: -0.05,
                          child: EventFormFields(
                            controller: _form,
                            onChanged: () => setState(() {}),
                            onThemeChanged: (id) => setState(() => _themeId = id),
                          ),
                        ),
                        const SizedBox(height: 22),
                        PrimaryButton(
                          label: 'Ouvrir le livre d\'or',
                          icon: LucideIcons.sparkles,
                          loading: _submitting,
                          enabled: _form.isValid,
                          onTap: _submit,
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: TextLink(
                            label: 'Découvrir avec un livre d\'exemple',
                            icon: LucideIcons.arrowRight,
                            color: theme.sun,
                            onTap: _submitting ? null : _startDemo,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.lock,
                                size: 14,
                                color: cream.withValues(alpha: 0.5),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Tout reste sur votre téléphone, même sans réseau.',
                                style: AppText.body(
                                  12,
                                  weight: 600,
                                  color: cream.withValues(alpha: 0.5),
                                ),
                              ),
                            ],
                          ),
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
