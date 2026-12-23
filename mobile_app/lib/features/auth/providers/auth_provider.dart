// lib/features/auth/providers/auth_provider.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? _user;
  bool _isLoading = true;
  bool _isSetupComplete = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSubscription;

  User? get user => _user;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _user != null;
  bool get isSetupComplete => _isSetupComplete;
  String get displayName => _user?.displayName ?? _user?.email?.split('@').first ?? 'User';
  String get email => _user?.email ?? '';
  String? get photoUrl => _user?.photoURL;

  Map<String, dynamic>? _progress;
  Map<String, dynamic>? get progress => _progress;

  AuthProvider() {
    _auth.authStateChanges().listen(_onAuthChanged);
  }

  Future<void> _onAuthChanged(User? user) async {
    _user = user;
    _userDocSubscription?.cancel();
    if (user != null) {
      // 1. Load local cache immediately so UI resolves instantly without waiting for network
      await _loadLocalCache(user.uid);
      
      // 2. Setup real-time listener to keep data in sync with web app
      _userDocSubscription = _db.collection('users').doc(user.uid).snapshots().listen((doc) async {
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          _isSetupComplete = data['setupComplete'] == true || data['progress'] != null;
          _progress = data['progress'] as Map<String, dynamic>?;
          
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('setup_complete_${user.uid}', _isSetupComplete);
          if (_progress != null) {
            await prefs.setString('progress_${user.uid}', jsonEncode(_progress));
          } else {
            await prefs.remove('progress_${user.uid}');
          }
          notifyListeners();
        }
      }, onError: (err) {
        // Fallback to one-off manual query if stream fails
        _loadUserData(user.uid);
      });
    } else {
      _isSetupComplete = false;
      _progress = null;
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> _loadLocalCache(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isSetupComplete = prefs.getBool('setup_complete_$uid') ?? false;
      final cachedProgressStr = prefs.getString('progress_$uid');
      if (cachedProgressStr != null) {
        _progress = jsonDecode(cachedProgressStr) as Map<String, dynamic>?;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _loadUserData(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final doc = await _db.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        _isSetupComplete = data['setupComplete'] == true || data['progress'] != null;
        _progress = data['progress'] as Map<String, dynamic>?;
        
        await prefs.setBool('setup_complete_$uid', _isSetupComplete);
        if (_progress != null) {
          await prefs.setString('progress_$uid', jsonEncode(_progress));
        } else {
          await prefs.remove('progress_$uid');
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> updateProgress(Map<String, dynamic> newProgress) async {
    if (_user == null) return;
    
    _progress = {
      ...?_progress,
      ...newProgress,
    };
    notifyListeners();

    // Cache locally immediately
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('progress_${_user!.uid}', jsonEncode(_progress));
    } catch (_) {}

    // Mirror to Firestore in background
    try {
      await _db.collection('users').doc(_user!.uid).set({
        'progress': _progress,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  // ── Google Sign-In ────────────────────────────────────────────────────────
  Future<({bool success, String? error})> signInWithGoogle() async {
    try {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return (success: false, error: 'Sign-in cancelled');

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await _auth.signInWithCredential(credential);
      return (success: true, error: null);
    } on FirebaseAuthException catch (e) {
      return (success: false, error: _authError(e.code));
    } catch (e) {
      return (success: false, error: e.toString());
    }
  }

  // ── Email Sign-In ─────────────────────────────────────────────────────────
  Future<({bool success, String? error})> signInWithEmail(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      return (success: true, error: null);
    } on FirebaseAuthException catch (e) {
      return (success: false, error: _authError(e.code));
    }
  }

  // ── Register ──────────────────────────────────────────────────────────────
  Future<({bool success, String? error})> registerWithEmail(
      String email, String password, String name) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
          email: email, password: password);
      await cred.user?.updateDisplayName(name);
      await _db.collection('users').doc(cred.user!.uid).set({
        'name': name,
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
        'setupComplete': false,
      }, SetOptions(merge: true));
      return (success: true, error: null);
    } on FirebaseAuthException catch (e) {
      return (success: false, error: _authError(e.code));
    }
  }

  // ── Forgot Password ───────────────────────────────────────────────────────
  Future<({bool success, String? error})> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      return (success: true, error: null);
    } on FirebaseAuthException catch (e) {
      return (success: false, error: _authError(e.code));
    }
  }

  // ── Complete Setup ────────────────────────────────────────────────────────
  Future<void> completeSetup(Map<String, dynamic> data) async {
    if (_user == null) return;
    await _db.collection('users').doc(_user!.uid).set({
      ...data,
      'setupComplete': true,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('setup_complete_${_user!.uid}', true);
    _isSetupComplete = true;
    notifyListeners();
  }

  // ── Sign Out ──────────────────────────────────────────────────────────────
  Future<void> signOut() async {
    _userDocSubscription?.cancel();
    final prefs = await SharedPreferences.getInstance();
    if (_user != null) {
      await prefs.remove('setup_complete_${_user!.uid}');
      await prefs.remove('progress_${_user!.uid}');
    }
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  @override
  void dispose() {
    _userDocSubscription?.cancel();
    super.dispose();
  }

  // ── Error Messages ────────────────────────────────────────────────────────
  String _authError(String code) {
    switch (code) {
      case 'user-not-found': return 'No account found with this email.';
      case 'wrong-password': return 'Incorrect password. Please try again.';
      case 'email-already-in-use': return 'This email is already registered.';
      case 'weak-password': return 'Password must be at least 6 characters.';
      case 'invalid-email': return 'Please enter a valid email address.';
      case 'too-many-requests': return 'Too many attempts. Please try again later.';
      case 'network-request-failed': return 'No internet connection.';
      default: return 'Something went wrong. Please try again.';
    }
  }
}
