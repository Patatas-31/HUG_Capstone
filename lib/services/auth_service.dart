// Hug - Authentication Service

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'background_trigger.dart';
import 'check_in_reminder_service.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<bool> signInWithEmail({
    required String email,
    required String password,
    required String studentNumber,
  }) async {
    await signOut();

    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final user = response.user;

      if (user == null || response.session == null) {
        return false;
      }

      final profile = await _supabase
          .from('student_profiles')
          .select('student_number')
          .eq('id', user.id)
          .maybeSingle();

      final storedStudentNumber =
          profile?['student_number'] as String?;

      if (storedStudentNumber == null ||
          storedStudentNumber.toUpperCase() !=
              studentNumber.trim().toUpperCase()) {
        await signOut();
        return false;
      }

      return true;
    } catch (error) {
      await signOut();
      rethrow;
    }
  }

  Future<void> signOut() async {
    final studentId = _supabase.auth.currentUser?.id;

    // Clear pending Daily Check-in navigation.
    HugBackground.clearDailyCheckInRequest();

    try {
      // Cancel the reminder and clear its saved record.
      await CheckInReminderService.clearOnLogout(studentId);
    } catch (error) {
      debugPrint('HUG reminder cleanup failed: $error');
    }

    // Continue logout even if notification cleanup fails.
    await _supabase.auth.signOut();

    // Clear any reminder request received during logout.
    HugBackground.clearDailyCheckInRequest();

    try {
      await CheckInReminderService.clearOnLogout(studentId);
    } catch (error) {
      debugPrint('HUG final reminder cleanup failed: $error');
    }
  }

  bool get isLoggedIn =>
      _supabase.auth.currentSession != null;
}