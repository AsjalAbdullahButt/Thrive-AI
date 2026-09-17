import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/validation/validators.dart';
import '../../../../core/auth/auth_session.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/primary_button.dart';

/// Editable profile form. Saving pops back with a confirmation snackbar.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _age;

  bool _submitted = false;
  String? _nameError;
  String? _emailError;
  String? _phoneError;
  String? _ageError;

  @override
  void initState() {
    super.initState();
    // Prefill from the live signed-in user; phone/age have no backend source
    // so they start blank instead of showing fabricated values.
    final user = AuthSession.instance.user;
    _name = TextEditingController(text: user?.name ?? '');
    _email = TextEditingController(text: user?.email ?? '');
    _phone = TextEditingController();
    _age = TextEditingController();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _age.dispose();
    super.dispose();
  }

  void _validate() {
    _nameError = Validators.name(_name.text);
    _emailError = Validators.email(_email.text);
    _phoneError = Validators.phoneOptional(_phone.text);
    _ageError = Validators.ageOptional(_age.text);
  }

  void _revalidateIfSubmitted() {
    if (_submitted) setState(_validate);
  }

  void _save() {
    _submitted = true;
    setState(_validate);
    if (_nameError != null ||
        _emailError != null ||
        _phoneError != null ||
        _ageError != null) {
      return;
    }
    Navigator.pop(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Profile updated')));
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
                      'Edit Profile',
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
              padding: EdgeInsets.fromLTRB(20, 26, 20, bottomInset + 24),
              child: ResponsiveContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      controller: _name,
                      label: 'Full Name',
                      prefixIcon: LucideIcons.user,
                      autofillHints: const [AutofillHints.name],
                      errorText: _nameError,
                      onChanged: (_) => _revalidateIfSubmitted(),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _email,
                      label: 'Email',
                      prefixIcon: LucideIcons.mail,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      errorText: _emailError,
                      onChanged: (_) => _revalidateIfSubmitted(),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _phone,
                      label: 'Phone',
                      prefixIcon: LucideIcons.phone,
                      keyboardType: TextInputType.phone,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      errorText: _phoneError,
                      onChanged: (_) => _revalidateIfSubmitted(),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _age,
                      label: 'Age',
                      prefixIcon: LucideIcons.calendar,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      errorText: _ageError,
                      onChanged: (_) => _revalidateIfSubmitted(),
                    ),
                    const SizedBox(height: 28),
                    PrimaryButton(
                      label: 'Save Changes',
                      leadingIcon: LucideIcons.check,
                      onPressed: _save,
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
