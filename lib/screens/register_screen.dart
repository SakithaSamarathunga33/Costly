import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../utils/top_toast.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/app_animations.dart';
import '../widgets/layout/auth_header.dart';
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

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          const AuthOrb(),
          SafeArea(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 44),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: staggered([
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CircleIconButton(
                      icon: Symbols.arrow_back_rounded,
                      label: 'Back',
                      onTap: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const AuthHeader(
                    title: 'Create your\naccount.',
                    subtitle: 'Start tracking in less than a minute.',
                  ),
                  const SizedBox(height: 36),
                  AppTextField(
                    label: 'Full name',
                    controller: _nameController,
                    hint: 'John Doe',
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Email',
                    controller: _emailController,
                    hint: 'name@example.com',
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Password',
                    controller: _passwordController,
                    hint: '\u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022',
                    obscureText: true,
                    showObscureToggle: true,
                    helperText: 'At least 8 characters.',
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) =>
                        authProvider.isLoading ? null : _handleRegister(),
                  ),
                  const SizedBox(height: 32),
                  AppButton(
                    label: 'Create account',
                    loading: authProvider.isLoading,
                    onPressed: authProvider.isLoading ? null : _handleRegister,
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text('Already have an account?',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyMedium
                                .copyWith(color: colors.textSecondary)),
                      ),
                      Semantics(
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.pop(context),
                          child: SizedBox(
                            height: 48,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Text('Sign in',
                                    style: AppTypography.labelLarge
                                        .copyWith(color: colors.lavender)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
