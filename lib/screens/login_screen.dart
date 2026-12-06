// Hug - Log in screen

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/colors.dart';
import '../widgets/collaboration_footer.dart';
import 'main_shell.dart';
import 'signup_screen.dart';
import 'welcome_screen.dart';
import 'forgot_password_screen.dart';
import '../services/auth_service.dart';

// =====================================================
// UPPERCASE TEXT FORMATTER
// =====================================================

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}

// =====================================================
// LOGIN SCREEN
// =====================================================

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // ---------------------------------------------------
  // TEXT BOXES AND FOCUS
  // ---------------------------------------------------

  final TextEditingController studentNumberController = TextEditingController();

  final TextEditingController passwordController = TextEditingController();

  final FocusNode studentNumberFocus = FocusNode();
  final FocusNode passwordFocus = FocusNode();

  bool hidePassword = true;
  bool rememberMe = false;
  bool submitted = false;
  bool isLoggingIn = false;
  bool isLoadingRememberMe = true;
  bool isUpdatingRememberMe = false;

  // ---------------------------------------------------
  // REMEMBER ME STORAGE KEY
  // ---------------------------------------------------

  static const String _rememberKey = 'hug_remembered_student_number';

  // ---------------------------------------------------
  // VALIDATION SETTINGS
  // ---------------------------------------------------

  String? studentNumberError;
  String? passwordError;
  String? loginError;

  String loginFailMessage = 'Wrong student number or password.';

  final RegExp studentNumberPattern = RegExp(r'^\d{4}-\d{5}-[A-Za-z]{2}-\d$');

  final int maxStudentNumberLength = 15;
  final int maxPasswordLength = 64;

  // ---------------------------------------------------
  // INITIALIZE LOGIN SCREEN
  // ---------------------------------------------------

  @override
  void initState() {
    super.initState();

    // Load the saved student number when the
    // login screen opens.
    _loadRememberedStudentNumber();
  }

  // ---------------------------------------------------
  // LOAD REMEMBERED STUDENT NUMBER
  // ---------------------------------------------------

  Future<void> _loadRememberedStudentNumber() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final String? savedNumber = prefs.getString(_rememberKey);

      if (!mounted) return;

      if (savedNumber != null &&
          savedNumber.isNotEmpty &&
          studentNumberPattern.hasMatch(savedNumber)) {
        setState(() {
          studentNumberController.text = savedNumber;
          rememberMe = true;
        });
      }
    } catch (_) {
      debugPrint('HUG: Could not load remembered student number.');
    } finally {
      if (mounted) {
        setState(() {
          isLoadingRememberMe = false;
        });
      }
    }
  }

  // ---------------------------------------------------
  // SAVE REMEMBERED STUDENT NUMBER
  // ---------------------------------------------------

  Future<void> _saveRememberedStudentNumber(
    String studentNumber,
    bool shouldRemember,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    if (shouldRemember) {
      final bool saved = await prefs.setString(
        _rememberKey,
        studentNumber.trim().toUpperCase(),
      );

      if (!saved) {
        throw StateError('Could not save remembered student number.');
      }
    } else {
      final bool removed = await prefs.remove(_rememberKey);

      if (!removed) {
        throw StateError('Could not remove remembered student number.');
      }
    }
  }

  // ---------------------------------------------------
  // REMEMBER ME CHECKBOX
  // ---------------------------------------------------

  Future<void> _toggleRememberMe() async {
    if (isLoggingIn || isLoadingRememberMe || isUpdatingRememberMe) {
      return;
    }

    final bool previousValue = rememberMe;

    setState(() {
      rememberMe = !rememberMe;
      isUpdatingRememberMe = true;
    });

    try {
      // Remove the saved student number immediately
      // when Remember me is unchecked.
      if (!rememberMe) {
        final prefs = await SharedPreferences.getInstance();

        final bool removed = await prefs.remove(_rememberKey);

        if (!removed) {
          throw StateError('Could not remove remembered student number.');
        }
      }

      // When checked, the student number will only
      // be saved after successful authentication.
    } catch (_) {
      if (!mounted) return;

      setState(() {
        rememberMe = previousValue;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not update Remember me. '
            'Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isUpdatingRememberMe = false;
        });
      }
    }
  }

  // ---------------------------------------------------
  // STUDENT NUMBER VALIDATION
  // ---------------------------------------------------

  String? validateStudentNumber() {
    final String value = studentNumberController.text.trim();

    if (value.isEmpty) {
      return 'Student number is required.';
    }

    if (!studentNumberPattern.hasMatch(value)) {
      return 'Wrong format. Example: 2024-13242-MN-0';
    }

    return null;
  }

  // ---------------------------------------------------
  // PASSWORD VALIDATION
  // ---------------------------------------------------

  String? validatePassword() {
    if (passwordController.text.isEmpty) {
      return 'Password is required.';
    }

    return null;
  }

  // ---------------------------------------------------
  // VALIDATE THE WHOLE FORM
  // ---------------------------------------------------

  bool validateForm() {
    final String? studentError = validateStudentNumber();

    final String? createError = validatePassword();

    setState(() {
      studentNumberError = studentError;
      passwordError = createError;
      loginError = null;
    });

    if (studentError != null) {
      focusOn(studentNumberFocus);
    } else if (createError != null) {
      focusOn(passwordFocus);
    }

    return studentError == null && createError == null;
  }

  // ---------------------------------------------------
  // LIVE ERROR VALIDATION
  // ---------------------------------------------------

  void refreshErrors() {
    if (!submitted) return;

    setState(() {
      studentNumberError = validateStudentNumber();

      passwordError = validatePassword();

      loginError = null;
    });
  }

  // ---------------------------------------------------
  // FOCUS ON INVALID FIELD
  // ---------------------------------------------------

  void focusOn(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      node.requestFocus();

      final BuildContext? boxContext = node.context;

      if (boxContext != null) {
        Scrollable.ensureVisible(
          boxContext,
          duration: const Duration(milliseconds: 300),
          alignment: 0.2,
        );
      }
    });
  }

  // ---------------------------------------------------
  // LOGIN CHECK (SUPABASE BACKEND)
  // ---------------------------------------------------

  Future<bool> checkLogin(String studentNumber, String password) async {
    loginFailMessage = 'Wrong student number or password.';

    try {
      // Find the email belonging to the registered
      // student number using the existing RPC function.
      final dynamic result = await Supabase.instance.client.rpc(
        'email_for_student_number',
        params: {'sn': studentNumber},
      );

      final String? email = result as String?;

      if (email == null || email.isEmpty) {
        return false;
      }

      // Authenticate using the existing AuthService.
      final authService = AuthService();

      return await authService.signInWithEmail(
        email: email,
        password: password,
        studentNumber: studentNumber,
      );
    } on AuthException catch (error) {
      if (error.code == 'email_not_confirmed' ||
          error.message.toLowerCase().contains('email not confirmed')) {
        loginFailMessage =
            'Your email is not verified yet. '
            'Check your inbox for the 6-digit code.';
      }

      debugPrint('HUG authentication failed.');

      return false;
    } catch (_) {
      debugPrint('HUG authentication failed.');

      return false;
    }
  }

  // ---------------------------------------------------
  // HANDLE LOGIN
  // ---------------------------------------------------

  Future<void> handleLogin() async {
    if (isLoggingIn || isLoadingRememberMe || isUpdatingRememberMe) {
      return;
    }

    submitted = true;

    // Validate the fields before contacting Supabase.
    if (!validateForm()) return;

    // Normalize the student number.
    final String studentNumber = studentNumberController.text
        .trim()
        .toUpperCase();

    studentNumberController.text = studentNumber;

    final String password = passwordController.text;

    final bool shouldRemember = rememberMe;

    FocusScope.of(context).unfocus();

    setState(() {
      isLoggingIn = true;
      loginError = null;
    });

    // Verify the registered student account.
    final bool success = await checkLogin(studentNumber, password);

    if (!success) {
      if (!mounted) return;

      setState(() {
        isLoggingIn = false;
        loginError = loginFailMessage;
      });

      return;
    }

    // -------------------------------------------------
    // REMEMBER ME
    // Save only after successful authentication.
    // Passwords are NEVER saved in SharedPreferences.
    // -------------------------------------------------

    bool rememberSaveFailed = false;

    try {
      await _saveRememberedStudentNumber(studentNumber, shouldRemember);
    } catch (_) {
      // A local storage error should not prevent
      // a successfully authenticated user from logging in.
      rememberSaveFailed = true;

      debugPrint('HUG: Could not save Remember me preference.');
    }

    if (!mounted) return;

    passwordController.clear();

    setState(() {
      isLoggingIn = false;
      hidePassword = true;
    });

    if (rememberSaveFailed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Logged in successfully, but Remember me '
            'could not be updated.',
          ),
        ),
      );
    }

    // Navigate to the existing HUG MainShell.
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const MainShell()),
      (route) => false,
    );
  }

  // ---------------------------------------------------
  // ERROR MESSAGE WIDGET
  // ---------------------------------------------------

  Widget buildError(String? message) {
    if (message == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(left: 16, top: 6),
      child: Text(
        message,
        style: const TextStyle(fontSize: 12, color: Colors.red),
      ),
    );
  }

  // ---------------------------------------------------
  // DISPOSE CONTROLLERS
  // ---------------------------------------------------

  @override
  void dispose() {
    studentNumberController.dispose();
    passwordController.dispose();

    studentNumberFocus.dispose();
    passwordFocus.dispose();

    super.dispose();
  }

  // ---------------------------------------------------
  // TEXT FIELD WIDGET
  // ---------------------------------------------------

  Widget buildField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hint,
    required IconData icon,
    bool obscure = false,
    Widget? suffix,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
    bool isPassword = false,
  }) {
    return TextField(
      controller: controller,
      focusNode: focusNode,

      enabled: !isLoggingIn && !isLoadingRememberMe,

      obscureText: obscure,

      keyboardType: keyboardType,

      textCapitalization: capitalization,

      inputFormatters: formatters,

      // Do not autocorrect or suggest passwords,
      // even when the password is visible.
      autocorrect: !isPassword,
      enableSuggestions: !isPassword,

      onChanged: (String value) {
        refreshErrors();
      },

      cursorColor: kCoral,

      style: const TextStyle(fontSize: 14, color: Colors.black87),

      decoration: InputDecoration(
        hintText: hint,

        hintStyle: const TextStyle(fontSize: 14, color: Color(0xFFBDBDBD)),

        filled: true,
        fillColor: kButtonGrey,

        prefixIcon: Icon(icon, color: Colors.black54, size: 24),

        suffixIcon: suffix,

        contentPadding: const EdgeInsets.symmetric(vertical: 14),

        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  // ---------------------------------------------------
  // REMEMBER ME WIDGET
  // ---------------------------------------------------

  Widget buildRememberMe() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,

      onTap: isLoggingIn || isLoadingRememberMe || isUpdatingRememberMe
          ? null
          : _toggleRememberMe,

      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 20,
            height: 20,

            decoration: BoxDecoration(
              color: rememberMe ? kCoral : Colors.white,

              border: Border.all(color: kCoral, width: 2),

              borderRadius: BorderRadius.circular(3),
            ),

            child: rememberMe
                ? const Icon(Icons.check, size: 14, color: Colors.white)
                : null,
          ),

          const SizedBox(width: 8),

          const Text(
            'Remember me',
            style: TextStyle(fontSize: 14, color: Colors.black87),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------
  // LOGIN SCREEN UI
  // ---------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    const SizedBox(height: 16),

                    // BACK ARROW
                    GestureDetector(
                      onTap: isLoggingIn
                          ? null
                          : () {
                              if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              } else {
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const WelcomeScreen(),
                                  ),
                                );
                              }
                            },

                      child: const Icon(
                        Icons.arrow_back,
                        color: Colors.black,
                        size: 26,
                      ),
                    ),

                    const SizedBox(height: 22),

                    // TITLE
                    const Text(
                      'Log in',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                      ),
                    ),

                    const SizedBox(height: 22),

                    // STUDENT NUMBER LABEL
                    const Text(
                      'Student Number',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                      ),
                    ),

                    const SizedBox(height: 8),

                    // STUDENT NUMBER FIELD
                    buildField(
                      controller: studentNumberController,
                      focusNode: studentNumberFocus,
                      hint: 'Student Number',
                      icon: Icons.numbers,

                      capitalization: TextCapitalization.characters,

                      formatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[0-9A-Za-z-]'),
                        ),

                        UpperCaseTextFormatter(),

                        LengthLimitingTextInputFormatter(
                          maxStudentNumberLength,
                        ),
                      ],
                    ),

                    buildError(studentNumberError),

                    const SizedBox(height: 18),

                    // PASSWORD LABEL
                    const Text(
                      'Password',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                      ),
                    ),

                    const SizedBox(height: 8),

                    // PASSWORD FIELD
                    buildField(
                      controller: passwordController,
                      focusNode: passwordFocus,
                      hint: 'Password',
                      icon: Icons.lock_outline,

                      obscure: hidePassword,
                      isPassword: true,

                      keyboardType: TextInputType.visiblePassword,

                      formatters: [
                        LengthLimitingTextInputFormatter(maxPasswordLength),
                      ],

                      suffix: IconButton(
                        tooltip: hidePassword
                            ? 'Show password'
                            : 'Hide password',

                        onPressed: isLoggingIn
                            ? null
                            : () {
                                setState(() {
                                  hidePassword = !hidePassword;
                                });
                              },

                        icon: Icon(
                          hidePassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,

                          color: Colors.black54,
                        ),
                      ),
                    ),

                    buildError(passwordError),

                    const SizedBox(height: 22),

                    // LOGIN ERROR MESSAGE
                    if (loginError != null) ...[
                      Center(
                        child: Text(
                          loginError!,
                          textAlign: TextAlign.center,

                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.red,
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),
                    ],

                    // LOGIN BUTTON
                    Center(
                      child: SizedBox(
                        width: 290,
                        height: 42,

                        child: ElevatedButton(
                          onPressed:
                              isLoggingIn ||
                                  isLoadingRememberMe ||
                                  isUpdatingRememberMe
                              ? null
                              : handleLogin,

                          style: ElevatedButton.styleFrom(
                            backgroundColor: kCoral,
                            foregroundColor: Colors.white,

                            disabledBackgroundColor: kCoral,
                            disabledForegroundColor: Colors.white,

                            elevation: 0,

                            shape: const StadiumBorder(),
                          ),

                          child: isLoggingIn
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,

                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Log in',

                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // REMEMBER ME + FORGOT PASSWORD
                    Row(
                      children: [
                        buildRememberMe(),

                        const Spacer(),

                        GestureDetector(
                          onTap: isLoggingIn
                              ? null
                              : () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const ForgotPasswordScreen(),
                                    ),
                                  );
                                },

                          child: const Text(
                            'Forgot Password?',

                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: kCoral,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    // SIGN UP LINK
                    Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,

                        children: [
                          const Text(
                            "Don't have an account? ",

                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.black87,
                            ),
                          ),

                          GestureDetector(
                            onTap: isLoggingIn
                                ? null
                                : () {
                                    Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const SignUpScreen(),
                                      ),
                                    );
                                  },

                            child: const Text(
                              'Sign Up',

                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: kCoral,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // FOOTER
            const SizedBox(height: 12),
            const CollaborationFooter(),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
