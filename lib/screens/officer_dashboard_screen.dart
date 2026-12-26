import 'package:flutter/material.dart';
import '../models/complaint_model.dart';
import '../services/complaint_service.dart';
import 'submit_resolution_screen.dart';

class OfficerDashboardScreen extends StatelessWidget {
  final String officerId;
  final String officerName;

  const OfficerDashboardScreen({
    super.key,
    required this.officerId,
    required this.officerName,
  });

  @override
  Widget build(BuildContext context) {
    final complaintService = ComplaintService();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text('Officer: $officerName'),
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: StreamBuilder<List<Complaint>>(
        stream: complaintService.getOfficerComplaints(officerId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final tasks = snapshot.data ?? [];
          if (tasks.isEmpty) {
            return const Center(
              child: Text('No complaints assigned to you yet.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: tasks.length,
            itemBuilder: (context, index) {
              final task = tasks[index];
              final isResolved = task.status.toLowerCase() == 'resolved';
              final isPendingReview =
                  task.status.toLowerCase() == 'pending admin verification';

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 2,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(14),
                  leading: CircleAvatar(
                    backgroundColor: isResolved
                        ? Colors.green.shade100
                        : isPendingReview
                            ? Colors.orange.shade100
                            : Colors.blue.shade100,
                    child: Icon(
                      isResolved
                          ? Icons.verified
                          : isPendingReview
                              ? Icons.hourglass_top
                              : Icons.assignment,
                      color: isResolved
                          ? Colors.green.shade800
                          : isPendingReview
                              ? Colors.orange.shade800
                              : const Color(0xFF1565C0),
                    ),
                  ),
                  title: Text(
                    task.title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('${task.category} • Status: ${task.status}'),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    if (isResolved) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('This task is already verified and resolved.'),
                        ),
                      );
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SubmitResolutionScreen(
                          complaint: task,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
