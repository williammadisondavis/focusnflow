import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthAccount {
  const AuthAccount({
    required this.uid,
    required this.email,
    required this.verified,
  });
  final String uid;
  final String email;
  final bool verified;
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
}

abstract class AuthRepository {
  Stream<AuthAccount?> get changes;
  Future<void> signIn(String email, String password);
  Future<void> register(String email, String password);
  Future<void> signInWithGoogle();
  Future<void> resetPassword(String email);
  Future<void> sendVerification();
  Future<void> refreshAccount();
  Future<void> signOut();
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth);
  final FirebaseAuth _auth;
  Future<void>? _googleInitialization;

  @override
  Stream<AuthAccount?> get changes => _auth.userChanges().map(
    (user) => user == null
        ? null
        : AuthAccount(
            uid: user.uid,
            email: user.email ?? '',
            verified: user.emailVerified,
          ),
  );

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(switch (error.code) {
        'network-request-failed' =>
          'Unable to connect. Check your internet and try again.',
        'invalid-email' => 'Enter a valid email address.',
        'weak-password' =>
          'Use a stronger password with at least 6 characters.',
        'email-already-in-use' =>
          'An account already uses this email. Sign in or reset your password.',
        'too-many-requests' =>
          'Too many attempts. Please wait before trying again.',
        'operation-not-allowed' =>
          'This sign-in method is not enabled in Firebase.',
        'user-disabled' => 'This account is disabled.',
        'requires-recent-login' =>
          'Sign out and sign in again before retrying.',
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'Unable to sign in. Check your email and password.',
        _ => 'The request failed. Please try again.',
      });
    } on GoogleSignInException catch (error) {
      throw AuthFailure(
        error.code == GoogleSignInExceptionCode.canceled
            ? 'Google sign in was canceled.'
            : 'Google sign in failed. Check the Android SHA fingerprints and Google configuration.',
      );
    }
  }

  @override
  Future<void> signIn(String email, String password) => _run(() async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  });

  @override
  Future<void> register(String email, String password) => _run(() async {
    await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _auth.currentUser!.sendEmailVerification();
  });

  @override
  Future<void> signInWithGoogle() => _run(() async {
    if (const bool.fromEnvironment('USE_FIREBASE_EMULATORS')) {
      throw const AuthFailure(
        'Local demo uses email sign in. Use the live app for Google sign in.',
      );
    }
    final google = GoogleSignIn.instance;
    await (_googleInitialization ??= google.initialize());
    final account = await google.authenticate();
    final token = account.authentication.idToken;
    if (token == null) {
      throw const AuthFailure(
        'Google did not return an identity token. Check the app configuration.',
      );
    }
    await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: token),
    );
  });

  @override
  Future<void> resetPassword(String email) => _run(() async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      // Keep the same response for addresses without an account.
      if (error.code != 'user-not-found') rethrow;
    }
  });

  @override
  Future<void> sendVerification() => _run(() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure('Sign in again to verify your email.');
    }
    await user.sendEmailVerification();
  });

  @override
  Future<void> refreshAccount() => _run(() async {
    await _auth.currentUser?.reload();
    await _auth.currentUser?.getIdToken(true);
  });

  @override
  Future<void> signOut() => _run(() async {
    await _auth.signOut();
    // Clear Google account selection when Google was initialized this session.
    if (_googleInitialization != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Firebase already signed out; Google cleanup must not restore access.
      }
    }
  });
}
