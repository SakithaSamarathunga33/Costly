import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/layout/app_scaffold.dart';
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
import '../widgets/feedback/tappable.dart';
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
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  String? _nameError;
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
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
    // Validate beside each field and focus the first one that fails.
    final email = _emailController.text.trim();
    setState(() {
      _nameError =
          _nameController.text.trim().isEmpty ? 'Enter your name' : null;
      _emailError = email.isEmpty
          ? 'Enter your email'
          : (email.contains('@') ? null : 'Enter a valid email address');
      _passwordError = _passwordController.text.length < 8
          ? 'Use at least 8 characters'
          : null;
    });
    final firstBad = _nameError != null
        ? _nameFocus
        : _emailError != null
            ? _emailFocus
            : _passwordError != null
                ? _passwordFocus
                : null;
    if (firstBad != null) {
      firstBad.requestFocus();
      return;
    }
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
      TextInput.finishAutofillContext();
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
              child: Center(
                  child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: kContentMaxWidth),
                      child: AutofillGroup(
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
                            title: 'Create your\naccount',
                            subtitle: 'Start tracking in less than a minute.',
                          ),
                          const SizedBox(height: 36),
                          AppTextField(
                            label: 'Full name',
                            controller: _nameController,
                            focusNode: _nameFocus,
                            errorText: _nameError,
                            onChanged: (_) {
                              if (_nameError != null) {
                                setState(() => _nameError = null);
                              }
                            },
                            autofillHints: const [AutofillHints.name],
                            hint: 'John Doe',
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 14),
                          AppTextField(
                            label: 'Email',
                            controller: _emailController,
                            focusNode: _emailFocus,
                            errorText: _emailError,
                            onChanged: (_) {
                              if (_emailError != null) {
                                setState(() => _emailError = null);
                              }
                            },
                            autofillHints: const [AutofillHints.email],
                            hint: 'name@example.com',
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 14),
                          AppTextField(
                            label: 'Password',
                            controller: _passwordController,
                            focusNode: _passwordFocus,
                            errorText: _passwordError,
                            onChanged: (_) {
                              if (_passwordError != null) {
                                setState(() => _passwordError = null);
                              }
                            },
                            autofillHints: const [AutofillHints.newPassword],
                            hint:
                                '\u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022',
                            obscureText: true,
                            showObscureToggle: true,
                            helperText: 'At least 8 characters',
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => authProvider.isLoading
                                ? null
                                : _handleRegister(),
                          ),
                          const SizedBox(height: 32),
                          AppButton(
                            label: 'Create account',
                            loading: authProvider.isLoading,
                            onPressed:
                                authProvider.isLoading ? null : _handleRegister,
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
                              Tappable(
                                onTap: () => Navigator.pop(context),
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Text('Sign in',
                                      style: AppTypography.labelLarge
                                          .copyWith(color: colors.lavender)),
                                ),
                              ),
                            ],
                          ),
                        ]),
                      )))),
            ),
          ),
        ],
      ),
    );
  }
}
