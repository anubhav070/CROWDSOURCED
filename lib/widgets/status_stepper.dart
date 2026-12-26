import 'package:flutter/material.dart';

class StatusStepper extends StatelessWidget {
  final String currentStatus;

  const StatusStepper({super.key, required this.currentStatus});

  static const List<String> _stages = [
    'Submitted',
    'Under Review',
    'Assigned',
    'In Progress',
    'Resolved',
  ];

  int _getCurrentIndex() {
    switch (currentStatus.toLowerCase()) {
      case 'submitted':
      case 'pending':
        return 0;
      case 'under review':
        return 1;
      case 'assigned':
        return 2;
      case 'in progress':
      case 'pending admin verification':
        return 3;
      case 'resolved':
        return 4;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeIndex = _getCurrentIndex();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: List.generate(_stages.length, (index) {
          final isCompleted = index <= activeIndex;
          final isLast = index == _stages.length - 1;

          return Expanded(
            child: Row(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: isCompleted
                          ? const Color(0xFF1E88E5)
                          : Colors.grey.shade300,
                      child: isCompleted
                          ? const Icon(Icons.check, size: 15, color: Colors.white)
                          : Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: 56,
                      child: Text(
                        _stages[index],
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight:
                              isCompleted ? FontWeight.bold : FontWeight.normal,
                          color: isCompleted
                              ? const Color(0xFF1565C0)
                              : Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      height: 3,
                      margin: const EdgeInsets.only(bottom: 22),
                      color: index < activeIndex
                          ? const Color(0xFF1E88E5)
                          : Colors.grey.shade300,
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
