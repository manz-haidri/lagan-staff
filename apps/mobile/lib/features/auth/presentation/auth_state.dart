import '../models/user_profile.dart';

enum AuthStatus {
  initial,
  loading,
  otpSent,
  authenticated,
  unauthenticated,
  error,
}

class AuthUiState {
  final AuthStatus status;
  final String? errorMessage;
  final String? phone;
  final String? verificationId;
  final String? otpChallengeToken;
  final int resendCooldownSeconds;
  final UserProfile? userProfile;

  const AuthUiState({
    this.status = AuthStatus.initial,
    this.errorMessage,
    this.phone,
    this.verificationId,
    this.otpChallengeToken,
    this.resendCooldownSeconds = 0,
    this.userProfile,
  });

  bool get canResendOtp => resendCooldownSeconds <= 0;
  bool get isAuthenticated => status == AuthStatus.authenticated && userProfile != null;
  bool get hasAssignedRole => userProfile?.primaryRole != null;

  AuthUiState copyWith({
    AuthStatus? status,
    String? errorMessage,
    String? phone,
    String? verificationId,
    String? otpChallengeToken,
    int? resendCooldownSeconds,
    UserProfile? userProfile,
    bool clearError = false,
    bool clearChallenge = false,
  }) {
    return AuthUiState(
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      phone: phone ?? this.phone,
      verificationId: clearChallenge ? null : (verificationId ?? this.verificationId),
      otpChallengeToken:
          clearChallenge ? null : (otpChallengeToken ?? this.otpChallengeToken),
      resendCooldownSeconds: resendCooldownSeconds ?? this.resendCooldownSeconds,
      userProfile: userProfile ?? this.userProfile,
    );
  }
}
