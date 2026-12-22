import 'package:firebase_auth/firebase_auth.dart';

class LifeSyncAuthUser {
  const LifeSyncAuthUser({
    required this.id,
    required this.email,
    this.displayName,
    this.lastSignIn,
  });

  final String id;
  final String email;
  final String? displayName;
  final DateTime? lastSignIn;

  factory LifeSyncAuthUser.fromFirebase(User user) {
    return LifeSyncAuthUser(
      id: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
      lastSignIn: user.metadata.lastSignInTime,
    );
  }
}

enum AuthErrorCode {
  notConfigured,
  authenticationRequired,
  invalidEmail,
  emailAlreadyInUse,
  weakPassword,
  wrongCredentials,
  userDisabled,
  tooManyRequests,
  network,
  operationNotAllowed,
  unknown,
}

class AuthException implements Exception {
  const AuthException(this.code);

  final AuthErrorCode code;

  String get userMessage => switch (code) {
        AuthErrorCode.notConfigured =>
          'Firebase Authentication is not configured yet.',
        AuthErrorCode.authenticationRequired =>
          'Sign in or create an account to manage your data.',
        AuthErrorCode.invalidEmail => 'Enter a valid email address.',
        AuthErrorCode.emailAlreadyInUse =>
          'An account already exists for this email.',
        AuthErrorCode.weakPassword =>
          'Choose a stronger password with at least 6 characters.',
        AuthErrorCode.wrongCredentials => 'Email or password is incorrect.',
        AuthErrorCode.userDisabled =>
          'This account has been disabled. Contact support.',
        AuthErrorCode.tooManyRequests =>
          'Too many attempts. Wait a little and try again.',
        AuthErrorCode.network =>
          'Could not connect. Check your internet connection and try again.',
        AuthErrorCode.operationNotAllowed =>
          'Email and password sign-in is not enabled for this project.',
        AuthErrorCode.unknown =>
          'Authentication could not be completed. Please try again.',
      };

  @override
  String toString() => userMessage;
}

abstract interface class AuthService {
  bool get isConfigured;

  Stream<LifeSyncAuthUser?> get authStateChanges;

  Future<LifeSyncAuthUser> signIn({
    required String email,
    required String password,
  });

  Future<LifeSyncAuthUser> createAccount({
    required String email,
    required String password,
    required String displayName,
  });

  Future<void> sendPasswordResetEmail({
    required String email,
  });

  Future<void> signOut();
}

class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? firebaseAuth})
      : _auth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  bool get isConfigured => true;

  LifeSyncAuthUser _mapUser(User user) {
    return LifeSyncAuthUser.fromFirebase(user);
  }

  @override
  Stream<LifeSyncAuthUser?> get authStateChanges {
    return _auth.authStateChanges().map(
          (user) => user == null ? null : _mapUser(user),
        );
  }

  AuthException _mapFirebaseError(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return const AuthException(AuthErrorCode.invalidEmail);

      case 'email-already-in-use':
        return const AuthException(AuthErrorCode.emailAlreadyInUse);

      case 'weak-password':
        return const AuthException(AuthErrorCode.weakPassword);

      case 'wrong-password':
      case 'invalid-credential':
      case 'user-not-found':
        return const AuthException(AuthErrorCode.wrongCredentials);

      case 'user-disabled':
        return const AuthException(AuthErrorCode.userDisabled);

      case 'too-many-requests':
        return const AuthException(AuthErrorCode.tooManyRequests);

      case 'network-request-failed':
        return const AuthException(AuthErrorCode.network);

      case 'operation-not-allowed':
        return const AuthException(AuthErrorCode.operationNotAllowed);

      default:
        return const AuthException(AuthErrorCode.unknown);
    }
  }

  @override
  Future<LifeSyncAuthUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw const AuthException(AuthErrorCode.unknown);
      }

      return _mapUser(user);
    } on FirebaseAuthException catch (error) {
      throw _mapFirebaseError(error);
    }
  }

  @override
  Future<LifeSyncAuthUser> createAccount({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw const AuthException(AuthErrorCode.unknown);
      }

      await user.updateDisplayName(displayName.trim());
      await user.reload();

      final updatedUser = _auth.currentUser;

      if (updatedUser == null) {
        throw const AuthException(AuthErrorCode.unknown);
      }

      return _mapUser(updatedUser);
    } on FirebaseAuthException catch (error) {
      throw _mapFirebaseError(error);
    }
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
  }) async {
    try {
      await _auth.sendPasswordResetEmail(
        email: email.trim(),
      );
    } on FirebaseAuthException catch (error) {
      throw _mapFirebaseError(error);
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
  }
}

class UnconfiguredFirebaseAuthService implements AuthService {
  const UnconfiguredFirebaseAuthService();

  @override
  bool get isConfigured => false;

  @override
  Stream<LifeSyncAuthUser?> get authStateChanges => Stream.value(null);

  @override
  Future<LifeSyncAuthUser> signIn({
    required String email,
    required String password,
  }) async {
    throw const AuthException(AuthErrorCode.notConfigured);
  }

  @override
  Future<LifeSyncAuthUser> createAccount({
    required String email,
    required String password,
    required String displayName,
  }) async {
    throw const AuthException(AuthErrorCode.notConfigured);
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
  }) async {
    throw const AuthException(AuthErrorCode.notConfigured);
  }

  @override
  Future<void> signOut() async {
    throw const AuthException(AuthErrorCode.notConfigured);
  }
}
