import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/layout/app_scaffold.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/auth_service.dart';
import '../utils/top_toast.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/app_animations.dart';
import '../widgets/layout/auth_header.dart';
import 'package:material_symbols_icons/symbols.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _rememberMe = false;
  bool _googleLoading = false;

  // Controllers to capture form input
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  String? _emailError;
  String? _passwordError;

  static const _rememberKey = 'remember_me';
  static const _emailKey = 'saved_email';

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final remembered = prefs.getBool(_rememberKey) ?? false;
    final savedEmail = prefs.getString(_emailKey) ?? '';

    if (remembered && savedEmail.isNotEmpty) {
      setState(() {
        _rememberMe = true;
        _emailController.text = savedEmail;
      });
    }
  }

  Future<void> _saveCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    if (_rememberMe) {
      await prefs.setBool(_rememberKey, true);
      await prefs.setString(_emailKey, _emailController.text.trim());
    } else {
      await prefs.remove(_rememberKey);
      await prefs.remove(_emailKey);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  /// Handle Google sign in
  Future<void> _handleGoogleSignIn() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final transactionProvider =
        Provider.of<TransactionProvider>(context, listen: false);

    setState(() => _googleLoading = true);
    try {
      final success = await authProvider.signInWithGoogle();

      if (success && mounted) {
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
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  /// Handle sign in button press
  Future<void> _handleLogin() async {
    // Check the fields here, beside the field, and focus the first bad one.
    final email = _emailController.text.trim();
    setState(() {
      _emailError = email.isEmpty
          ? 'Enter your email'
          : (email.contains('@') ? null : 'Enter a valid email address');
      _passwordError =
          _passwordController.text.isEmpty ? 'Enter your password' : null;
    });
    if (_emailError != null) {
      _emailFocus.requestFocus();
      return;
    }
    if (_passwordError != null) {
      _passwordFocus.requestFocus();
      return;
    }
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final transactionProvider =
        Provider.of<TransactionProvider>(context, listen: false);

    final success = await authProvider.login(
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (success && mounted) {
      // Save or clear credentials based on Remember Me
      await _saveCredentials();
      // Fetch user transactions after successful login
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
      // Show error snackbar
      showTopToast(context, authProvider.error!, isError: true);
    }
  }

  /// Password reset sheet
  void _showForgotPasswordDialog(BuildContext context) {
    showAppBottomSheet<void>(
      context,
      title: 'Reset password',
      subtitle:
          "Enter your email and we'll send you a reset link. Works for email/password accounts, not Google sign-in.",
      child: _ResetForm(
          initialEmail: _emailController.text.trim(), parentContext: context),
    );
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
            // The whole page scrolls so the keyboard never squeezes the form.
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 40, 24, 44),
              child: Center(
                  child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: kContentMaxWidth),
                      child: AutofillGroup(
                          child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: MediaQuery.sizeOf(context).height -
                              MediaQuery.paddingOf(context).vertical -
                              84,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: staggered([
                            const AuthHeader(
                              title: 'Welcome back',
                              subtitle:
                                  'Sign in to pick up where you left off.',
                            ),
                            const SizedBox(height: 36),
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
                              autofillHints: const [AutofillHints.password],
                              hint:
                                  '\u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022',
                              obscureText: true,
                              showObscureToggle: true,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => authProvider.isLoading
                                  ? null
                                  : _handleLogin(),
                            ),
                            Row(
                              children: [
                                Flexible(
                                  child: Tappable(
                                    checked: _rememberMe,
                                    label: 'Remember me',
                                    onTap: () => setState(
                                        () => _rememberMe = !_rememberMe),
                                    child: Row(
                                      children: [
                                        Icon(
                                          _rememberMe
                                              ? Symbols.check_box_rounded
                                              : Symbols
                                                  .check_box_outline_blank_rounded,
                                          fill: _rememberMe ? 1 : 0,
                                          size: 20,
                                          color: _rememberMe
                                              ? colors.lavender
                                              : colors.textSecondary,
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text('Remember me',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.labelMedium
                                                  .copyWith(
                                                      color: colors
                                                          .textSecondary)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Tappable(
                                    onTap: () =>
                                        _showForgotPasswordDialog(context),
                                    child: Text('Forgot password?',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.labelMedium
                                            .copyWith(color: colors.lavender)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 44),
                            AppButton(
                              label: 'Continue',
                              loading:
                                  authProvider.isLoading && !_googleLoading,
                              onPressed:
                                  (authProvider.isLoading || _googleLoading)
                                      ? null
                                      : _handleLogin,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              child: Row(
                                children: [
                                  Expanded(
                                      child: Divider(
                                          height: 1, color: colors.border)),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12),
                                    child: Text('or',
                                        style: AppTypography.bodySmall.copyWith(
                                            color: colors.textSecondary)),
                                  ),
                                  Expanded(
                                      child: Divider(
                                          height: 1, color: colors.border)),
                                ],
                              ),
                            ),
                            AppButton(
                              label: 'Continue with Google',
                              variant: AppButtonVariant.google,
                              loading: _googleLoading,
                              onPressed:
                                  (authProvider.isLoading || _googleLoading)
                                      ? null
                                      : _handleGoogleSignIn,
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text("Don't have an account?",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.bodyMedium.copyWith(
                                          color: colors.textSecondary)),
                                ),
                                Tappable(
                                  onTap: () => Navigator.pushNamed(
                                      context, '/register_screen'),
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: Text('Sign up',
                                        style: AppTypography.labelLarge
                                            .copyWith(color: colors.lavender)),
                                  ),
                                ),
                              ],
                            ),
                          ]),
                        ),
                      )))),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResetForm extends StatefulWidget {
  const _ResetForm({required this.initialEmail, required this.parentContext});

  final String initialEmail;
  final BuildContext parentContext;

  @override
  State<_ResetForm> createState() => _ResetFormState();
}

class _ResetFormState extends State<_ResetForm> {
  late final _email = TextEditingController(text: widget.initialEmail);
  bool _sending = false;
  String? _error;
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter your email');
      _focus.requestFocus();
      return;
    }
    setState(() => _sending = true);
    try {
      await AuthService().sendPasswordResetEmail(email);
      if (!mounted) return;
      Navigator.pop(context);
      if (widget.parentContext.mounted) {
        showTopToast(widget.parentContext,
            'Password reset email sent! Check your inbox.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showTopToast(context, e.toString().replaceFirst('Exception: ', ''),
            isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppTextField(
          label: 'Email',
          controller: _email,
          focusNode: _focus,
          errorText: _error,
          autofillHints: const [AutofillHints.email],
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          hint: 'name@example.com',
          prefixIcon: Symbols.mail_rounded,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
            label: 'Send reset link',
            loading: _sending,
            onPressed: _sending ? null : _send),
      ],
    );
  }
}
