import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lagan_staff/features/auth/data/auth_repository.dart';
import 'package:lagan_staff/features/auth/models/user_profile.dart';
import 'package:lagan_staff/features/auth/presentation/auth_notifier.dart';
import 'package:lagan_staff/features/auth/presentation/auth_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeAuthRepository implements AuthRepository {
  SendOtpResult nextSendResult = const SendOtpResult(
    verificationId: 'ver-12345',
    challengeToken: 'signed-challenge.abc',
    timeoutSeconds: 45,
  );
  AuthException? sendError;
  AuthException? verifyError;
  String? lastVerifiedId;
  String? lastVerifiedChallenge;
  String? lastVerifiedOtp;

  @override
  User? get currentUser => null;

  @override
  Session? get currentSession => null;

  @override
  Stream<AuthState> get authStateChanges => const Stream.empty();

  @override
  Future<SendOtpResult> signInWithOtp(String e164Phone) async {
    if (sendError != null) throw sendError!;
    return nextSendResult;
  }

  @override
  Future<AuthResponse> verifyOtp({
    required String e164Phone,
    required String otpToken,
    required String verificationId,
    required String challengeToken,
  }) async {
    if (verifyError != null) throw verifyError!;
    lastVerifiedId = verificationId;
    lastVerifiedChallenge = challengeToken;
    lastVerifiedOtp = otpToken;
    return AuthResponse(
      user: User(
        id: 'user-uuid-1',
        appMetadata: const {},
        userMetadata: const {},
        aud: 'authenticated',
        createdAt: DateTime.now().toIso8601String(),
        phone: e164Phone,
      ),
    );
  }

  @override
  Future<UserProfile?> fetchUserProfileAndRole() async {
    return const UserProfile(
      id: 'user-uuid-1',
      phone: '+919876543210',
      fullName: 'Ramesh Yadav',
      primaryRole: AppUserRole.worker,
    );
  }

  @override
  Future<UserProfile> assignInitialRole({
    required String role,
    required String fullName,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  group('AuthUiState challenge lifecycle', () {
    test('copyWith stores and clears verification challenge', () {
      const initial = AuthUiState();
      final sent = initial.copyWith(
        status: AuthStatus.otpSent,
        phone: '+919876543210',
        verificationId: 'ver-99',
        otpChallengeToken: 'tok-99',
      );
      expect(sent.verificationId, 'ver-99');
      expect(sent.otpChallengeToken, 'tok-99');

      final cleared = sent.copyWith(
        status: AuthStatus.authenticated,
        clearChallenge: true,
      );
      expect(cleared.verificationId, isNull);
      expect(cleared.otpChallengeToken, isNull);
    });
  });

  group('AuthNotifier Message Central OTP flow', () {
    late _FakeAuthRepository fakeRepo;
    late ProviderContainer container;

    setUp(() async {
      fakeRepo = _FakeAuthRepository();
      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeRepo),
        ],
      );
      container.read(authNotifierProvider);
      await Future<void>.delayed(Duration.zero);
    });

    tearDown(() {
      container.dispose();
    });

    test('sendOtp stores verificationId and challengeToken', () async {
      final notifier = container.read(authNotifierProvider.notifier);
      final ok = await notifier.sendOtp('9876543210');

      expect(ok, isTrue);
      final state = container.read(authNotifierProvider);
      expect(state.status, AuthStatus.otpSent);
      expect(state.phone, '+919876543210');
      expect(state.verificationId, 'ver-12345');
      expect(state.otpChallengeToken, 'signed-challenge.abc');
      expect(state.resendCooldownSeconds, 45);
    });

    test('verifyOtp forwards challenge and clears it on success', () async {
      final notifier = container.read(authNotifierProvider.notifier);
      await notifier.sendOtp('9876543210');

      final ok = await notifier.verifyOtp('6543');
      expect(ok, isTrue);
      expect(fakeRepo.lastVerifiedId, 'ver-12345');
      expect(fakeRepo.lastVerifiedChallenge, 'signed-challenge.abc');
      expect(fakeRepo.lastVerifiedOtp, '6543');

      final state = container.read(authNotifierProvider);
      expect(state.status, AuthStatus.authenticated);
      expect(state.userProfile?.fullName, 'Ramesh Yadav');
      expect(state.verificationId, isNull);
      expect(state.otpChallengeToken, isNull);
    });

    test('verifyOtp rejects non-4-digit OTP before calling backend', () async {
      final notifier = container.read(authNotifierProvider.notifier);
      await notifier.sendOtp('9876543210');

      final ok = await notifier.verifyOtp('123456');
      expect(ok, isFalse);
      final state = container.read(authNotifierProvider);
      expect(state.status, AuthStatus.error);
      expect(state.errorMessage, contains('4-digit'));
    });

    test('verifyOtp rejects when challenge session is missing', () async {
      final notifier = container.read(authNotifierProvider.notifier);
      // Set phone without a challenge via copyWith isn't external, so sendOtp then fail?
      // Actually calling verifyOtp right after init tests missing phone/challenge;
      // let's also verify error when phone is set without challenge by failing sendOtp first.
      fakeRepo.sendError = const AuthException('Temporary failure');
      await notifier.sendOtp('9876543210');

      final ok = await notifier.verifyOtp('6543');
      expect(ok, isFalse);
      final state = container.read(authNotifierProvider);
      expect(state.status, AuthStatus.error);
      expect(state.errorMessage, contains('Resend'));
    });

    test('verifyOtp surfaces backend AuthException error message', () async {
      fakeRepo.verifyError = const AuthException('Invalid OTP. Please check and try again.');
      final notifier = container.read(authNotifierProvider.notifier);
      await notifier.sendOtp('9876543210');

      final ok = await notifier.verifyOtp('1111');
      expect(ok, isFalse);
      final state = container.read(authNotifierProvider);
      expect(state.status, AuthStatus.error);
      expect(state.errorMessage, 'Invalid OTP. Please check and try again.');
    });
  });
}
