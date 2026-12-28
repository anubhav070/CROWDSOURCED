import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/complaint_model.dart';
import 'api_service.dart';

class ComplaintService {
  final _db = FirebaseFirestore.instance;
  String get uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Map<String,dynamic>> get _ref => _db.collection('complaints');
  Stream<List<Complaint>> _list(Query<Map<String,dynamic>> query) => query.snapshots().map((snap) {
    final list = snap.docs.map((doc) => Complaint.fromMap(doc.id, doc.data())).toList();
    list.sort((a,b) => b.createdAt.compareTo(a.createdAt)); return list;
  });
  Stream<List<Complaint>> getUserComplaints() => _list(_ref.where('userId',isEqualTo:uid));
  Stream<List<Complaint>> getAllComplaints() => _list(_ref);
  Stream<List<Complaint>> getOfficerComplaints([String? officerId]) => _list(_ref.where('assignedOfficerId',isEqualTo:uid));
  Stream<Complaint?> watch(String id) => _ref.doc(id).snapshots().map((s) => s.exists ? Complaint.fromMap(s.id,s.data()!) : null);
  Stream<QuerySnapshot<Map<String,dynamic>>> officers() =>
    _db.collection('users').where('role',isEqualTo:'officer').snapshots();
  Stream<DocumentSnapshot<Map<String,dynamic>>> profile() => _db.collection('users').doc(uid).snapshots();
  Stream<QuerySnapshot<Map<String,dynamic>>> notifications() =>
    _db.collection('users').doc(uid).collection('notifications').orderBy('createdAt', descending:true).limit(100).snapshots();
  Future<void> markRead(String id) => _db.collection('users').doc(uid).collection('notifications').doc(id).update({'read':true});
  Future<dynamic> action(String id, String action, Map<String,dynamic> body) => ApiService.post('/complaints/$id/$action',body);
}
