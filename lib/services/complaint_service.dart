import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/appreciation_model.dart';
import '../models/complaint_model.dart';
import 'api_service.dart';

class ComplaintService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference get _complaintsRef => _firestore.collection('complaints');
  CollectionReference get _usersRef => _firestore.collection('users');

  /// Haversine distance in kilometers
  double haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLon = (lon2 - lon1) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) *
            cos(lat2 * pi / 180) *
            sin(dLon / 2) *
            sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  /// 1. Create a new complaint (authenticated user) + AI Classify + 50m Duplicate Check
  Future<String> createComplaint(Complaint complaint) async {
    try {
      final data = Map<String, dynamic>.from(complaint.toMap());

      // Call FastAPI AI classifier (falls back gracefully if offline)
      String aiCategory = (data['category'] ?? 'General').toString();
      String department = 'Municipal Helpdesk';
      String priority = 'Medium';
      int priorityScore = 3;

      try {
        final desc = (data['description'] ?? data['title'] ?? '').toString();
        final ai = await ApiService.classifyComplaint(description: desc);
        aiCategory = ai['category'] ?? aiCategory;
        department = ai['department'] ?? department;
        priority = ai['priority'] ?? priority;
        priorityScore = (ai['priority_score'] ?? 3) as int;
      } catch (_) {}

      final lat = (data['latitude'] ?? data['lat'] as num?)?.toDouble();
      final lon = (data['longitude'] ?? data['lon'] as num?)?.toDouble();

      // 50m duplicate check against active complaints of same category
      // (Filtered in Dart instead of Firestore != query to avoid composite index error)
      if (lat != null && lon != null) {
        final activeSnap = await _complaintsRef
            .where('category', isEqualTo: aiCategory)
            .get();

        for (final doc in activeSnap.docs) {
          final existing = doc.data() as Map<String, dynamic>;
          final status = (existing['status'] ?? '').toString().toLowerCase();
          if (status == 'resolved') continue;

          final dLat =
              (existing['latitude'] ?? existing['lat'] as num?)?.toDouble();
          final dLon =
              (existing['longitude'] ?? existing['lon'] as num?)?.toDouble();
          if (dLat == null || dLon == null) continue;

          if (haversineKm(lat, lon, dLat, dLon) <= 0.05) {
            final newCount = ((existing['duplicateCount'] ?? 1) as int) + 1;
            await doc.reference.update({
              'duplicateCount': newCount,
              'priority': newCount >= 3 ? 'High' : priority,
              'priorityScore': ((existing['priorityScore'] ?? 3) as int) + 1,
              'updatedAt': DateTime.now().millisecondsSinceEpoch,
            });
            return doc.id;
          }
        }
      }

      // Enrich with AI, priority & community fields
      data['category'] = aiCategory;
      data['department'] = department;
      data['priority'] = priority;
      data['priorityScore'] = priorityScore;
      data['duplicateCount'] = data['duplicateCount'] ?? 1;
      data['appreciationCount'] = data['appreciationCount'] ?? 0;
      data['updatedAt'] = DateTime.now().millisecondsSinceEpoch;

      final docRef = _complaintsRef.doc();
      final batch = _firestore.batch();
      batch.set(docRef, data);

      final uid = complaint.userId ?? _auth.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        batch.set(
          _usersRef.doc(uid),
          {
            'valid_reports': FieldValue.increment(1),
            'points': FieldValue.increment(10),
          },
          SetOptions(merge: true),
        );
      }

      await batch.commit();
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to create complaint: $e');
    }
  }

  /// 2. Create an anonymous complaint (no authentication required)
  Future<String> createAnonymousComplaint(Complaint complaint) async {
    try {
      final anonymousComplaint = complaint.copyWith(
        isAnonymous: true,
        userId: null,
        userEmail: null,
        userName: null,
      );
      final data = Map<String, dynamic>.from(anonymousComplaint.toMap());
      data['duplicateCount'] = 1;
      data['appreciationCount'] = 0;
      data['updatedAt'] = DateTime.now().millisecondsSinceEpoch;

      final docRef = await _complaintsRef.add(data);
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to create anonymous complaint: $e');
    }
  }

  /// 3. Get all complaints for current user (existing signature preserved)
  Stream<List<Complaint>> getUserComplaints() {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value([]);
    }

    return _complaintsRef
        .where('userId', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) {
      final complaints = snapshot.docs
          .map((doc) =>
              Complaint.fromMap(doc.id, doc.data() as Map<String, dynamic>))
          .toList();

      complaints.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return complaints;
    });
  }

  /// 4. Get all complaints (admin view - existing signature preserved)
  Stream<List<Complaint>> getAllComplaints() {
    return _complaintsRef.snapshots().map((snapshot) {
      final complaints = snapshot.docs
          .map((doc) =>
              Complaint.fromMap(doc.id, doc.data() as Map<String, dynamic>))
          .toList();

      complaints.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return complaints;
    });
  }

  /// 5. Get tasks assigned to a specific officer (live stream)
  Stream<List<Complaint>> getOfficerComplaints(String officerId) {
    return _complaintsRef
        .where('assignedOfficerId', isEqualTo: officerId)
        .snapshots()
        .map((snapshot) {
      final complaints = snapshot.docs
          .map((doc) =>
              Complaint.fromMap(doc.id, doc.data() as Map<String, dynamic>))
          .toList();

      complaints.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return complaints;
    });
  }

  /// 6. Live 5 km Community Feed stream
  Stream<List> streamNearbyCommunity({
    required double userLat,
    required double userLon,
    double radiusKm = 5.0,
  }) {
    return _complaintsRef.snapshots().map((snapshot) {
      final List nearby = [];

      for (final doc in snapshot.docs) {
        final data =
            Map<String, dynamic>.from(doc.data() as Map<String, dynamic>);
        final lat = (data['latitude'] ?? data['lat'] as num?)?.toDouble();
        final lon = (data['longitude'] ?? data['lon'] as num?)?.toDouble();
        if (lat == null || lon == null) continue;

        final dist = haversineKm(userLat, userLon, lat, lon);
        if (dist <= radiusKm) {
          data['id'] = doc.id;
          data['distanceKm'] = double.parse(dist.toStringAsFixed(2));
          nearby.add(data);
        }
      }

      nearby.sort((a, b) =>
          (a['distanceKm'] as double).compareTo(b['distanceKm'] as double));
      return nearby;
    });
  }

  /// 7. Update complaint status (existing signature preserved)
  Future<void> updateComplaintStatus(
      String complaintId, String newStatus) async {
    try {
      await _complaintsRef.doc(complaintId).update({
        'status': newStatus,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e) {
      throw Exception('Failed to update complaint: $e');
    }
  }

  /// 8. Admin assigns complaint to Field Officer
  Future<void> assignOfficer({
    required String complaintId,
    required String officerId,
    required String officerName,
  }) async {
    await _complaintsRef.doc(complaintId).update({
      'assignedOfficerId': officerId,
      'assignedOfficerName': officerName,
      'status': 'Assigned',
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// 9. Officer submits After-Photo resolution for Admin review
  Future<void> submitResolution({
    required String complaintId,
    required String afterPhotoUrl,
    required String remarks,
  }) async {
    await _complaintsRef.doc(complaintId).update({
      'afterPhotoUrl': afterPhotoUrl,
      'officerRemarks': remarks.trim(),
      'status': 'Pending Admin Verification',
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// 10. Admin verifies work, publishes Samman & updates Citizen/Officer/Admin points
  Future<void> verifyAndHonor({
    required String complaintId,
    required String citizenId,
    required String officerId,
    required String adminId,
    required String sammanNote,
  }) async {
    final batch = _firestore.batch();
    final now = DateTime.now().millisecondsSinceEpoch;

    batch.update(_complaintsRef.doc(complaintId), {
      'status': 'Resolved',
      'sammanNote': sammanNote.trim(),
      'resolvedAt': now,
      'updatedAt': now,
    });

    if (citizenId.isNotEmpty) {
      batch.set(
        _usersRef.doc(citizenId),
        {
          'resolved_count': FieldValue.increment(1),
          'points': FieldValue.increment(20),
        },
        SetOptions(merge: true),
      );
    }

    if (officerId.isNotEmpty) {
      batch.set(
        _usersRef.doc(officerId),
        {
          'resolved_count': FieldValue.increment(1),
          'verified_proofs': FieldValue.increment(1),
          'points': FieldValue.increment(45),
        },
        SetOptions(merge: true),
      );
    }

    if (adminId.isNotEmpty) {
      batch.set(
        _usersRef.doc(adminId),
        {
          'resolved_count': FieldValue.increment(1),
          'samman_posted': FieldValue.increment(1),
          'points': FieldValue.increment(35),
        },
        SetOptions(merge: true),
      );
    }

    await batch.commit();
  }

  /// 11. Community Appreciate / Salute (+1 count, +2 citizen pts, +3 officer pts)
  Future<void> appreciateWork({
    required String complaintId,
    String? citizenId,
    String? officerId,
  }) async {
    final batch = _firestore.batch();

    batch.update(_complaintsRef.doc(complaintId), {
      'appreciationCount': FieldValue.increment(1),
    });

    if (citizenId != null && citizenId.isNotEmpty) {
      batch.set(
        _usersRef.doc(citizenId),
        {
          'appreciations': FieldValue.increment(1),
          'points': FieldValue.increment(2),
        },
        SetOptions(merge: true),
      );
    }

    if (officerId != null && officerId.isNotEmpty) {
      batch.set(
        _usersRef.doc(officerId),
        {
          'appreciations': FieldValue.increment(1),
          'points': FieldValue.increment(3),
        },
        SetOptions(merge: true),
      );
    }

    await batch.commit();
  }

  /// 12. Log an appreciation/samman entry inside complaints/{id}/appreciations
  Future<void> addAppreciationEntry({
    required String complaintId,
    required String fromUserId,
    required String fromUserName,
    String? note,
    String type = 'salute',
  }) async {
    final docRef = _complaintsRef
        .doc(complaintId)
        .collection('appreciations')
        .doc();

    final entry = AppreciationModel(
      id: docRef.id,
      complaintId: complaintId,
      fromUserId: fromUserId,
      fromUserName: fromUserName,
      note: note,
      type: type,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    await docRef.set(entry.toMap());
  }

  /// 13. Live Leaderboard stream (sorted in memory to avoid composite index error)
  Stream<List> streamLeaderboard(String role) {
    return _usersRef
        .where('role', isEqualTo: role)
        .snapshots()
        .map((snapshot) {
      final users = snapshot.docs.map((doc) {
        final d = Map<String, dynamic>.from(doc.data() as Map<String, dynamic>);
        d['id'] = doc.id;
        return d;
      }).toList();

      users.sort((a, b) =>
          ((b['points'] ?? 0) as int).compareTo((a['points'] ?? 0) as int));
      return users;
    });
  }

  /// 14. Delete a complaint (existing signature preserved)
  Future<void> deleteComplaint(String complaintId) async {
    try {
      await _complaintsRef.doc(complaintId).delete();
    } catch (e) {
      throw Exception('Failed to delete complaint: $e');
    }
  }
}
