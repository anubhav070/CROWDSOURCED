import 'package:flutter/material.dart';
import '../models/leaderboard_model.dart';

class LeaderboardTile extends StatelessWidget {
  final LeaderboardModel entry;

  const LeaderboardTile({super.key, required this.entry});

  Color _rankColor(int rank) {
    if (rank == 1) return Colors.amber.shade600;
    if (rank == 2) return Colors.blueGrey.shade400;
    if (rank == 3) return Colors.brown.shade400;
    return const Color(0xFF1565C0);
  }

  @override
  Widget build(BuildContext context) {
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
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),
        title: Text(
          entry.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${entry.badge} • Resolved: ${entry.resolvedCount} • Respect: ${entry.appreciations}',
          style: TextStyle(color: Colors.grey.shade700, fontSize: 12.5),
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
            const Text('pts', style: TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
