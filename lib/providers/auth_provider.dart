import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? _user;
  bool _isLoading = false;
  String? _error;

  User?   get user      => _user;
  bool    get isLoading => _isLoading;
  String? get error     => _error;
  bool    get isLoggedIn => _user != null;
  String  get userId    => _user?.uid ?? '';

  AuthProvider() {
    // Listen to auth state changes
    _auth.authStateChanges().listen((user) {
      _user = user;
      notifyListeners();
    });
  }

  // ── Register ────────────────────────────────────────────────────────
  Future<bool> register({
    required String email,
    required String password,
    required String name,
  }) async {
    _isLoading = true;
    _error     = null;
    notifyListeners();

    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email:    email,
        password: password,
      );

      // Update display name
      await cred.user?.updateDisplayName(name);

      // Save user to Firestore
      await _db.collection('users').doc(cred.user?.uid).set({
        'email':      email,
        'name':       name,
        'role':       'user',
        'created_at': DateTime.now().toIso8601String(),
      });

      _user      = cred.user;
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _error     = _getErrorMessage(e.code);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // ── Login ────────────────────────────────────────────────────────────
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _error     = null;
    notifyListeners();

    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email:    email,
        password: password,
      );
      _user      = cred.user;
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _error     = _getErrorMessage(e.code);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // ── Logout ───────────────────────────────────────────────────────────
  Future<void> logout() async {
    await _auth.signOut();
    _user = null;
    notifyListeners();
  }

  // ── Error messages ───────────────────────────────────────────────────
  String _getErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':       return 'No account found with this email';
      case 'wrong-password':       return 'Incorrect password';
      case 'email-already-in-use': return 'Email already registered';
      case 'weak-password':        return 'Password is too weak';
      case 'invalid-email':        return 'Invalid email address';
      default:                     return 'Something went wrong. Please try again';
    }
  }
}