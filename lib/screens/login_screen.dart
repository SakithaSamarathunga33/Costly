import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/auth_service.dart';
import '../utils/top_toast.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/feedback/app_button.dart';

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

  /// Show forgot password dialog
  void _showForgotPasswordDialog(BuildContext context) {
    final primary = context.colors.primary;
    final cs = Theme.of(context).colorScheme;
    final resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    bool isSending = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: cs.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: Text(
                'Reset Password',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Enter your email address and we\'ll send you a link to reset your password.',
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Note: This only works for email/password accounts, not Google sign-in.',
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: resetEmailController,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(fontSize: 14, color: cs.onSurface),
                    decoration: InputDecoration(
                      hintText: 'name@example.com',
                      hintStyle: TextStyle(
                          color: cs.onSurfaceVariant, fontSize: 14),
                      filled: true,
                      fillColor: cs.surfaceContainerHighest,
                      prefixIcon: Icon(Icons.mail_outline,
                          color: primary.withValues(alpha: 0.5), size: 20),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            BorderSide(color: primary.withValues(alpha: 0.1)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            BorderSide(color: primary, width: 1.5),
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSending
                      ? null
                      : () async {
                          final email = resetEmailController.text.trim();
                          if (email.isEmpty) {
                            showTopToast(context, 'Please enter your email', isError: true);
                            return;
                          }

                          setDialogState(() => isSending = true);

                          try {
                            final authService = AuthService();
                            await authService.sendPasswordResetEmail(email);

                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);

                            if (!context.mounted) return;
                            showTopToast(context, 'Password reset email sent! Check your inbox.');
                          } catch (e) {
                            setDialogState(() => isSending = false);
                            if (!context.mounted) return;
                            showTopToast(context, e.toString().replaceFirst('Exception: ', ''), isError: true);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Send Reset Link',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final authProvider = Provider.of<AuthProvider>(context);

    return AppScaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: Image.asset('assets/images/logo2.png', width: 88, height: 88, fit: BoxFit.cover),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Welcome back', style: AppTypography.titleLarge.copyWith(color: colors.textPrimary)),
            const SizedBox(height: AppSpacing.xs),
            Text('Sign in to continue tracking', style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
            const SizedBox(height: AppSpacing.xxxl),
            AppTextField(
              label: 'Email',
              controller: _emailController,
              hint: 'name@example.com',
              prefixIcon: Icons.mail_outline,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: 'Password',
              controller: _passwordController,
              hint: 'Enter your password',
              prefixIcon: Icons.lock_outline,
              obscureText: true,
              showObscureToggle: true,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                SizedBox(
                  width: 22, height: 22,
                  child: Checkbox(
                    value: _rememberMe,
                    onChanged: (v) => setState(() => _rememberMe = v ?? false),
                    activeColor: colors.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text('Remember me', style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
                const Spacer(),
                GestureDetector(
                  onTap: () => _showForgotPasswordDialog(context),
                  child: Text('Forgot Password?', style: AppTypography.labelMedium.copyWith(color: colors.primary)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            AppButton(
              label: 'Sign In',
              loading: authProvider.isLoading && !_googleLoading,
              onPressed: (authProvider.isLoading || _googleLoading) ? null : _handleLogin,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Row(
                children: [
                  Expanded(child: Divider(color: colors.border)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    child: Text('OR', style: AppTypography.labelSmall.copyWith(color: colors.textSecondary)),
                  ),
                  Expanded(child: Divider(color: colors.border)),
                ],
              ),
            ),
            AppButton(
              label: 'Continue with Google',
              variant: AppButtonVariant.google,
              expand: false,
              loading: _googleLoading,
              onPressed: (authProvider.isLoading || _googleLoading) ? null : _handleGoogleSignIn,
            ),
            const SizedBox(height: AppSpacing.xxl),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text("Don't have an account? ", style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
                GestureDetector(
                  onTap: () => Navigator.pushNamed(context, '/register_screen'),
                  child: Text('Sign up', style: AppTypography.labelMedium.copyWith(color: colors.primary)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
