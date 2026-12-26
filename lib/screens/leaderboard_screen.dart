import 'package:flutter/material.dart';
import '../models/leaderboard_model.dart';
import '../services/complaint_service.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  final ComplaintService _complaintService = ComplaintService();
  String _selectedRole = 'citizen';

  Color _rankColor(int rank) {
    if (rank == 1) return Colors.amber.shade600;
    if (rank == 2) return Colors.blueGrey.shade400;
    if (rank == 3) return Colors.brown.shade400;
    return const Color(0xFF1565C0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Top Leaderboard'),
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'citizen', label: Text('Citizens')),
                ButtonSegment(value: 'officer', label: Text('Officers')),
                ButtonSegment(value: 'admin', label: Text('Admins')),
              ],
              selected: {_selectedRole},
              onSelectionChanged: (val) {
                setState(() => _selectedRole = val.first);
              },
            ),
          ),
          Expanded(
            child: StreamBuilder<List>(
              stream: _complaintService.streamLeaderboard(_selectedRole),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                final rawUsers = snapshot.data ?? [];
                if (rawUsers.isEmpty) {
                  return Center(
                    child: Text('No $_selectedRole rankings yet.'),
                  );
                }

                final entries = List.generate(
                  rawUsers.length,
                  (i) => LeaderboardModel.fromMap(
                    rawUsers[i],
                    userId: (rawUsers[i]['id'] ?? '').toString(),
                    rank: i + 1,
                  ),
                );

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: _rankColor(entry.rank),
                          foregroundColor: Colors.white,
                          child: Text(
                            '#${entry.rank}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        title: Text(
                          entry.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '${entry.badge} • Resolved: ${entry.resolvedCount} • Respect: ${entry.appreciations}',
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 12.5,
                          ),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${entry.score}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                                color: Color(0xFF1565C0),
                              ),
                            ),
                            const Text(
                              'pts',
                              style: TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
