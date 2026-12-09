import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';

enum SocialProvider { apple, google }

class Social {
  Social._();

  static const cancelled = 'cancelled';
  static const callback = '${AppConfig.urlScheme}://login-callback';

  static String pendingName = '';
  static bool _googleReady = false;

  static bool get _ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  static bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get _mac => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  static bool available(SocialProvider provider) => AppConfig.cloud && (kIsWeb || _ios || _android || _mac) && AppConfig.socialSignIn.contains(provider.name);

  static bool get _googleNative => (_ios && AppConfig.googleIosClientId.isNotEmpty) || (_android && AppConfig.googleWebClientId.isNotEmpty);

  static SupabaseClient get _db => Supabase.instance.client;

  static Future<String?> signIn(SocialProvider provider) async {
    try {
      switch (provider) {
        case SocialProvider.apple:
          await _apple();
        case SocialProvider.google:
          await _google();
      }
      return null;
    } on SignInWithAppleAuthorizationException catch (e) {
      return e.code == AuthorizationErrorCode.canceled ? cancelled : 'Apple sign-in did not finish. Try again.';
    } on GoogleSignInException catch (e) {
      return e.code == GoogleSignInExceptionCode.canceled ? cancelled : 'Google sign-in did not finish. Try again.';
    }
  }

  static Future<void> signOut() async {
    if (!_googleReady) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  static Future<void> _apple() async {
    if (!_ios) {
      await _web(OAuthProvider.apple);
      return;
    }
    final raw = _db.auth.generateRawNonce();
    final credential = await SignInWithApple.getAppleIDCredential(
      scopes: const [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
      nonce: sha256.convert(utf8.encode(raw)).toString(),
    );
    final token = credential.identityToken;
    if (token == null) throw const AuthException('Apple did not send a sign-in token. Try again.');
    pendingName = [credential.givenName, credential.familyName].whereType<String>().join(' ').trim();
    await _db.auth.signInWithIdToken(provider: OAuthProvider.apple, idToken: token, nonce: raw);
  }

  static Future<void> _google() async {
    if (!_googleNative) {
      await _web(OAuthProvider.google);
      return;
    }
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(
        clientId: _ios ? AppConfig.googleIosClientId : null,
        serverClientId: AppConfig.googleWebClientId.isEmpty ? null : AppConfig.googleWebClientId,
      );
      _googleReady = true;
    }
    final account = await google.authenticate();
    final token = account.authentication.idToken;
    if (token == null) throw const AuthException('Google did not send a sign-in token. Try again.');
    await _db.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: token);
  }

  static Future<void> _web(OAuthProvider provider) async {
    final back = kIsWeb ? '${Uri.base.origin}${Uri.base.path}' : callback;
    await _db.auth.signInWithOAuth(provider, redirectTo: back);
  }
}
