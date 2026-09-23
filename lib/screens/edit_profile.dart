import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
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
    super.dispose();
  }

  Future<void> _saveChanges() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    if (name.isEmpty) {
      showTopToast(context, 'Name cannot be empty', isError: true);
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
      showTopToast(context, 'Profile updated successfully!');
      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
      Navigator.pop(context);
    } else {
      showTopToast(context, authProvider.error ?? 'Failed to update profile', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final auth = Provider.of<AuthProvider>(context);
    final name = auth.userName.isNotEmpty ? auth.userName : 'User';
    final initials = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();

    return AppScaffold(
      topBar: const AppTopBar.standard(title: 'Edit profile'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 6, bottom: 24),
        child: Column(
          children: [
            Center(
              child: GestureDetector(
                onTap: () => ProfileScreen.showPhotoOptions(context),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 120,
                      height: 120,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: colors.pillGradient,
                        image: auth.userProfilePicUrl != null
                            ? DecorationImage(
                                image: NetworkImage(auth.userProfilePicUrl!),
                                fit: BoxFit.cover)
                            : null,
                        boxShadow: AppShadows.glow(
                            colors.primary.withValues(alpha: 0.8)),
                      ),
                      child: auth.userProfilePicUrl != null
                          ? null
                          : Text(initials.isEmpty ? 'U' : initials,
                              style: AppTypography.displayLarge
                                  .copyWith(fontSize: 42, color: Colors.white)),
                    ),
                    Positioned(
                      right: 2,
                      bottom: 2,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: colors.surfaceVariant,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.background, width: 3),
                        ),
                        child: Icon(Symbols.photo_camera_rounded,
                            size: 16, color: colors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            AppTextField(
                label: 'Full name',
                controller: _nameController,
                hint: 'Enter your full name'),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Email',
              controller: _emailController,
              prefixIcon: Symbols.lock_rounded,
              enabled: false,
              readOnly: true,
              helperText: "Email can't be changed.",
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Phone',
              controller: _phoneController,
              hint: '+1 234 567 890',
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 32),
            AppButton(label: 'Save changes', loading: _isSaving, onPressed: _isSaving ? null : _saveChanges),
          ],
        ),
      ),
    );
  }
}
