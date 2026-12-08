import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(Supabase.instance.client);
});

class SendOtpResult {
  final String verificationId;
  final String challengeToken;
  final int timeoutSeconds;

  const SendOtpResult({
    required this.verificationId,
    required this.challengeToken,
    this.timeoutSeconds = 60,
  });
}

class AuthRepository {
  final SupabaseClient _supabase;

  AuthRepository(this._supabase);

  /// Current authenticated user identity
  User? get currentUser => _supabase.auth.currentUser;

  /// Current session
  Session? get currentSession => _supabase.auth.currentSession;

  /// Stream of Supabase Auth state changes
  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  String _extractFunctionError(FunctionException e, String fallback) {
    final details = e.details;
    if (details is Map && details['error'] != null) {
      return details['error'].toString();
    }
    if (details is String && details.trim().isNotEmpty) {
      return details;
    }
    return e.reasonPhrase?.isNotEmpty == true ? e.reasonPhrase! : fallback;
  }

  /// Sends a 4-digit SMS OTP via `send-sms-otp` (Message Central VerifyNow).
  Future<SendOtpResult> signInWithOtp(String e164Phone) async {
    try {
      final response = await _supabase.functions.invoke(
        'send-sms-otp',
        body: {'phone': e164Phone},
      );

      final data = response.data;
      if (data is Map) {
        final map = Map<String, dynamic>.from(data);
        if (map['success'] == true &&
            map['verificationId'] != null &&
            map['challengeToken'] != null) {
          return SendOtpResult(
            verificationId: map['verificationId'].toString(),
            challengeToken: map['challengeToken'].toString(),
            timeoutSeconds: (map['timeout'] as num?)?.toInt() ?? 60,
          );
        }
        throw AuthException(
          map['error']?.toString() ?? 'Unable to send SMS. Please try again.',
        );
      }

      throw const AuthException('Unexpected response while sending OTP.');
    } on FunctionException catch (e) {
      throw AuthException(_extractFunctionError(e, 'Unable to send SMS. Please try again.'));
    }
  }

  /// Verifies the 4-digit OTP via `verify-sms-otp` and signs in with the issued token hash.
  Future<AuthResponse> verifyOtp({
    required String e164Phone,
    required String otpToken,
    required String verificationId,
    required String challengeToken,
  }) async {
    try {
      final response = await _supabase.functions.invoke(
        'verify-sms-otp',
        body: {
          'phone': e164Phone,
          'otp': otpToken.trim(),
          'verificationId': verificationId,
          'challengeToken': challengeToken,
        },
      );

      final data = response.data;
      if (data is Map) {
        final map = Map<String, dynamic>.from(data);
        final tokenHash = map['token_hash']?.toString();
        if (map['success'] == true && tokenHash != null && tokenHash.isNotEmpty) {
          return await _supabase.auth.verifyOTP(
            tokenHash: tokenHash,
            type: OtpType.magiclink,
          );
        }
        throw AuthException(
          map['error']?.toString() ?? 'Invalid or expired OTP.',
        );
      }

      throw const AuthException('Unexpected response while verifying OTP.');
    } on FunctionException catch (e) {
      throw AuthException(_extractFunctionError(e, 'Invalid or expired OTP.'));
    }
  }

  /// Fetches the authenticated user's profile and primary role from PostgreSQL
  Future<UserProfile?> fetchUserProfileAndRole() async {
    final user = currentUser;
    if (user == null) return null;

    try {
      // 1. First attempt to call the secure RPC function
      final rawResponse = await _supabase.rpc('get_my_profile_and_role');
      if (rawResponse is Map) {
        final response = Map<String, dynamic>.from(rawResponse);
        if (response['has_profile'] == true && response['has_role'] == true) {
          return UserProfile(
            id: user.id,
            phone: response['phone']?.toString() ?? user.phone ?? '',
            fullName: response['full_name']?.toString(),
            primaryRole: AppUserRole.fromString(response['role']?.toString()),
          );
        }
      }

      // 2. Direct fallback query if RPC is not yet executed in database
      final profileData = await _supabase
          .from('profiles')
          .select('id, phone, full_name, avatar_url, created_at')
          .eq('id', user.id)
          .maybeSingle();

      final roleData = await _supabase
          .from('user_roles')
          .select('role')
          .eq('user_id', user.id)
          .eq('is_primary', true)
          .maybeSingle();

      if (profileData != null) {
        final roleStr = roleData != null ? roleData['role'] as String? : null;
        return UserProfile.fromJson(profileData, role: AppUserRole.fromString(roleStr));
      }

      return null;
    } catch (e) {
      debugPrint('[AuthRepository] fetchUserProfileAndRole error: $e');
      return null;
    }
  }

  /// Assigns initial user role (Worker or Owner) via secure database RPC
  Future<UserProfile> assignInitialRole({
    required String role,
    required String fullName,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw const AuthException('No active authentication session.');
    }

    try {
      // Call secure PostgreSQL RPC function
      final rawResult = await _supabase.rpc(
        'assign_initial_user_role',
        params: {
          'p_role': role.toLowerCase().trim(),
          'p_full_name': fullName.trim(),
        },
      );

      if (rawResult is Map) {
        final result = Map<String, dynamic>.from(rawResult);
        if (result['success'] == true) {
          return UserProfile(
            id: user.id,
            phone: result['phone']?.toString() ?? user.phone ?? '',
            fullName: result['full_name']?.toString() ?? fullName,
            primaryRole: AppUserRole.fromString(result['role']?.toString() ?? role),
          );
        }
      }
    } catch (e) {
      debugPrint('[AuthRepository] assignInitialRole RPC error: $e');
      // If role was already assigned in database, gracefully load the profile
      final existing = await fetchUserProfileAndRole();
      if (existing != null && existing.primaryRole != null) {
        return existing;
      }
      rethrow;
    }

    // Secondary check if profile already exists
    final existing = await fetchUserProfileAndRole();
    if (existing != null && existing.primaryRole != null) {
      return existing;
    }

    throw const AuthException('Failed to assign initial role.');
  }

  /// Signs the user out of the application and clears local tokens
  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }
}
