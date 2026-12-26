import 'package:flutter/material.dart';
import 'package:public_complaint_app/screens/file_complaint_screen.dart';
import '../services/complaint_service.dart';
import '../services/location_service.dart';

class CommunityFeedScreen extends StatefulWidget {
  final double? lat;
  final double? lon;

  const CommunityFeedScreen({
    super.key,
    this.lat,
    this.lon,
  });

  @override
  State<CommunityFeedScreen> createState() => _CommunityFeedScreenState();
}

class _CommunityFeedScreenState extends State<CommunityFeedScreen> {
  final ComplaintService _complaintService = ComplaintService();
  final LocationService _locationService = LocationService();

  double? _lat;
  double? _lon;
  bool _locating = true;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  Future<void> _initLocation() async {
    if (widget.lat != null && widget.lon != null) {
      setState(() {
        _lat = widget.lat;
        _lon = widget.lon;
        _locating = false;
      });
      return;
    }

    try {
      final pos = await _locationService.getCurrentLocation();
      if (!mounted) return;
      setState(() {
        _lat = pos?.latitude;
        _lon = pos?.longitude;
        _locating = false;
        if (_lat == null || _lon == null) {
          _locationError = 'Location unavailable. Please enable GPS.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationError = 'Could not get location: $e';
      });
    }
  }

  Future<void> _appreciate(Map<String, dynamic> item) async {
    try {
      await _complaintService.appreciateWork(
        complaintId: item['id'] as String,
        citizenId: item['userId']?.toString() ?? item['citizenId']?.toString(),
        officerId: item['assignedOfficerId']?.toString(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Appreciation sent! +Points added.'),
          duration: Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to appreciate: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Community Feed (5 km)'),
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            onPressed: () {
              setState(() {
                _locating = true;
                _locationError = null;
              });
              _initLocation();
            },
          ),
        ],
      ),
      body: _locating
          ? const Center(child: CircularProgressIndicator())
          : (_lat == null || _lon == null)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _locationError ?? 'Enable GPS to view works within 5 km.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : StreamBuilder<List>(
                  stream: _complaintService.streamNearbyCommunity(
                    userLat: _lat!,
                    userLon: _lon!,
                    radiusKm: 5.0,
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('Error: ${snapshot.error}'));
                    }

                    final items = snapshot.data ?? [];
                    if (items.isEmpty) {
                      return const Center(
                        child: Text('No civic works found within 5 km yet.'),
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final status = (item['status'] ?? 'Submitted').toString();
                        final isResolved = status.toLowerCase() == 'resolved';
                        final count = (item['appreciationCount'] ?? 0) as int;
                        final samman = item['sammanNote']?.toString();
                        final dist = item['distanceKm'] ?? 0;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 2,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        (item['title'] ?? 'Civic Issue')
                                            .toString(),
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    Chip(
                                      label: Text(
                                        status,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: isResolved
                                              ? Colors.green.shade800
                                              : Colors.blue.shade800,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      backgroundColor: isResolved
                                          ? Colors.green.shade50
                                          : Colors.blue.shade50,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${item['category'] ?? 'General'} • $dist km away',
                                  style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontSize: 13,
                                  ),
                                ),
                                if (samman != null && samman.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: Colors.green.shade200,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Icon(
                                          Icons.workspace_premium,
                                          color: Colors.amber,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            samman,
                                            style: TextStyle(
                                              color: Colors.green.shade900,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Reports: ${item['duplicateCount'] ?? 1}',
                                      style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 12,
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _appreciate(item),
                                      icon: const Icon(
                                        Icons.thumb_up_alt_outlined,
                                        size: 18,
                                      ),
                                      label: Text('Appreciate ($count)'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}
