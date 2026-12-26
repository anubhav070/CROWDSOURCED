import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService with ChangeNotifier {
  static const List<String> _adminEmails = [
    'admin@gmail.com',
  ];

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  bool _isLoading = false;
  User? _user;
  String _role = 'citizen'; // 'citizen' | 'officer' | 'admin'
  bool _isAdminSession = false;
  bool _isOfficerSession = false;

  bool get isLoading => _isLoading;
  User? get user => _user;
  String get role => _role;
  bool get isAdminSession => _isAdminSession;
  bool get isOfficerSession => _isOfficerSession;

  AuthService() {
    _auth.authStateChanges().listen((User? user) async {
      _user = user;
      if (user == null) {
        _role = 'citizen';
        _isAdminSession = false;
        _isOfficerSession = false;
        notifyListeners();
        return;
      }
      await _loadUserRole(user);
      notifyListeners();
    });
  }

  Future<void> _loadUserRole(User user) async {
    try {
      final doc = await _db.collection('users').doc(user.uid).get();
      if (doc.exists) {
        _role = (doc.data()?['role'] ?? 'citizen').toString().toLowerCase();
      } else {
        final email = user.email?.toLowerCase() ?? '';
        _role = _adminEmails.contains(email) ? 'admin' : 'citizen';
        await _db.collection('users').doc(user.uid).set({
          'name': user.displayName ?? email.split('@').first,
          'email': user.email ?? '',
          'role': _role,
          'points': 0,
          'badge': _role == 'admin' ? 'Coordinator' : 'Civic Starter',
          'valid_reports': 0,
          'resolved_count': 0,
          'verified_proofs': 0,
          'samman_posted': 0,
          'appreciations': 0,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      _isAdminSession = _role == 'admin';
      _isOfficerSession = _role == 'officer';
    } catch (_) {
      final email = user.email?.toLowerCase() ?? '';
      _isAdminSession = _adminEmails.contains(email);
      _role = _isAdminSession ? 'admin' : 'citizen';
    }
  }

  Future<void> signUpWithEmailAndPassword(
      String email, String password, String name) async {
    try {
      _isLoading = true;
      notifyListeners();

      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      await result.user!.updateDisplayName(name.trim());

      await _db.collection('users').doc(result.user!.uid).set({
        'name': name.trim(),
        'email': email.trim(),
        'role': 'citizen',
        'points': 0,
        'badge': 'Civic Starter',
        'valid_reports': 0,
        'resolved_count': 0,
        'verified_proofs': 0,
        'samman_posted': 0,
        'appreciations': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });

      _role = 'citizen';
      _isAdminSession = false;
      _isOfficerSession = false;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  bool get userHasAdminPrivileges {
    if (_role == 'admin') return true;
    final email = _user?.email?.toLowerCase();
    if (email == null) return false;
    return _adminEmails.contains(email);
  }

  bool get userHasOfficerPrivileges => _role == 'officer';

  Future<void> signInWithEmailAndPassword(
      String email, String password) async {
    return _signIn(email: email, password: password, expectedRole: 'citizen');
  }

  Future<void> signInAdmin(String email, String password) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!_adminEmails.contains(normalizedEmail)) {
      // Allow login if Firestore role is 'admin'
      await _signIn(email: email, password: password, expectedRole: 'admin');
      if (_role != 'admin') {
        await signOut();
        throw Exception('You are not authorized to access the admin portal.');
      }
      return;
    }
    return _signIn(email: email, password: password, expectedRole: 'admin');
  }

  Future<void> signInOfficer(String email, String password) async {
    await _signIn(email: email, password: password, expectedRole: 'officer');
    if (_role != 'officer') {
      await signOut();
      throw Exception('You are not authorized to access the officer portal.');
    }
  }

  Future<void> _signIn({
    required String email,
    required String password,
    required String expectedRole,
  }) async {
    try {
      _isLoading = true;
      notifyListeners();

      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      if (cred.user != null) {
        await _loadUserRole(cred.user!);
      }

      if (expectedRole == 'admin') {
        _isAdminSession = true;
        _isOfficerSession = false;
      } else if (expectedRole == 'officer') {
        _isOfficerSession = _role == 'officer';
        _isAdminSession = false;
      } else {
        _isAdminSession = false;
        _isOfficerSession = false;
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    _role = 'citizen';
    _isAdminSession = false;
    _isOfficerSession = false;
    notifyListeners();
  }

  Future<void> updateDisplayName(String name) async {
    try {
      _isLoading = true;
      notifyListeners();

      await _auth.currentUser!.updateDisplayName(name.trim());
      await _db
          .collection('users')
          .doc(_auth.currentUser!.uid)
          .update({'name': name.trim()});

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> updateEmail(String email) async {
    throw Exception(
        'Email update requires re-authentication. Please sign out and sign in again.');
  }

  // Alias methods for compatibility
  Future<void> signInWithEmail(String email, String password) async {
    return signInWithEmailAndPassword(email, password);
  }

  Future<void> signUpWithEmail(
      String email, String password, String name) async {
    return signUpWithEmailAndPassword(email, password, name);
  }

  List<String> get adminEmails => List.unmodifiable(_adminEmails);
}
