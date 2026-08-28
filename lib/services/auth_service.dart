class AuthState {
  final bool signedIn;
  final String? email;
  final String? displayName;
  const AuthState({required this.signedIn, this.email, this.displayName});
  static const signedOut = AuthState(signedIn: false);
}

/// Thrown when Gmail sign-in cannot proceed on this platform/build.
/// UI shows [message] directly to the user.
class AuthUnavailable implements Exception {
  final String message;
  AuthUnavailable(this.message);
  @override
  String toString() => message;
}

abstract class AuthService {
  Future<AuthState> currentState();
  Future<AuthState> signIn(); // throws AuthUnavailable with a friendly message on failure
  Future<void> signOut();
}
