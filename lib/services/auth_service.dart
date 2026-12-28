import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService extends ChangeNotifier {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  late final StreamSubscription<User?> _subscription;
  User? _user;
  String _role = 'citizen';
  bool _loading = true;
  bool _busy = false;
  String? _error;
  int _generation = 0;
  User? get user => _user;
  String get role => _role;
  bool get isLoading => _loading || _busy;
  String? get error => _error;
  bool get isAdminSession => _role == 'admin';
  bool get isOfficerSession => _role == 'officer';
  bool get userHasAdminPrivileges => isAdminSession;
  bool get userHasOfficerPrivileges => isOfficerSession;

  AuthService() { _subscription = _auth.authStateChanges().listen((u) {
    if (!_busy) _load(u);
  }); }
  Future<void> _load(User? u) async {
    final generation = ++_generation;
    _loading = true; _error = null; _user = u; _role = 'citizen';
    notifyListeners();
    try {
      if (u != null) {
        final ref = _db.collection('users').doc(u.uid);
        final role = await _db.runTransaction<String>((tx) async {
          final doc = await tx.get(ref);
          if (!doc.exists) {
            final fallback = u.email?.split('@').first ?? 'Citizen';
            final name = u.displayName?.trim().isNotEmpty == true ? u.displayName!.trim() : fallback;
            tx.set(ref, {'name': name.length > 80 ? name.substring(0, 80) : name,
              'email': u.email ?? '', 'role': 'citizen', 'points': 0,
              'resolved_count': 0, 'appreciations': 0, 'isActive': true,
              'createdAt': FieldValue.serverTimestamp()});
            return 'citizen';
          }
          final data = doc.data()!;
          if (data['isActive'] == false) throw Exception('This account has been disabled.');
          final value = data['role'];
          if (!['citizen','admin','officer'].contains(value)) throw Exception('Account role is invalid.');
          return value as String;
        });
        if (generation == _generation) _role = role;
      }
    } catch (e) {
      if (generation == _generation) _error = e.toString();
    } finally {
      if (generation == _generation) { _loading = false; notifyListeners(); }
    }
  }
  Future<void> retry() => _load(_auth.currentUser);
  Future<void> signIn(String email, String password) async {
    _busy = true; ++_generation; notifyListeners();
    try {
      final result = await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      await _load(result.user);
    } finally { _busy = false; notifyListeners(); }
  }
  Future<void> signUp(String email, String password, String name) async {
    _busy = true; ++_generation; notifyListeners();
    try {
      final result = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      await result.user!.updateDisplayName(name.trim());
      await _load(_auth.currentUser);
    } finally { _busy = false; notifyListeners(); }
  }
  Future<void> signOut() async { await _auth.signOut(); await _load(null); }
  Future<void> updateDisplayName(String name) async {
    await _db.collection('users').doc(_auth.currentUser!.uid).update({'name': name.trim()});
    await _auth.currentUser!.updateDisplayName(name.trim());
    _user = _auth.currentUser; notifyListeners();
  }
  @override void dispose() { _subscription.cancel(); super.dispose(); }
}
