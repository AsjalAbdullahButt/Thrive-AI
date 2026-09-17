import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/section_title.dart';

/// In-app Privacy Policy, opened from the sign-up consent checkbox.
///
/// Kept factually aligned with what the backend actually does (see
/// backend/app/services/crypto.py, backend/app/services/llm_service.py,
/// backend/app/models/*) rather than generic legal boilerplate — update this
/// alongside any change to what data is collected or how it's processed.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const _lastUpdated = 'July 2026';
  static const _contactEmail = 'asjal.abdullah.butt@gmail.com';

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            GradientHeader(
              child: Row(
                children: [
                  GradientHeader.iconButton(
                    icon: LucideIcons.chevronLeft,
                    onTap: () => Navigator.pop(context),
                    label: 'Back',
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Privacy Policy',
                      style: AppTypography.title.copyWith(
                        color: AppColors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 22, 20, bottomInset + 24),
              child: ResponsiveContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Last updated: $_lastUpdated', style: AppTypography.caption),
                    const SizedBox(height: 20),
                    const _Section(
                      title: 'Overview',
                      body:
                          'Thrive AI is a stress-awareness wellness companion. It '
                          'estimates your stress state from wearable sensor data and '
                          'offers supportive, non-clinical chat. Thrive AI does not '
                          'diagnose or treat any medical condition. This page '
                          'describes what we collect, how it is used, and how you '
                          'can ask us to delete it.',
                    ),
                    const SizedBox(height: 16),
                    const _Section(
                      title: 'What We Collect',
                      body:
                          '• Account details you provide: name, email, date of '
                          'birth, gender.\n'
                          '• Physiological data from your connected wearable: '
                          'heart rate, galvanic skin response (GSR), and '
                          'heart-rate-variability metrics (RMSSD, SDNN).\n'
                          '• Chat content: the messages you send the AI companion '
                          'and its replies.\n'
                          '• Data derived from the above: your estimated stress '
                          'state, and — only if a message is automatically flagged '
                          'as a possible safety risk — a confidence score and a '
                          'short excerpt of that message, kept in a separate, '
                          'access-restricted safety log.',
                    ),
                    const SizedBox(height: 16),
                    const _Section(
                      title: 'Third-Party AI Processing',
                      icon: LucideIcons.messageCircleWarning,
                      body:
                          'When you chat with the AI companion, the text of your '
                          'message is sent to Groq (which hosts the Llama AI '
                          'models we use) so it can generate a reply. Groq processes '
                          'that message under its own terms — we do not control '
                          'how its infrastructure handles data once it receives '
                          'the request. If the AI provider is unreachable or not '
                          'configured, Thrive AI falls back to built-in, on-device '
                          'wellness scripts that never leave your session.',
                    ),
                    const SizedBox(height: 16),
                    const _Section(
                      title: 'How We Protect Your Data',
                      body:
                          '• Passwords are hashed (bcrypt) — we never store or see '
                          'your password itself.\n'
                          '• Chat messages, AI replies, and safety-log excerpts are '
                          'encrypted at rest.\n'
                          '• Your data is only accessible to you while signed in; a '
                          'separate, key-guarded internal tool lets the project '
                          'owner review safety-flagged messages for escalation '
                          'purposes only.',
                    ),
                    const SizedBox(height: 16),
                    const _Section(
                      title: 'Retention',
                      body:
                          'Thrive AI does not currently delete data automatically '
                          'after a fixed period — it is kept until you ask us to '
                          'remove it or your account is deleted. This is a known '
                          'limitation of the current build, not a design choice.',
                    ),
                    const SizedBox(height: 16),
                    const _Section(
                      title: 'Requesting Access or Deletion',
                      body:
                          'There is no in-app "delete my account" button yet. To '
                          'request a copy of your data or to have it deleted, '
                          'email $_contactEmail — requests are handled manually.',
                    ),
                    const SizedBox(height: 16),
                    const _Section(
                      title: 'If You Are in Crisis',
                      body:
                          'Thrive AI is not a crisis or emergency service. If a '
                          'message you send is automatically flagged as indicating '
                          'a safety risk, we keep a record so it can be reviewed — '
                          'but if you are in immediate danger, please contact your '
                          'local emergency number or a crisis helpline directly.',
                    ),
                    const SizedBox(height: 16),
                    const _Section(
                      title: 'Changes to This Policy',
                      body:
                          'This policy will be updated as the app changes. Check '
                          'the "Last updated" date above for the latest revision.',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body, this.icon});

  final String title;
  final String body;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title: title),
        const SizedBox(height: 10),
        AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: AppColors.teal),
                const SizedBox(width: 10),
              ],
              Expanded(child: Text(body, style: AppTypography.body)),
            ],
          ),
        ),
      ],
    );
  }
}
