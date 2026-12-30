import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/party_background.dart';

/// Écran d'attente très bref pendant la lecture du livre d'or.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Scaffold(
      backgroundColor: theme.bgBottom,
      body: PartyBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/brand/splash_logo.png',
                width: 148,
                height: 148,
              ),
              const SizedBox(height: 18),
              Text(
                'Souffle',
                style: AppText.display(
                  38,
                  weight: 650,
                  italic: true,
                  color: AppTheme.cream,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Le livre d\'or qui se raconte à voix haute.',
                style: AppText.body(
                  13.5,
                  weight: 600,
                  color: AppTheme.cream.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
