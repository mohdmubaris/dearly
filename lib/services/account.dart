import 'package:uuid/uuid.dart';

import '../core/config.dart';
import '../core/secure.dart';
import '../data/demo.dart';
import '../data/store.dart';
import 'cloud.dart';
import 'media.dart';
import 'push.dart';
import 'social.dart';

class Account {
  Account(this.store, this.cloud, this.media);

  final Store store;
  final Cloud cloud;
  final Media media;

  static const verify = 'verify';
  static const cancelled = Social.cancelled;

  bool get cloudMode => AppConfig.cloud;

  Map<String, dynamic> get _accounts => Map<String, dynamic>.from(store.device('accounts') as Map? ?? const {});

  static String _key(String email) => email.trim().toLowerCase();

  static bool validEmail(String email) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());

  String get email {
    if (store.isDemo) return 'Demo';
    if (cloudMode && cloud.signedIn) return cloud.email;
    for (final entry in _accounts.entries) {
      if ((entry.value as Map)['id'] == store.me) return entry.key;
    }
    return '';
  }

  Future<String?> signIn(String email, String password) async {
    if (!validEmail(email)) return 'Enter a valid email';
    if (password.isEmpty) return 'Enter your password';
    if (cloudMode) {
      try {
        await cloud.signIn(email, password);
        return null;
      } catch (e) {
        return Cloud.friendly(e);
      }
    }
    final entry = _accounts[_key(email)];
    if (entry is! Map || hashSecret(password, entry['salt'] as String) != entry['hash']) {
      return 'Email or password is not right';
    }
    await store.useAccount(entry['id'] as String);
    return null;
  }

  Future<String?> signUp(String name, String email, String password) async {
    if (name.trim().isEmpty) return 'Enter your name';
    if (!validEmail(email)) return 'Enter a valid email';
    if (password.length < 8) return 'Use at least 8 characters';
    if (cloudMode) {
      try {
        return await cloud.signUp(name, email, password) ? null : verify;
      } catch (e) {
        return Cloud.friendly(e);
      }
    }
    final accounts = _accounts;
    if (accounts.containsKey(_key(email))) return 'That email already has an account here';
    final id = 'local-${const Uuid().v4()}';
    final salt = newSalt();
    accounts[_key(email)] = {'id': id, 'salt': salt, 'hash': hashSecret(password, salt)};
    store.setDevice('accounts', accounts);
    await store.useAccount(id);
    store.update(store.profile, {'name': name.trim()});
    return null;
  }

  Future<String?> socialSignIn(SocialProvider provider) async {
    try {
      return await Social.signIn(provider);
    } catch (e) {
      return Cloud.friendly(e);
    }
  }

  Future<String?> confirm(String email, String code) async {
    if (code.trim().length < 6) return 'Enter the 6-digit code';
    try {
      await cloud.verifySignup(email, code);
      return null;
    } catch (e) {
      return Cloud.friendly(e);
    }
  }

  Future<String?> resend(String email) async {
    try {
      await cloud.resendSignup(email);
      return null;
    } catch (e) {
      return Cloud.friendly(e);
    }
  }

  Future<String?> sendReset(String email) async {
    if (!validEmail(email)) return 'Enter a valid email';
    if (cloudMode) {
      try {
        await cloud.sendReset(email);
        return null;
      } catch (e) {
        return Cloud.friendly(e);
      }
    }
    return _accounts.containsKey(_key(email)) ? null : 'No account on this device uses that email';
  }

  Future<String?> finishReset(String email, String code, String password) async {
    if (password.length < 8) return 'Use at least 8 characters';
    if (cloudMode) {
      if (code.trim().length < 6) return 'Enter the 6-digit code';
      try {
        await cloud.finishReset(email, code, password);
        return null;
      } catch (e) {
        return Cloud.friendly(e);
      }
    }
    final accounts = _accounts;
    final entry = accounts[_key(email)];
    if (entry is! Map) return 'No account on this device uses that email';
    final salt = newSalt();
    accounts[_key(email)] = {'id': entry['id'], 'salt': salt, 'hash': hashSecret(password, salt)};
    store.setDevice('accounts', accounts);
    await store.useAccount(entry['id'] as String);
    return null;
  }

  Future<String?> changePassword(String current, String next) async {
    if (next.length < 8) return 'Use at least 8 characters';
    if (cloudMode) {
      try {
        await cloud.changePassword(next);
        return null;
      } catch (e) {
        return Cloud.friendly(e);
      }
    }
    final accounts = _accounts;
    final key = _key(email);
    final entry = accounts[key];
    if (entry is! Map || hashSecret(current, entry['salt'] as String) != entry['hash']) {
      return 'Current password is not right';
    }
    final salt = newSalt();
    accounts[key] = {'id': entry['id'], 'salt': salt, 'hash': hashSecret(next, salt)};
    store.setDevice('accounts', accounts);
    return null;
  }

  Future<void> startDemo() async {
    await store.useAccount('demo');
    if (store.account('seeded') != true) {
      seedDemo(store);
      store.setAccount('seeded', true, notify: false);
      store.setAccount('setup', true);
    }
  }

  Future<void> signOut() async {
    if (store.isDemo) {
      await store.wipeAccount('demo');
      return;
    }
    if (cloudMode && cloud.signedIn) {
      try {
        await Push.instance.forget();
      } catch (_) {}
      await cloud.signOut();
      return;
    }
    await store.closeAccount();
  }

  Future<String?> deleteAccount() async {
    if (store.isDemo) {
      await store.wipeAccount('demo');
      return null;
    }
    if (cloudMode && cloud.signedIn) {
      try {
        await cloud.deleteAccount();
        return null;
      } catch (e) {
        return Cloud.friendly(e);
      }
    }
    final id = store.me;
    final accounts = _accounts..removeWhere((_, value) => (value as Map)['id'] == id);
    store.setDevice('accounts', accounts);
    await store.wipeAccount(id);
    return null;
  }
}
