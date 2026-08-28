import 'dart:io' show Platform;

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/gmail/v1.dart';

import '../config/oauth_config.dart';
import 'auth_service.dart';
import 'gmail_email_source.dart';
import 'locator.dart';

/// Real Gmail sign-in on top of google_sign_in v7.
///
/// v7 splits the flow in two: *authentication* says who the user is, and
/// *authorization* hands out the OAuth token for a scope. Both halves happen
/// inside [signIn] so the scope request rides the same user gesture that
/// started sign-in, and the resulting API client is published to
/// [Services.gmailSource].
class GmailAuthService implements AuthService {
  /// google_sign_in v7 demands exactly one `initialize` per app lifetime, so
  /// the future is memoized. A failed initialize clears it again, otherwise a
  /// single hiccup would poison every later attempt.
  static Future<void>? _initialization;

  static const List<String> _scopes = <String>[GmailApi.gmailReadonlyScope];

  AuthState _state = AuthState.signedOut;

  @override
  Future<AuthState> currentState() async => _state;

  @override
  Future<AuthState> signIn() async {
    if (kIsWeb || !Platform.isAndroid) {
      throw AuthUnavailable(
        'Gmail sign-in works in the Android app. Use the sample inbox here.',
      );
    }
    final String? serverClientId = kServerClientId;
    if (serverClientId == null) {
      throw AuthUnavailable(
        "Gmail OAuth isn't configured yet — follow SETUP_GMAIL.md, then "
        'paste your Web client ID into lib/config/oauth_config.dart.',
      );
    }
    await _ensureInitialized(serverClientId);

    GoogleSignInAccount? account;
    // v7 returns a *nullable Future* here: a null future means the platform
    // has no silent path at all, which is not the same as "no account".
    final Future<GoogleSignInAccount?>? attempt = GoogleSignIn.instance
        .attemptLightweightAuthentication();
    if (attempt != null) {
      account = await attempt;
    }
    if (account == null) {
      try {
        account = await GoogleSignIn.instance.authenticate();
      } on GoogleSignInException catch (error) {
        throw AuthUnavailable(_describe(error));
      }
    }

    final GoogleSignInClientAuthorization authorization;
    try {
      authorization = await account.authorizationClient.authorizeScopes(
        _scopes,
      );
    } on GoogleSignInException catch (error) {
      throw AuthUnavailable(_describe(error));
    }

    // Synchronous, and the scopes must match the ones just authorized.
    final client = authorization.authClient(scopes: _scopes);
    Services.gmailSource = GmailEmailSource(GmailApi(client));

    _state = AuthState(
      signedIn: true,
      email: account.email,
      displayName: account.displayName,
    );
    return _state;
  }

  @override
  Future<void> signOut() async {
    await GoogleSignIn.instance.signOut();
    Services.gmailSource = null;
    _state = AuthState.signedOut;
  }

  Future<void> _ensureInitialized(String serverClientId) async {
    final Future<void> pending =
        _initialization ??= GoogleSignIn.instance.initialize(
          serverClientId: serverClientId,
        );
    try {
      await pending;
    } catch (_) {
      if (identical(_initialization, pending)) {
        _initialization = null;
      }
      rethrow;
    }
  }

  String _describe(GoogleSignInException error) {
    if (error.code == GoogleSignInExceptionCode.canceled) {
      return 'Sign-in was canceled.';
    }
    final String? description = error.description;
    if (description != null && description.trim().isNotEmpty) {
      return 'Gmail sign-in failed: ${description.trim()}';
    }
    return 'Gmail sign-in failed (${error.code.name}).';
  }
}
