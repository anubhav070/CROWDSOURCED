import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/complaint_service.dart';

class VerifyResolutionScreen extends StatefulWidget {
  final String complaintId;
  final String title;
  final String citizenName;
  final String officerName;
  final String areaName;

  const VerifyResolutionScreen({
    super.key,
    required this.complaintId,
    required this.title,
    required this.citizenName,
    required this.officerName,
    required this.areaName,
  });

  @override
  State<VerifyResolutionScreen> createState() => _VerifyResolutionScreenState();
}

class _VerifyResolutionScreenState extends State<VerifyResolutionScreen> {
  final ComplaintService _complaintService = ComplaintService();
  late final TextEditingController _sammanController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _sammanController = TextEditingController(
      text:
          'Heartfelt thanks to ${widget.citizenName} for helping improve ${widget.areaName}. Resolved with dedication by ${widget.officerName}.',
    );
  }

  @override
  void dispose() {
    _sammanController.dispose();
    super.dispose();
  }

  Future<void> _approveAndHonor(Map<String, dynamic> data) async {
    setState(() => _saving = true);
    try {
      final adminId = FirebaseAuth.instance.currentUser?.uid ?? '';
      final citizenId =
          (data['userId'] ?? data['citizenId'] ?? '').toString();
      final officerId = (data['assignedOfficerId'] ?? '').toString();

      await _complaintService.verifyAndHonor(
        complaintId: widget.complaintId,
        citizenId: citizenId,
        officerId: officerId,
        adminId: adminId,
        sammanNote: _sammanController.text.trim(),
      );

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.workspace_premium, color: Colors.amber, size: 28),
              SizedBox(width: 8),
              Text('Samman Published!'),
            ],
          ),
          content: Text(
            '${widget.title} is now marked Resolved. Points updated and the respectful appreciation card for ${widget.citizenName} is live on the 5 km Community Feed.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context, true);
              },
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to verify: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Verify & Honour Citizen'),
        backgroundColor: const Color(0xFF2E7D32),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance
            .collection('complaints')
            .doc(widget.complaintId)
            .get(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = (snapshot.data?.data() as Map<String, dynamic>?) ?? {};
          final beforeUrl = data['imageUrl']?.toString();
          final afterUrl = data['afterPhotoUrl']?.toString();
          final remarks = data['officerRemarks']?.toString();

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Before & After Proof',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _proofBox('BEFORE', beforeUrl, Colors.red.shade100,
                          Icons.report_problem),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _proofBox('AFTER', afterUrl, Colors.green.shade100,
                          Icons.verified),
                    ),
                  ],
                ),
                if (remarks != null && remarks.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Text('Officer Remarks: $remarks'),
                  ),
                ],
                const SizedBox(height: 20),
                const Text(
                  'Community Samman Card Preview',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1B5E20), Color(0xFF43A047)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.green.withValues(alpha: 0.25),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.workspace_premium,
                              color: Colors.amberAccent, size: 28),
                          SizedBox(width: 8),
                          Text(
                            'CIVIC SAMMAN',
                            style: TextStyle(
                              color: Colors.amberAccent,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ValueListenableBuilder(
                        valueListenable: _sammanController,
                        builder: (_, value, __) => Text(
                          value.text,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Edit Respectful Message',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _sammanController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _saving ? null : () => _approveAndHonor(data),
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.verified_user),
                    label: Text(
                      _saving ? 'Publishing...' : 'Approve & Honour Citizen',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _proofBox(String label, String? imageUrl, Color bg, IconData icon) {
    return Container(
      height: 130,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: (imageUrl != null && imageUrl.isNotEmpty)
          ? Stack(
              fit: StackFit.expand,
              children: [
                Image.network(imageUrl, fit: BoxFit.cover),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: double.infinity,
                    color: Colors.black54,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 36, color: Colors.black54),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
    );
  }
}
