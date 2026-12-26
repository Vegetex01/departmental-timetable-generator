import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Administrator sign-in through Firebase Authentication. Passwords are
/// checked on Google's servers (with their own rate limiting); the app never
/// stores them. The administrator account is created by hand in the Firebase
/// console, so there is no sign-up in the app.
class AuthService extends ChangeNotifier {
  AuthService() {
    _sub = FirebaseAuth.instance.authStateChanges().listen((u) {
      _user = u;
      _ready = true;
      notifyListeners();
    });
  }

  static const int minPasswordLength = 8;

  StreamSubscription<User?>? _sub;
  User? _user;
  bool _ready = false;

  /// False until Firebase has reported whether someone is already signed in.
  bool get ready => _ready;
  bool get loggedIn => _user != null;
  String get username => _user?.email ?? '';

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  static String _message(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Wrong email or password.';
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Wait a few minutes and try again.';
      case 'network-request-failed':
        return 'No internet connection.';
      case 'weak-password':
        return 'That password is too weak.';
      case 'requires-recent-login':
        return 'Please sign out, sign in again, then retry.';
      default:
        return e.message ?? 'Something went wrong (${e.code}).';
    }
  }

  /// Returns null on success, otherwise a message to show.
  Future<String?> login(String email, String password) async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: email.trim(), password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return _message(e);
    } catch (_) {
      return 'Could not sign in. Check your connection and try again.';
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
      return null;
    } on FirebaseAuthException catch (e) {
      return _message(e);
    } catch (_) {
      return 'Could not send the email. Check your connection and try again.';
    }
  }

  Future<void> logout() => FirebaseAuth.instance.signOut();

  static String? checkNewPassword(String password) =>
      password.length < minPasswordLength ? 'Use at least $minPasswordLength characters' : null;

  Future<String?> changePassword(String current, String next) async {
    final user = _user;
    if (user == null || user.email == null) return 'You are not signed in.';
    final bad = checkNewPassword(next);
    if (bad != null) return bad;
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: current),
      );
      await user.updatePassword(next);
      return null;
    } on FirebaseAuthException catch (e) {
      return _message(e);
    } catch (_) {
      return 'Could not change the password. Try again.';
    }
  }
}
