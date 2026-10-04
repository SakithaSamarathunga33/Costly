import '../utils/image_url.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import 'profile.dart';
import 'package:material_symbols_icons/symbols.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isSaving = false;
  final _nameFocus = FocusNode();
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final auth = Provider.of<AuthProvider>(context, listen: false);
    _nameController.text = auth.userName;
    _emailController.text = auth.userEmail;
    _phoneController.text = auth.userPhone;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _saveChanges() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    if (name.isEmpty) {
      setState(() => _nameError = 'Enter your name');
      _nameFocus.requestFocus();
      return;
    }

    setState(() => _isSaving = true);

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final success = await authProvider.updateProfile(
      name: name,
      phone: phone.isNotEmpty ? phone : null,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      showTopToast(context, 'Profile updated');
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
      Navigator.pop(context);
    } else {
      showTopToast(context, authProvider.error ?? 'Failed to update profile',
          isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final auth = Provider.of<AuthProvider>(context);
    final name = auth.userName.isNotEmpty ? auth.userName : 'User';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return AppScaffold(
      topBar: const AppTopBar.standard(
          title: 'Edit profile', subtitle: 'Update your name and photo'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 6, bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
              decoration: BoxDecoration(
                color: Color.alphaBlend(
                    colors.primary
                        .withValues(alpha: colors.isDark ? 0.12 : 0.06),
                    colors.surface),
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: colors.border),
                boxShadow: AppShadows.card(colors),
              ),
              child: Column(
                children: [
                  Tappable(
                    label: 'Change profile photo',
                    radius: AppRadius.full,
                    onTap: () => ProfileScreen.showPhotoOptions(context),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: colors.pillGradient,
                            image: auth.userProfilePicUrl != null
                                ? DecorationImage(
                                    image: avatarImage(auth.userProfilePicUrl!),
                                    fit: BoxFit.cover)
                                : null,
                          ),
                          child: auth.userProfilePicUrl != null
                              ? null
                              : Text(initials.isEmpty ? 'U' : initials,
                                  style: AppTypography.titleLarge.copyWith(
                                      fontSize: 30, color: Colors.white)),
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: colors.surface,
                              shape: BoxShape.circle,
                              boxShadow: AppShadows.card(colors),
                            ),
                            child: Icon(Symbols.photo_camera_rounded,
                                size: 16, color: colors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text('Tap to change photo',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 8),
              child: Text('PERSONAL DETAILS',
                  style: AppTypography.labelSmall.copyWith(
                      letterSpacing: 1.2, color: colors.textSecondary)),
            ),
            AppTextField(
                label: 'Full name',
                controller: _nameController,
                focusNode: _nameFocus,
                prefixIcon: Symbols.person_rounded,
                errorText: _nameError,
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
                autofillHints: const [AutofillHints.name],
                hint: 'Enter your full name'),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Email',
              controller: _emailController,
              prefixIcon: Symbols.lock_rounded,
              enabled: false,
              readOnly: true,
              helperText: "Email can't be changed",
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Phone',
              controller: _phoneController,
              prefixIcon: Symbols.call_rounded,
              hint: '+1 234 567 890',
              autofillHints: const [AutofillHints.telephoneNumber],
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 28),
            AppButton(
                label: 'Save changes',
                trailingArrow: true,
                loading: _isSaving,
                onPressed: _isSaving ? null : _saveChanges),
          ],
        ),
      ),
    );
  }
}
