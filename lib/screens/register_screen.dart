import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../utils/top_toast.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/feedback/app_button.dart';
import 'package:material_symbols_icons/symbols.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  // Controllers to capture form input
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Google sign-in hidden — uncomment to restore.
  // /// Handle Google sign in
  // Future<void> _handleGoogleSignIn() async {
  //   final authProvider = Provider.of<AuthProvider>(context, listen: false);
  //   final transactionProvider =
  //       Provider.of<TransactionProvider>(context, listen: false);
  //
  //   final success = await authProvider.signInWithGoogle();
  //
  //   if (success && mounted) {
  //     await transactionProvider.fetchTransactions(authProvider.userId);
  //     if (mounted) {
  //       Navigator.pushNamedAndRemoveUntil(
  //         context,
  //         '/home_dashboard',
  //         (route) => false,
  //       );
  //     }
  //   } else if (mounted && authProvider.error != null) {
  //     showTopToast(context, authProvider.error!, isError: true);
  //   }
  // }

  /// Handle sign up button press
  Future<void> _handleRegister() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final transactionProvider =
        Provider.of<TransactionProvider>(context, listen: false);

    final success = await authProvider.register(
      name: _nameController.text,
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (success && mounted) {
      // Fetch transactions (empty for new user)
      await transactionProvider.fetchTransactions(authProvider.userId);
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/home_dashboard',
          (route) => false,
        );
      }
    } else if (mounted && authProvider.error != null) {
      showTopToast(context, authProvider.error!, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final authProvider = Provider.of<AuthProvider>(context);

    return AppScaffold(
      topBar: AppTopBar.standard(
          title: 'Create your account', onBack: () => Navigator.pop(context)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Create your account',
                style: AppTypography.titleLarge
                    .copyWith(fontSize: 26, color: colors.textPrimary)),
            const SizedBox(height: 4),
            Text('Start tracking in less than a minute',
                style: AppTypography.bodyMedium
                    .copyWith(color: colors.textSecondary)),
            const SizedBox(height: AppSpacing.xxl),
            AppTextField(
                label: 'Full name',
                controller: _nameController,
                hint: 'John Doe',
                prefixIcon: Symbols.person_rounded),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: 'Email',
              controller: _emailController,
              hint: 'name@example.com',
              prefixIcon: Symbols.mail_rounded,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: 'Password',
              controller: _passwordController,
              hint: '••••••••',
              prefixIcon: Symbols.lock_rounded,
              obscureText: true,
              showObscureToggle: true,
            ),
            const SizedBox(height: AppSpacing.xxl),
            AppButton(
              label: 'Create Account',
              loading: authProvider.isLoading,
              onPressed: authProvider.isLoading ? null : _handleRegister,
            ),
            const SizedBox(height: AppSpacing.xxl),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Already have an account? ',
                    style: AppTypography.bodyMedium
                        .copyWith(color: colors.textSecondary)),
                Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.pop(context),
                    child: SizedBox(
                      height: 48,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text('Sign in',
                              style: AppTypography.labelLarge
                                  .copyWith(color: colors.primary)),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
