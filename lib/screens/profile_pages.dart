import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/colors.dart';

const Color _kBackground = Color(0xFFF4F4F4);

// =====================================================
// SHARED PAGE LAYOUT
// =====================================================

class _PageShell extends StatelessWidget {
  final String title;
  final Widget child;

  const _PageShell({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBackground,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back,
                      color: Colors.black,
                      size: 24,
                    ),
                    tooltip: 'Back',
                  ),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// SHARED WHITE CARD
// =====================================================

Widget _card({required Widget child}) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: child,
  );
}

// =====================================================
// PERSONAL INFORMATION
// =====================================================

class PersonalInformationScreen extends StatelessWidget {
  const PersonalInformationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final Map<String, dynamic>? meta = user?.userMetadata;

    String value(String key) {
      final String text = (meta?[key]?.toString() ?? '').trim();

      return text.isEmpty ? '--' : text;
    }

    final String userEmail = (user?.email ?? '').trim();

    final String email = userEmail.isEmpty ? '--' : userEmail;

    return _PageShell(
      title: 'Personal Information',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _infoRow('First name', value('first_name')),
                _infoRow('Middle name', value('middle_name')),
                _infoRow('Last name', value('last_name')),
                _infoRow('Suffix', value('suffix')),
                _infoRow('Student number', value('student_number')),
                _infoRow('Email', email, isLast: true),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'To correct any of these details, '
              'please contact the OCPS.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Colors.black54,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String text, {bool isLast = false}) {
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              textAlign: TextAlign.left,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              text,
              textAlign: TextAlign.left,
              softWrap: true,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.4,
                color: Colors.black87,
              ),
            ),
            if (!isLast) ...[
              const SizedBox(height: 10),
              const Divider(height: 1, thickness: 1, color: Color(0xFFE6E6E6)),
            ],
          ],
        ),
      ),
    );
  }
}

// =====================================================
// ACCOUNT AND SECURITY
// =====================================================

class AccountSecurityScreen extends StatefulWidget {
  const AccountSecurityScreen({super.key});

  @override
  State<AccountSecurityScreen> createState() => _AccountSecurityScreenState();
}

class _AccountSecurityScreenState extends State<AccountSecurityScreen> {
  // =====================================================
  // CONTROLLERS
  // =====================================================

  final TextEditingController _current = TextEditingController();

  final TextEditingController _new = TextEditingController();

  final TextEditingController _confirm = TextEditingController();

  final FocusNode _currentFocus = FocusNode();
  final FocusNode _newFocus = FocusNode();
  final FocusNode _confirmFocus = FocusNode();

  // =====================================================
  // INDEPENDENT PASSWORD VISIBILITY
  // =====================================================

  bool _hideCurrent = true;
  bool _hideNew = true;
  bool _hideConfirm = true;

  bool _saving = false;
  bool _submitted = false;

  // =====================================================
  // VALIDATION SETTINGS
  // =====================================================

  static const int _minPasswordLength = 8;
  static const int _maxPasswordLength = 64;

  String? _currentError;
  String? _newError;
  String? _confirmError;
  String? _serverError;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();

    _currentFocus.dispose();
    _newFocus.dispose();
    _confirmFocus.dispose();

    super.dispose();
  }

  // =====================================================
  // GET LOGGED-IN STUDENT INFORMATION
  // =====================================================

  String _getUserValue(String key) {
    final user = Supabase.instance.client.auth.currentUser;
    final meta = user?.userMetadata;

    return (meta?[key]?.toString() ?? '')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .toLowerCase();
  }

  // =====================================================
  // PASSWORD REQUIREMENT CHECKS
  // =====================================================

  bool _hasValidLength(String password) {
    return password.length >= _minPasswordLength &&
        password.length <= _maxPasswordLength;
  }

  bool _hasUppercase(String password) {
    return RegExp(r'[A-Z]').hasMatch(password);
  }

  bool _hasLowercase(String password) {
    return RegExp(r'[a-z]').hasMatch(password);
  }

  bool _hasNumber(String password) {
    return RegExp(r'[0-9]').hasMatch(password);
  }

  bool _hasSpecialCharacter(String password) {
    return RegExp(r'[^A-Za-z0-9\s]').hasMatch(password);
  }

  bool _hasValidSpaces(String password) {
    return password.isNotEmpty && password == password.trim();
  }

  bool _containsStudentNumber(String password) {
    final studentNumber = _getUserValue('student_number');

    return studentNumber.isNotEmpty &&
        password.toLowerCase().contains(studentNumber);
  }

  bool _containsFirstName(String password) {
    final firstName = _getUserValue('first_name');

    return firstName.length >= 3 && password.toLowerCase().contains(firstName);
  }

  bool _containsLastName(String password) {
    final lastName = _getUserValue('last_name');

    return lastName.length >= 3 && password.toLowerCase().contains(lastName);
  }

  bool _hasNoPersonalInformation(String password) {
    return password.isNotEmpty &&
        !_containsStudentNumber(password) &&
        !_containsFirstName(password) &&
        !_containsLastName(password);
  }

  // =====================================================
  // CURRENT PASSWORD VALIDATION
  // =====================================================

  String? _validateCurrentPassword() {
    if (_current.text.isEmpty) {
      return 'Current password is required.';
    }

    return null;
  }

  // =====================================================
  // NEW PASSWORD VALIDATION
  // Same password rules as Sign Up
  // =====================================================

  String? _validateNewPassword() {
    final String password = _new.text;

    if (password.isEmpty) {
      return 'New password is required.';
    }

    if (!_hasValidSpaces(password)) {
      return 'Password cannot start or end with a space.';
    }

    if (password.length < _minPasswordLength) {
      return 'Password must be at least '
          '$_minPasswordLength characters.';
    }

    if (password.length > _maxPasswordLength) {
      return 'Password must be '
          '$_maxPasswordLength characters or less.';
    }

    if (!_hasUppercase(password)) {
      return 'Add at least 1 uppercase letter (A to Z).';
    }

    if (!_hasLowercase(password)) {
      return 'Add at least 1 lowercase letter (a to z).';
    }

    if (!_hasNumber(password)) {
      return 'Add at least 1 number (0 to 9).';
    }

    if (!_hasSpecialCharacter(password)) {
      return 'Add at least 1 special character '
          '(example: ! @ # \$ %).';
    }

    if (_containsStudentNumber(password)) {
      return 'Password must not contain your student number.';
    }

    if (_containsFirstName(password)) {
      return 'Password must not contain your first name.';
    }

    if (_containsLastName(password)) {
      return 'Password must not contain your last name.';
    }

    if (password == _current.text) {
      return 'New password must be different from '
          'your current password.';
    }

    return null;
  }

  // =====================================================
  // CONFIRM PASSWORD VALIDATION
  // =====================================================

  String? _validateConfirmPassword() {
    if (_confirm.text.isEmpty) {
      return 'Please confirm your new password.';
    }

    if (_new.text != _confirm.text) {
      return 'Passwords do not match.';
    }

    return null;
  }

  // =====================================================
  // VALIDATE THE WHOLE FORM
  // =====================================================

  bool _validateForm() {
    final currentError = _validateCurrentPassword();
    final newError = _validateNewPassword();
    final confirmError = _validateConfirmPassword();

    setState(() {
      _currentError = currentError;
      _newError = newError;
      _confirmError = confirmError;
      _serverError = null;
    });

    if (currentError != null) {
      _focusOn(_currentFocus);
    } else if (newError != null) {
      _focusOn(_newFocus);
    } else if (confirmError != null) {
      _focusOn(_confirmFocus);
    }

    return currentError == null && newError == null && confirmError == null;
  }

  // =====================================================
  // LIVE VALIDATION
  // =====================================================

  void _refreshErrors() {
    setState(() {
      _serverError = null;

      if (_submitted) {
        _currentError = _validateCurrentPassword();
        _newError = _validateNewPassword();
        _confirmError = _validateConfirmPassword();
      }
    });
  }

  // =====================================================
  // FOCUS AND SCROLL TO INVALID FIELD
  // =====================================================

  void _focusOn(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      node.requestFocus();

      final boxContext = node.context;

      if (boxContext != null) {
        Scrollable.ensureVisible(
          boxContext,
          duration: const Duration(milliseconds: 300),
          alignment: 0.2,
        );
      }
    });
  }

  // =====================================================
  // CHANGE PASSWORD THROUGH SUPABASE AUTH
  // =====================================================

  Future<void> _changePassword() async {
    if (_saving) return;

    _submitted = true;

    // Stop if any validation fails.
    if (!_validateForm()) return;

    final String current = _current.text;
    final String next = _new.text;

    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    final String? email = user?.email;

    if (user == null || email == null || email.isEmpty) {
      setState(() {
        _serverError = 'No active account found. Please log in again.';
      });
      return;
    }

    final String originalUserId = user.id;

    FocusScope.of(context).unfocus();

    setState(() {
      _saving = true;
      _serverError = null;

      // Hide all passwords while updating.
      _hideCurrent = true;
      _hideNew = true;
      _hideConfirm = true;
    });

    try {
      // Verify the student's current password.
      try {
        final response = await client.auth.signInWithPassword(
          email: email,
          password: current,
        );

        // Make sure we are still updating the correct account.
        if (response.user?.id != originalUserId ||
            client.auth.currentUser?.id != originalUserId) {
          if (!mounted) return;

          setState(() {
            _serverError =
                'Account verification failed. '
                'Please log in again.';
          });

          return;
        }
      } on AuthException catch (e) {
        if (!mounted) return;

        if (e.code == 'invalid_credentials') {
          setState(() {
            _currentError = 'Current password is incorrect.';
          });

          _focusOn(_currentFocus);
        } else {
          setState(() {
            _serverError = e.message;
          });
        }

        return;
      }

      // Update the actual password in Supabase Auth.
      await client.auth.updateUser(UserAttributes(password: next));

      if (!mounted) return;

      // Clear all password fields.
      _current.clear();
      _new.clear();
      _confirm.clear();

      setState(() {
        _submitted = false;

        _hideCurrent = true;
        _hideNew = true;
        _hideConfirm = true;

        _currentError = null;
        _newError = null;
        _confirmError = null;
        _serverError = null;
      });

      // Display success message.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.white),
              SizedBox(width: 10),
              Expanded(child: Text('Password updated successfully.')),
            ],
          ),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } on AuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _serverError = e.message;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _serverError =
            'Could not update password. '
            'Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  // =====================================================
  // PASSWORD TEXT FIELD
  // =====================================================

  Widget _field({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool isHidden,
    required VoidCallback onToggle,
    String? errorText,
    TextInputAction textInputAction = TextInputAction.next,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        obscureText: isHidden,
        enabled: !_saving,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: TextInputType.visiblePassword,
        textInputAction: textInputAction,
        cursorColor: kCoral,

        style: const TextStyle(fontSize: 14, color: Colors.black87),

        onChanged: (_) {
          _refreshErrors();
        },

        onSubmitted: (_) {
          if (textInputAction == TextInputAction.done) {
            _changePassword();
          }
        },

        decoration: InputDecoration(
          labelText: label,

          labelStyle: const TextStyle(fontSize: 13, color: Colors.black54),

          floatingLabelStyle: TextStyle(
            color: kCoral,
            fontWeight: FontWeight.w500,
          ),

          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 16,
          ),

          errorText: errorText,
          errorMaxLines: 3,

          errorStyle: const TextStyle(
            fontSize: 11.5,
            height: 1.4,
            color: Colors.red,
          ),

          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFDADADA)),
          ),

          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: kCoral, width: 1.5),
          ),

          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.red),
          ),

          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.red, width: 1.5),
          ),

          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE6E6E6)),
          ),

          suffixIcon: IconButton(
            tooltip: isHidden ? 'Show password' : 'Hide password',

            icon: Icon(
              isHidden
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: Colors.black45,
              size: 21,
            ),

            onPressed: _saving ? null : onToggle,
          ),
        ),
      ),
    );
  }

  // =====================================================
  // INDIVIDUAL PASSWORD REQUIREMENT
  // =====================================================

  Widget _requirement(String label, bool passed) {
    final bool hasInput = _new.text.isNotEmpty;

    final Color color = passed
        ? const Color(0xFF2E7D32)
        : hasInput
        ? Colors.black54
        : Colors.black38;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            passed ? Icons.check_circle_outline : Icons.radio_button_unchecked,
            size: 16,
            color: color,
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, height: 1.4, color: color),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // LIVE PASSWORD REQUIREMENTS CHECKLIST
  // =====================================================

  Widget _passwordRequirements() {
    final String password = _new.text;

    return Container(
      width: double.infinity,

      margin: const EdgeInsets.only(bottom: 18),

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: const Color(0xFFF8F8F8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFECECEC)),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Password requirements',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),

          const SizedBox(height: 10),

          _requirement('8–64 characters', _hasValidLength(password)),

          _requirement(
            'At least one uppercase letter',
            _hasUppercase(password),
          ),

          _requirement(
            'At least one lowercase letter',
            _hasLowercase(password),
          ),

          _requirement('At least one number', _hasNumber(password)),

          _requirement(
            'At least one special character',
            _hasSpecialCharacter(password),
          ),

          _requirement(
            'No spaces at the beginning or end',
            _hasValidSpaces(password),
          ),

          _requirement(
            'Does not contain your student number, '
            'first name, or last name',
            _hasNoPersonalInformation(password),
          ),

          _requirement(
            'Different from your current password',
            password.isNotEmpty &&
                _current.text.isNotEmpty &&
                password != _current.text,
          ),
        ],
      ),
    );
  }

  // =====================================================
  // SERVER ERROR MESSAGE
  // =====================================================

  Widget _serverErrorMessage() {
    if (_serverError == null) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,

      margin: const EdgeInsets.only(bottom: 16),

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: const Color(0xFFFFF0F0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFFDADA)),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, size: 18, color: Colors.red),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              _serverError!,
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Colors.red,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // ACCOUNT AND SECURITY UI
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return _PageShell(
      title: 'Account and Security',

      child: _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Change Password',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.black,
              ),
            ),

            const SizedBox(height: 6),

            const Text(
              'Keep your account secure by using '
              'a strong password.',
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Colors.black54,
              ),
            ),

            const SizedBox(height: 20),

            // CURRENT PASSWORD
            _field(
              label: 'Current password',
              controller: _current,
              focusNode: _currentFocus,
              isHidden: _hideCurrent,
              errorText: _currentError,

              onToggle: () {
                setState(() {
                  _hideCurrent = !_hideCurrent;
                });
              },
            ),

            // NEW PASSWORD
            _field(
              label: 'New password',
              controller: _new,
              focusNode: _newFocus,
              isHidden: _hideNew,
              errorText: _newError,

              onToggle: () {
                setState(() {
                  _hideNew = !_hideNew;
                });
              },
            ),

            // LIVE PASSWORD REQUIREMENTS
            _passwordRequirements(),

            // CONFIRM NEW PASSWORD
            _field(
              label: 'Confirm new password',
              controller: _confirm,
              focusNode: _confirmFocus,
              isHidden: _hideConfirm,
              errorText: _confirmError,
              textInputAction: TextInputAction.done,

              onToggle: () {
                setState(() {
                  _hideConfirm = !_hideConfirm;
                });
              },
            ),

            // PASSWORD MATCH INDICATOR
            if (_confirm.text.isNotEmpty && _confirm.text == _new.text)
              const Padding(
                padding: EdgeInsets.only(left: 2, bottom: 14),

                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 16,
                      color: Color(0xFF2E7D32),
                    ),

                    SizedBox(width: 6),

                    Expanded(
                      child: Text(
                        'Passwords match.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // SERVER ERROR
            _serverErrorMessage(),

            // UPDATE PASSWORD BUTTON
            SizedBox(
              width: double.infinity,
              height: 48,

              child: ElevatedButton(
                onPressed: _saving ? null : _changePassword,

                style: ElevatedButton.styleFrom(
                  backgroundColor: kCoral,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: kCoral.withValues(alpha: 0.6),
                  disabledForegroundColor: Colors.white,
                  elevation: 0,

                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),

                child: _saving
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,

                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,

                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),

                          SizedBox(width: 10),

                          Text('Updating password...'),
                        ],
                      )
                    : const Text(
                        'Update Password',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// SHARED TEXT PAGE SECTION
// =====================================================

class _Section {
  final String heading;
  final String body;

  const _Section(this.heading, this.body);
}

// =====================================================
// SHARED TEXT PAGE
// =====================================================

class _TextPage extends StatelessWidget {
  final String title;
  final List<_Section> sections;

  const _TextPage({required this.title, required this.sections});

  @override
  Widget build(BuildContext context) {
    return _PageShell(
      title: title,

      child: _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            for (final s in sections) ...[
              Text(
                s.heading,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.black,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                s.body,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: Colors.black87,
                ),
              ),

              const SizedBox(height: 16),
            ],
          ],
        ),
      ),
    );
  }
}

// =====================================================
// TERMS AND CONDITIONS
// =====================================================

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _TextPage(
      title: 'Terms and Conditions',

      sections: [
        _Section(
          '1. About Hug',
          'Hug is a mobile app of the PUP Office of '
              'Counseling and Psychological Services (OCPS). '
              'It helps students check in with their mood, '
              'take wellness screenings, and reach the OCPS.',
        ),

        _Section(
          '2. Not a replacement for professional care',
          'Hug does not give a medical diagnosis. '
              'The mood check-ins, screenings and chatbot '
              'are only for support and guidance. If you '
              'are in danger or in crisis, contact the OCPS '
              'or your local emergency services right away.',
        ),

        _Section(
          '3. Your account',
          'You are responsible for keeping your password '
              'private and for all activity under your '
              'account. Please give true and complete '
              'information when you sign up.',
        ),

        _Section(
          '4. Proper use',
          'Use Hug only for its purpose. Do not try to '
              'break into the app, use another student\'s '
              'account, or submit false information.',
        ),

        _Section(
          '5. Changes',
          'These terms may be updated. Continuing to use '
              'Hug after an update means you accept the '
              'new terms.',
        ),

        _Section('6. Contact', 'For questions, email guidance@pup.edu.ph.'),
      ],
    );
  }
}

// =====================================================
// PRIVACY POLICY
// =====================================================

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _TextPage(
      title: 'Privacy Policy',

      sections: [
        _Section(
          'What we collect',
          'Your name, student number, email, optional '
              'profile photo, your mood check-ins and '
              'notes, and your screening answers.',
        ),

        _Section(
          'Why we collect it',
          'To show your mood insights, support your '
              'wellness screenings, and let the OCPS '
              'give you proper help when needed.',
        ),

        _Section(
          'Who can see it',
          'Your information is kept confidential and is '
              'accessed only by authorized OCPS staff '
              'for counseling and support. It is not '
              'sold or shared for advertising.',
        ),

        _Section(
          'Data Privacy Act',
          'We handle your personal information in line '
              'with the Data Privacy Act of 2012 '
              '(Republic Act No. 10173).',
        ),

        _Section(
          'Your rights',
          'You may ask to see, correct, or delete your '
              'information. Send your request to '
              'guidance@pup.edu.ph.',
        ),

        _Section(
          'Security',
          'Your data is stored with a secure cloud '
              'service and protected by your login. '
              'Keep your password private.',
        ),
      ],
    );
  }
}
