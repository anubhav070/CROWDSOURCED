class AppreciationModel {
  final String id;
  final String complaintId;
  final String fromUserId;
  final String fromUserName;
  final String? note; // Optional respectful comment / Samman message
  final String type; // 'salute' | 'samman'
  final int createdAt;

  AppreciationModel({
    required this.id,
    required this.complaintId,
    required this.fromUserId,
    required this.fromUserName,
    this.note,
    this.type = 'salute',
    required this.createdAt,
  });

  factory AppreciationModel.fromMap(String id, Map<String, dynamic> map) {
    return AppreciationModel(
      id: id,
      complaintId: (map['complaintId'] ?? '').toString(),
      fromUserId: (map['fromUserId'] ?? '').toString(),
      fromUserName: (map['fromUserName'] ?? 'Citizen').toString(),
      note: map['note']?.toString(),
      type: (map['type'] ?? 'salute').toString(),
      createdAt: (map['createdAt'] ?? DateTime.now().millisecondsSinceEpoch) as int,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'complaintId': complaintId,
      'fromUserId': fromUserId,
      'fromUserName': fromUserName,
      'note': note,
      'type': type,
      'createdAt': createdAt,
    };
  }
}
