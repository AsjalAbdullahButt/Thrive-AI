import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/config/api_base_url_override.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/outline_button.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../../auth/data/auth_service.dart';
import '../widgets/settings_tile.dart';

/// App settings with stateful switches and account actions.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notifications = true;
  bool _biometrics = false;

  static String _themeModeLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'System',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };

  Future<void> _pickThemeMode() async {
    final current = ThemeController.instance.mode;
    final selected = await showDialog<ThemeMode>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.smallRadius,
        ),
        title: Text('Appearance', style: AppTypography.title),
        content: RadioGroup<ThemeMode>(
          groupValue: current,
          onChanged: (v) => Navigator.pop(dialogContext, v),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final mode in ThemeMode.values)
                RadioListTile<ThemeMode>(
                  value: mode,
                  activeColor: AppColors.teal,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    _themeModeLabel(mode),
                    style: AppTypography.cardTitle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (selected != null && selected != current) {
      await ThemeController.instance.setMode(selected);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _logout() async {
    await GoogleAuthService.instance.signOut();
    if (!mounted) return;
    unawaited(
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.home,
        (route) => false,
      ),
    );
  }

  Future<void> _applyApiBaseUrl(String? url) async {
    await ApiBaseUrlOverride.instance.setApiBaseUrl(url);
    ApiClient.instance.updateBaseUrl(ApiBaseUrlOverride.instance.apiBaseUrl);
    if (!mounted) return;
    setState(() {});
    _snack('API server updated');
  }

  Future<void> _editApiBaseUrl() async {
    final controller = TextEditingController(
      text: ApiBaseUrlOverride.instance.apiBaseUrl,
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.smallRadius,
        ),
        title: Text('API Server (Debug)', style: AppTypography.title),
        content: AppTextField(
          controller: controller,
          label: 'Base URL',
          hint: AppConfig.apiBaseUrl,
          keyboardType: TextInputType.url,
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await _applyApiBaseUrl(null);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: Text(
              'Reset',
              style: AppTypography.cardTitle.copyWith(
                color: AppColors.textSub,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Cancel',
              style: AppTypography.cardTitle.copyWith(
                color: AppColors.textSub,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              await _applyApiBaseUrl(controller.text);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: Text(
              'Save',
              style: AppTypography.cardTitle.copyWith(color: AppColors.teal),
            ),
          ),
        ],
      ),
    );
    controller.dispose();
  }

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
                      'Settings',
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
                    const SectionTitle(title: 'Preferences'),
                    const SizedBox(height: 12),
                    AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          SettingsTile(
                            icon: LucideIcons.bell,
                            label: 'Push Notifications',
                            subtitle: 'Insights, reminders and syncs',
                            value: _notifications,
                            onChanged: (v) =>
                                setState(() => _notifications = v),
                          ),
                          Divider(height: 1, color: AppColors.border),
                          SettingsTile(
                            icon: LucideIcons.fingerprint,
                            label: 'Biometric Login',
                            subtitle: 'Unlock with Face ID',
                            value: _biometrics,
                            onChanged: (v) => setState(() => _biometrics = v),
                          ),
                          Divider(height: 1, color: AppColors.border),
                          ListenableBuilder(
                            listenable: ThemeController.instance,
                            builder: (context, _) => SettingsTile(
                              icon: LucideIcons.moon,
                              label: 'Appearance',
                              subtitle: _themeModeLabel(
                                ThemeController.instance.mode,
                              ),
                              onTap: _pickThemeMode,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const SectionTitle(title: 'Account'),
                    const SizedBox(height: 12),
                    AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          SettingsTile(
                            icon: LucideIcons.user,
                            label: 'Edit Profile',
                            onTap: () => Navigator.pushNamed(
                              context,
                              AppRoutes.editProfile,
                            ),
                          ),
                          Divider(height: 1, color: AppColors.border),
                          SettingsTile(
                            icon: LucideIcons.helpCircle,
                            label: 'Help & Support',
                            onTap: () =>
                                _snack('Support is not available in the demo'),
                          ),
                        ],
                      ),
                    ),
                    if (kDebugMode) ...[
                      const SizedBox(height: 24),
                      const SectionTitle(title: 'Developer'),
                      const SizedBox(height: 12),
                      AppCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: SettingsTile(
                          icon: LucideIcons.server,
                          label: 'API Server',
                          subtitle: ApiBaseUrlOverride.instance.apiBaseUrl,
                          onTap: _editApiBaseUrl,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    OutlineButton(
                      label: 'Log Out',
                      color: AppColors.danger,
                      leadingIcon: LucideIcons.logOut,
                      onPressed: _logout,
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
