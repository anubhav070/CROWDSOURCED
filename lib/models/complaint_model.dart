import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class Complaint {
  final String id;
  final Map<String, dynamic> data;
  Complaint(this.id, this.data);
  factory Complaint.fromMap(String id, Map<String, dynamic> map) => Complaint(id, map);
  String get title => data['title']?.toString() ?? 'Untitled complaint';
  String get description => data['description']?.toString() ?? '';
  String get category => data['category']?.toString() ?? 'Other';
  String get status => data['status']?.toString() ?? 'Pending';
  String get location => data['location']?.toString() ?? '';
  String get officer => data['assignedOfficerName']?.toString() ?? '';
  String get reporter => data['userName']?.toString() ?? (data['isAnonymous'] == true ? 'Anonymous' : 'Citizen');
  String? get beforePath => data['imagePath'] as String?;
  String? get afterPath => data['afterPhotoPath'] as String?;
  String? get oldBeforeUrl => data['imageUrl'] as String?;
  double? get latitude => (data['latitude'] as num?)?.toDouble();
  double? get longitude => (data['longitude'] as num?)?.toDouble();
  bool get hasLocation => latitude != null && longitude != null;
  String get priority=>data['priority']?.toString()??'Medium';
  int get priorityScore=>(data['priorityScore'] as num?)?.toInt()??3;
  DateTime? get dueAt=>data['dueAt'] is num?DateTime.fromMillisecondsSinceEpoch((data['dueAt'] as num).toInt()):null;
  bool get overdue=>!['Resolved','Rejected'].contains(status)&&dueAt!=null&&dueAt!.isBefore(DateTime.now());
  String get slaLabel{
    if(dueAt==null)return 'No SLA target';
    final d=dueAt!.difference(DateTime.now());
    if(['Resolved','Rejected'].contains(status))return 'Target closed';
    return d.isNegative?'Overdue ${d.inHours.abs()}h':'Target ${d.inHours}h left';
  }
  DateTime get createdAt {
    final t = data['createdAt'];
    return t is Timestamp ? t.toDate() : t is num ? DateTime.fromMillisecondsSinceEpoch(t.toInt()) : DateTime.fromMillisecondsSinceEpoch(0);
  }
  String get dateLabel => '${createdAt.day}/${createdAt.month}/${createdAt.year}';
}
class ComplaintStatus {
  static const pending = 'Pending';
  static const assigned = 'Assigned';
  static const onSite = 'On Site';
  static const review = 'Pending Admin Verification';
  static const rework = 'Needs Rework';
  static const resolved = 'Resolved';
  static const rejected = 'Rejected';
  static const all = [pending, assigned, onSite, review, rework, resolved, rejected];
  static String label(String s) => s == review ? 'Awaiting approval' : s;
  static Color color(String s) {
    if (s == resolved) return const Color(0xFF07845C);
    if (s == rejected || s == rework) return const Color(0xFFB83E41);
    if (s == assigned || s == onSite) return const Color(0xFF315DCE);
    return const Color(0xFF9B6505);
  }
}
class ComplaintCategories {
  static const List<String> categories = [
    'Road Issues',
    'Water Supply',
    'Electricity',
    'Sanitation',
    'Public Safety',
    'Healthcare',
    'Education',
    'Transport',
    'Parks & Recreation',
    'Other'
  ];

  static const Map<String, String> categoryIcons = {
    'Road Issues': '🚧',
    'Water Supply': '💧',
    'Electricity': '⚡',
    'Sanitation': '🗑️',
    'Public Safety': '👮',
    'Healthcare': '🏥',
    'Education': '📚',
    'Transport': '🚌',
    'Parks & Recreation': '🌳',
    'Other': '📝',
  };

  static IconData getCategoryIcon(String category) {
    switch (category) {
       case 'Road Issues':
         return Icons.construction;
      case 'Water Supply':
        return Icons.water_drop;
      case 'Electricity':
        return Icons.bolt;
      case 'Sanitation':
        return Icons.delete;
      case 'Public Safety':
        return Icons.security;
      case 'Healthcare':
        return Icons.local_hospital;
      case 'Education':
        return Icons.school;
      case 'Transport':
        return Icons.directions_bus;
      case 'Parks & Recreation':
        return Icons.park;
      case 'Other':
      default:
        return Icons.report_problem;
    }
  }

  static Color getCategoryColor(String category) {
    switch (category) {
      case 'Road Issues':
        return Colors.orange;
      case 'Water Supply':
        return Colors.blue;
      case 'Electricity':
        return Colors.yellow[700]!;
      case 'Sanitation':
        return Colors.brown;
      case 'Public Safety':
        return Colors.red;
      case 'Healthcare':
        return Colors.pink;
      case 'Education':
        return Colors.purple;
      case 'Transport':
        return Colors.deepPurple;
      case 'Parks & Recreation':
        return Colors.green;
      case 'Other':
      default:
        return Colors.grey;
    }
  }
}

