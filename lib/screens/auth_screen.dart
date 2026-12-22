import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../main.dart';
import '../services/user_service.dart';
import 'home_screen.dart';

// Defines the available authentication screens.
enum AuthMode { login, register, forgotPassword }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  // Firebase Authentication instance.
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Current authentication screen.
  AuthMode mode = AuthMode.register;

  // Input controllers.
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  // Password visibility.
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;

  // Loading state.
  bool isLoading = false;

  // Switch between authentication screens.
  void changeMode(AuthMode newMode) {
    setState(() {
      mode = newMode;
    });
  }

  // Display messages.
  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  // Navigate to the home screen.
  void openHome(String userName) {
    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => HomeScreen(userName: userName)),
    );
  }

  // Handle Firebase authentication errors.
  String getFirebaseErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'email-already-in-use':
        return 'An account already exists with this email address.';

      case 'invalid-email':
        return 'Please enter a valid email address.';

      case 'weak-password':
        return 'Your password is too weak. Use at least 6 characters.';

      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';

      case 'user-disabled':
        return 'This account has been disabled.';

      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';

      case 'network-request-failed':
        return 'Network error. Check your internet connection.';

      default:
        return error.message ?? 'An authentication error occurred.';
    }
  }

  // Register a new user.
  Future<void> register() async {
    final name = nameController.text.trim();
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;

    // Validate required fields.
    if (name.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      showMessage('Please fill in all fields.');
      return;
    }

    // Validate email format.
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      showMessage('Please enter a valid email address.');
      return;
    }

    // Validate password length.
    if (password.length < 6) {
      showMessage('Password must contain at least 6 characters.');
      return;
    }

    // Check password confirmation.
    if (password != confirmPassword) {
      showMessage('Passwords do not match.');
      return;
    }

    try {
      // Create account using Firebase Authentication.
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Get the newly created user.
      final user = credential.user;

      if (user == null) {
        throw Exception('Unable to retrieve the new user.');
      }

      // Save the user's full name in Firebase Authentication.
      await user.updateDisplayName(name);

      // Refresh the user information.
      await user.reload();

      final updatedUser = _auth.currentUser;

      if (updatedUser == null) {
        throw Exception('Unable to retrieve the updated user.');
      }

      // Save the user's profile in Cloud Firestore.
      await UserService().saveUserProfile(updatedUser);

      // Sign out so the user can log in using the new account.
      await _auth.signOut();

      if (!mounted) return;

      // Clear password fields.
      passwordController.clear();
      confirmPasswordController.clear();

      // Return to login screen.
      changeMode(AuthMode.login);

      showMessage('Account created successfully! Please log in.');
    } on FirebaseAuthException catch (error) {
      showMessage(getFirebaseErrorMessage(error));
    } catch (error) {
      debugPrint('Registration error: $error');
      showMessage('Something went wrong during registration.');
    }
  }

  // Log in an existing user.
  Future<void> login() async {
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text;

    // Validate fields.
    if (email.isEmpty || password.isEmpty) {
      showMessage('Please enter your email and password.');
      return;
    }

    // Validate email.
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      showMessage('Please enter a valid email address.');
      return;
    }

    try {
      // Authenticate using Firebase.
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        showMessage('Unable to retrieve your account information.');
        return;
      }

      // Create or update the user's Firestore profile.
      await UserService().saveUserProfile(user);

      // Use the user's display name or email as a fallback.
      final userName = user.displayName?.isNotEmpty == true
          ? user.displayName!
          : email;

      showMessage('Login successful!');

      openHome(userName);
    } on FirebaseAuthException catch (error) {
      showMessage(getFirebaseErrorMessage(error));
    } catch (error) {
      debugPrint('Login error: $error');
      showMessage('Something went wrong during login.');
    }
  }

  // Send a password reset email through Firebase.
  Future<void> forgotPassword() async {
    final email = emailController.text.trim().toLowerCase();

    if (email.isEmpty) {
      showMessage('Please enter your email address.');
      return;
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      showMessage('Please enter a valid email address.');
      return;
    }

    try {
      await _auth.sendPasswordResetEmail(email: email);

      if (!mounted) return;

      changeMode(AuthMode.login);

      showMessage(
        'If an account exists for this email, a password reset email will be sent.',
      );
    } on FirebaseAuthException catch (error) {
      showMessage(getFirebaseErrorMessage(error));
    } catch (error) {
      debugPrint('Password reset error: $error');
      showMessage('Something went wrong. Please try again.');
    }
  }

  // Execute the selected authentication operation.
  Future<void> handleAuthentication() async {
    if (isLoading) return;

    setState(() {
      isLoading = true;
    });

    try {
      if (mode == AuthMode.register) {
        await register();
      } else if (mode == AuthMode.login) {
        await login();
      } else {
        await forgotPassword();
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // Dispose of controllers.
  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLogin = mode == AuthMode.login;
    final isRegister = mode == AuthMode.register;
    final isForgot = mode == AuthMode.forgotPassword;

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
                  // Theme toggle.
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

                  // Screen title.
                  Text(
                    isLogin
                        ? 'Welcome Back!'
                        : isRegister
                        ? 'Create Account'
                        : 'Reset Password',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Screen description.
                  Text(
                    isLogin
                        ? 'Sign in to continue'
                        : isRegister
                        ? 'Create an account to get started'
                        : 'Enter your email to reset your password',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.grey, fontSize: 15),
                  ),

                  const SizedBox(height: 35),

                  // Full name field.
                  if (isRegister)
                    buildField(
                      controller: nameController,
                      label: 'Full name',
                      icon: Icons.person_outline,
                    ),

                  // Email field.
                  buildField(
                    controller: emailController,
                    label: 'Email address',
                    icon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                  ),

                  // Password field.
                  if (!isForgot)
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

                  // Confirm password field.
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

                  // Forgot password option.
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
                                : 'Send Reset Email',
                          ),
                  ),

                  const SizedBox(height: 25),

                  // Switch between login and registration.
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.center,
                    children: [
                      Text(
                        isLogin
                            ? "Don't have an account? "
                            : isRegister
                            ? 'Already have an account? '
                            : 'Remember your password? ',
                      ),
                      TextButton(
                        onPressed: () {
                          if (isForgot) {
                            changeMode(AuthMode.login);
                          } else {
                            changeMode(
                              isLogin ? AuthMode.register : AuthMode.login,
                            );
                          }
                        },
                        child: Text(isLogin ? 'Register' : 'Login'),
                      ),
                    ],
                  ),

                  // Back to login option.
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
  Widget buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscure = false,
    VoidCallback? toggleVisibility,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),

          // Password visibility button.
          suffixIcon: toggleVisibility == null
              ? null
              : IconButton(
                  onPressed: toggleVisibility,
                  icon: Icon(obscure ? Icons.visibility_off : Icons.visibility),
                ),

          filled: true,
          fillColor: Theme.of(context).brightness == Brightness.dark
              ? Theme.of(context).colorScheme.surfaceContainerHighest
              : Colors.white,

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}
