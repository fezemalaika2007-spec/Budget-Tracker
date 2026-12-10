import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import 'home_screen.dart';

// Defines the three possible authentication screens.
enum AuthMode { login, register, forgotPassword, resetPassword }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const String _envApiBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_envApiBaseUrl.isNotEmpty) return _envApiBaseUrl;
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.android) {
      return 'http://127.0.0.1:5000';
    }
    return 'http://10.0.2.2:5000';
  }

  // Current authentication screen.
  AuthMode mode = AuthMode.register;

  // Input controllers manage the values entered by the user.
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final resetTokenController = TextEditingController();
  final newPasswordController = TextEditingController();
  final confirmNewPasswordController = TextEditingController();

  // Controls password visibility.
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;

  // Tracks whether an authentication operation is in progress.
  bool isLoading = false;

  // Switch between login, registration and forgot password screens.
  void changeMode(AuthMode newMode) {
    setState(() {
      mode = newMode;
    });
  }

  // Displays feedback messages to the user.
  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  // Navigates to the home screen after successful authentication.
  void openHome(String userName) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => HomeScreen(userName: userName)),
    );
  }

  // Handles user registration.
  Future<void> register() async {
    final name = nameController.text.trim();
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;

    // Check whether all required fields have been completed.
    if (name.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      showMessage('Please fill in all fields.');
      return;
    }

    // Validate the email address format.
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      showMessage('Please enter a valid email address.');
      return;
    }

    // Ensure the password contains at least six characters.
    if (password.length < 6) {
      showMessage('Password must contain at least 6 characters.');
      return;
    }

    // Ensure both password fields contain the same password.
    if (password != confirmPassword) {
      showMessage('Passwords do not match.');
      return;
    }

    final response = await http.post(
      Uri.parse('$apiBaseUrl/api/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'full_name': name,
        'email': email,
        'password': password,
        'confirm_password': confirmPassword,
      }),
    ).timeout(const Duration(seconds: 15));
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    showMessage(
      payload['message']?.toString() ?? 'Registration response received.',
    );

    if (response.statusCode == 201) {
      changeMode(AuthMode.login);
    }
  }

  // Handles user login.
  Future<void> login() async {
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text;

    // Check that both fields are completed.
    if (email.isEmpty || password.isEmpty) {
      showMessage('Please enter your email and password.');
      return;
    }

    // Validate the email format.
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      showMessage('Please enter a valid email address.');
      return;
    }

    final response = await http.post(
      Uri.parse('$apiBaseUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    ).timeout(const Duration(seconds: 15));
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    showMessage(payload['message']?.toString() ?? 'Login response received.');

    if (response.statusCode == 200) {
      final accessToken = payload['access_token']?.toString();
      final user = payload['user'] as Map<String, dynamic>?;
      if (accessToken == null || accessToken.isEmpty || user == null) {
        showMessage('Login succeeded but the server response was incomplete.');
        return;
      }

      final preferences = await SharedPreferences.getInstance();
      await preferences.setString('access_token', accessToken);
      openHome(user['full_name']?.toString() ?? email);
    }
  }

  // Handles forgotten password requests.
  Future<void> forgotPassword() async {
    final email = emailController.text.trim().toLowerCase();

    // Ensure the user enters an email address.
    if (email.isEmpty) {
      showMessage('Please enter your email address.');
      return;
    }

    // Validate the email address format.
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      showMessage('Please enter a valid email address.');
      return;
    }

    final response = await http.post(
      Uri.parse('$apiBaseUrl/api/auth/forgot-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    ).timeout(const Duration(seconds: 15));
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    showMessage(payload['message']?.toString() ?? 'Reset request received.');

    final resetToken = payload['reset_token']?.toString();
    if (response.statusCode == 200 &&
        resetToken != null &&
        resetToken.isNotEmpty) {
      resetTokenController.text = resetToken;
      setState(() {
        mode = AuthMode.resetPassword;
      });
    }
  }

  Future<void> resetPassword() async {
    final token = resetTokenController.text.trim();
    final password = newPasswordController.text;
    final confirmPassword = confirmNewPasswordController.text;

    if (token.isEmpty || password.isEmpty || confirmPassword.isEmpty) {
      showMessage('All reset password fields are required.');
      return;
    }
    if (password.length < 6) {
      showMessage('Password must contain at least 6 characters.');
      return;
    }
    if (password != confirmPassword) {
      showMessage('Passwords do not match.');
      return;
    }

    final response = await http.post(
      Uri.parse('$apiBaseUrl/api/auth/reset-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'token': token,
        'new_password': password,
        'confirm_password': confirmPassword,
      }),
    ).timeout(const Duration(seconds: 15));
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    showMessage(
      payload['message']?.toString() ?? 'Password reset response received.',
    );

    if (response.statusCode == 200) {
      newPasswordController.clear();
      confirmNewPasswordController.clear();
      changeMode(AuthMode.login);
    }
  }

  // Determines which authentication operation to execute.
  Future<void> handleAuthentication() async {
    // Prevent multiple submissions.
    if (isLoading) return;

    setState(() {
      isLoading = true;
    });

    try {
      if (mode == AuthMode.register) {
        await register();
      } else if (mode == AuthMode.login) {
        await login();
      } else if (mode == AuthMode.forgotPassword) {
        await forgotPassword();
      } else {
        await resetPassword();
      }
    } on http.ClientException catch (error) {
      debugPrint('Authentication API connection failed: $error');
      if (mounted) {
        showMessage(
          'Cannot reach the API at $apiBaseUrl. Check that the backend is '
          'running and that this phone can reach your computer.',
        );
      }
    } on TimeoutException catch (error) {
      debugPrint('Authentication API request timed out: $error');
      if (mounted) {
        showMessage('The API request timed out. Check your network and try again.');
      }
    } on FormatException catch (error) {
      debugPrint('Authentication API returned invalid JSON: $error');
      if (mounted) {
        showMessage('The API returned an invalid response. Check the backend logs.');
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // Dispose of controllers when the screen is removed.
  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    resetTokenController.dispose();
    newPasswordController.dispose();
    confirmNewPasswordController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLogin = mode == AuthMode.login;
    final isRegister = mode == AuthMode.register;
    final isForgot = mode == AuthMode.forgotPassword;
    final isReset = mode == AuthMode.resetPassword;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,

                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      onPressed: toggleThemeMode,
                      icon: Icon(
                        Theme.of(context).brightness == Brightness.dark
                            ? Icons.light_mode
                            : Icons.dark_mode,
                      ),
                      tooltip: 'Toggle Light/Dark Mode',
                    ),
                  ),

                  // Authentication icon.
                  const Icon(
                    Icons.account_circle_rounded,
                    size: 75,
                    color: Color(0xFF5546D7),
                  ),

                  const SizedBox(height: 20),

                  // Dynamically displays the screen title.
                  Text(
                    isLogin
                        ? 'Welcome Back!'
                        : isRegister
                        ? 'Create Account'
                        : isReset
                        ? 'Choose a New Password'
                        : 'Reset Password',

                    textAlign: TextAlign.center,

                    style: const TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Displays a description based on the current mode.
                  Text(
                    isLogin
                        ? 'Sign in to continue'
                        : isRegister
                        ? 'Create an account to get started'
                        : isReset
                        ? 'Enter the reset token and your new password'
                        : 'Enter your email to generate a reset token',

                    textAlign: TextAlign.center,

                    style: const TextStyle(color: Colors.grey, fontSize: 15),
                  ),

                  const SizedBox(height: 35),

                  // Full name field appears only during registration.
                  if (isRegister)
                    buildField(
                      controller: nameController,
                      label: 'Full name',
                      icon: Icons.person_outline,
                    ),

                  // Email field appears in all authentication modes.
                  if (!isReset)
                    buildField(
                      controller: emailController,
                      label: 'Email address',
                      icon: Icons.email_outlined,
                    ),

                  // Password field is hidden during forgot/reset-only flows.
                  if (!isForgot && !isReset)
                    buildField(
                      controller: passwordController,
                      label: 'Password',
                      icon: Icons.lock_outline,
                      obscure: obscurePassword,

                      toggleVisibility: () {
                        setState(() {
                          obscurePassword = !obscurePassword;
                        });
                      },
                    ),

                  // Confirm password appears only during registration.
                  if (isRegister)
                    buildField(
                      controller: confirmPasswordController,
                      label: 'Confirm password',
                      icon: Icons.lock_outline,
                      obscure: obscureConfirmPassword,

                      toggleVisibility: () {
                        setState(() {
                          obscureConfirmPassword = !obscureConfirmPassword;
                        });
                      },
                    ),

                  if (isReset) ...[
                    buildField(
                      controller: resetTokenController,
                      label: 'Reset token',
                      icon: Icons.key_outlined,
                    ),
                    buildField(
                      controller: newPasswordController,
                      label: 'New password',
                      icon: Icons.lock_outline,
                      obscure: obscurePassword,
                      toggleVisibility: () {
                        setState(() {
                          obscurePassword = !obscurePassword;
                        });
                      },
                    ),
                    buildField(
                      controller: confirmNewPasswordController,
                      label: 'Confirm new password',
                      icon: Icons.lock_outline,
                      obscure: obscureConfirmPassword,
                      toggleVisibility: () {
                        setState(() {
                          obscureConfirmPassword = !obscureConfirmPassword;
                        });
                      },
                    ),
                  ],

                  // Forgot password option appears during login.
                  if (isLogin)
                    Align(
                      alignment: Alignment.centerRight,

                      child: TextButton(
                        onPressed: () {
                          changeMode(AuthMode.forgotPassword);
                        },

                        child: const Text('Forgot password?'),
                      ),
                    ),

                  // Main authentication button.
                  ElevatedButton(
                    onPressed: isLoading ? null : handleAuthentication,

                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5546D7),
                      foregroundColor: Colors.white,

                      padding: const EdgeInsets.symmetric(vertical: 17),

                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),

                    child: isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            isLogin
                                ? 'Login'
                                : isRegister
                                ? 'Create Account'
                                : isForgot
                                ? 'Generate Reset Token'
                                : 'Reset Password',
                          ),
                  ),

                  const SizedBox(height: 25),

                  // Switches between login and registration.
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.center,

                    children: [
                      Text(
                        isLogin
                            ? "Don't have an account? "
                            : isRegister
                            ? 'Already have an account? '
                            : isReset
                            ? 'Return to '
                            : 'Remember your password? ',
                      ),

                      TextButton(
                        onPressed: () {
                          if (!isReset) {
                            changeMode(
                              isLogin ? AuthMode.register : AuthMode.login,
                            );
                          } else {
                            changeMode(AuthMode.login);
                          }
                        },

                        child: Text(isLogin ? 'Register' : 'Login'),
                      ),
                    ],
                  ),

                  // Additional navigation during password recovery.
                  if (isForgot)
                    TextButton(
                      onPressed: () {
                        changeMode(AuthMode.login);
                      },

                      child: const Text('Back to Login'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Reusable method for creating text fields.
  // This avoids repeating the same TextField implementation.

  Widget buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscure = false,
    VoidCallback? toggleVisibility,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),

      child: TextField(
        controller: controller,

        obscureText: obscure,

        decoration: InputDecoration(
          labelText: label,

          prefixIcon: Icon(icon),

          // Displays the password visibility button when needed.
          suffixIcon: toggleVisibility == null
              ? null
              : IconButton(
                  onPressed: toggleVisibility,

                  icon: Icon(obscure ? Icons.visibility_off : Icons.visibility),
                ),

          filled: true,
          fillColor: Colors.white,

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}
