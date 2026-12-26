import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:public_complaint_app/services/location_service.dart';
import '../services/complaint_service.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/image_service.dart';
import '../models/complaint_model.dart';


class FileComplaintScreen extends StatefulWidget {
  const FileComplaintScreen({Key? key}) : super(key: key);

  @override
  State<FileComplaintScreen> createState() => _FileComplaintScreenState();
}

class _FileComplaintScreenState extends State<FileComplaintScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  late String _selectedCategory;
  bool _isSubmitting = false;
  bool _isGettingLocation = false;
  File? _selectedImage;
  String? _locationAddress;
  double? _latitude;
  double? _longitude;

  final ComplaintService _complaintService = ComplaintService();
  final LocationService _locationService = LocationService();
  final ImageService _imageService = ImageService();

  @override
  void initState() {
    super.initState();
    final categories = ComplaintCategories.categories;
    debugPrint('🔍 [DEBUG] Available Categories: $categories');
    _selectedCategory = categories.contains('Road Issues')
        ? 'Road Issues'
        : (categories.isNotEmpty ? categories.first : 'General');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : Icons.check_circle_rounded,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: isError ? 5 : 3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _pickImageFromCamera() async {
    try {
      final XFile? image = await _imageService.pickImageFromCamera();
      if (image != null && mounted) {
        setState(() {
          _selectedImage = File(image.path);
        });
        debugPrint('🔍 [DEBUG] Camera image selected: ${image.path}');
      }
    } catch (e, stack) {
      debugPrint('❌ [DEBUG] Camera error: $e\n$stack');
      _showSnackBar('Failed to capture image: $e', isError: true);
    }
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final XFile? image = await _imageService.pickImageFromGallery();
      if (image != null && mounted) {
        setState(() {
          _selectedImage = File(image.path);
        });
        debugPrint('🔍 [DEBUG] Gallery image selected: ${image.path}');
      }
    } catch (e, stack) {
      debugPrint('❌ [DEBUG] Gallery error: $e\n$stack');
      _showSnackBar('Failed to pick image: $e', isError: true);
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isGettingLocation = true);
    debugPrint('🔍 [DEBUG] Step 1: Requesting current GPS position...');

    try {
      final position = await _locationService.getCurrentPosition();
      debugPrint('🔍 [DEBUG] Step 2: Position received -> ${position.latitude}, ${position.longitude}');

      final address = await _locationService.getAddressFromLatLng(
        position.latitude,
        position.longitude,
      );
      debugPrint('🔍 [DEBUG] Step 3: Address resolved -> $address');

      if (!mounted) return;
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _locationAddress = address;
        _isGettingLocation = false;
      });
      _showSnackBar('Location captured successfully!');
    } catch (e, stack) {
      debugPrint('❌ [DEBUG] Location error: $e\n$stack');
      if (!mounted) return;
      setState(() => _isGettingLocation = false);
      _showSnackBar('Failed to get location: $e', isError: true);
    }
  }

  void _removeImage() {
    setState(() {
      _selectedImage = null;
    });
  }

  Future<void> _submitComplaint() async {
    debugPrint('🚀 [DEBUG] Submit button clicked!');
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      debugPrint('⚠️ [DEBUG] Form validation failed! Check title/description.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      debugPrint('🔍 [DEBUG] Step 1: Checking AuthService user...');
      final authService = Provider.of<AuthService>(context, listen: false);
      final user = authService.user;

      if (user == null) {
        throw Exception('User is NULL (not logged in). Please log in again.');
      }
      debugPrint('✅ [DEBUG] User verified -> UID: ${user.uid}, Email: ${user.email}');

      const String? uploadedImageUrl = null;
      if (_selectedImage != null) {
        debugPrint('ℹ️ [DEBUG] Image selected (${_selectedImage!.path}), skipping upload (ImageService upload disabled).');
      }

      debugPrint('🔍 [DEBUG] Step 2: Building Complaint model...');
      final complaint = Complaint(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _selectedCategory,
        userId: user.uid,
        userEmail: user.email ?? '',
        userName: user.displayName,
        createdAt: DateTime.now(),
        location: _locationAddress,
        latitude: _latitude,
        longitude: _longitude,
        imageUrl: uploadedImageUrl,
      );
      debugPrint('✅ [DEBUG] Complaint model created -> Category: $_selectedCategory, Title: ${complaint.title}');

      debugPrint('🔍 [DEBUG] Step 3: Sending complaint to Firestore via ComplaintService.createComplaint()...');
      await _complaintService.createComplaint(complaint).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw TimeoutException('Firestore write timed out after 15s. Check internet or Firestore database setup.');
        },
      );

      debugPrint('🎉 [DEBUG] Step 4: Complaint saved to Firestore successfully!');
      if (!mounted) return;
      _showSnackBar('Complaint filed successfully!');
      Navigator.pop(context);
    } catch (e, stackTrace) {
      debugPrint('❌ [DEBUG] COMPLAINT SUBMIT FAILED!');
      debugPrint('❌ [DEBUG] Error Type: ${e.runtimeType}');
      debugPrint('❌ [DEBUG] Error Message: $e');
      debugPrint('❌ [DEBUG] StackTrace:\n$stackTrace');
      _showSnackBar('Failed: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
      debugPrint('🏁 [DEBUG] Submit process finished.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.blue.shade800,
        foregroundColor: Colors.white,
        title: const Text(
          'File a Complaint',
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.3),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Top Subtle Curved Banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.blue.shade800,
                    Colors.indigo.shade700,
                  ],
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.campaign_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Report a Civic Issue',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Provide clear details, photo & location for faster resolution',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Form Content
            Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Section 1: Issue Details Card
                    _buildSectionCard(
                      title: 'Issue Details',
                      icon: Icons.edit_note_rounded,
                      children: [
                        // Category Dropdown
                        DropdownButtonFormField<String>(
                          value: _selectedCategory,
                          decoration: InputDecoration(
                            labelText: 'Category',
                            prefixIcon: Icon(
                              ComplaintCategories.getCategoryIcon(_selectedCategory),
                              color: ComplaintCategories.getCategoryColor(_selectedCategory),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                          ),
                          items: ComplaintCategories.categories.map((category) {
                            final catColor = ComplaintCategories.getCategoryColor(category);
                            return DropdownMenuItem(
                              value: category,
                              child: Row(
                                children: [
                                  Icon(
                                    ComplaintCategories.getCategoryIcon(category),
                                    size: 18,
                                    color: catColor,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(category),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: _isSubmitting
                              ? null
                              : (value) {
                                  if (value != null) {
                                    setState(() => _selectedCategory = value);
                                  }
                                },
                        ),
                        const SizedBox(height: 16),

                        // Title Field
                        TextFormField(
                          controller: _titleController,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          enabled: !_isSubmitting,
                          decoration: InputDecoration(
                            labelText: 'Complaint Title',
                            hintText: 'e.g., Deep pothole near Shivane Chowk',
                            prefixIcon: const Icon(Icons.title_rounded),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                          ),
                          validator: (value) {
                            final trimmed = value?.trim() ?? '';
                            if (trimmed.isEmpty) {
                              return 'Please enter a complaint title';
                            }
                            if (trimmed.length < 5) {
                              return 'Title must be at least 5 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Description Field
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          enabled: !_isSubmitting,
                          decoration: InputDecoration(
                            labelText: 'Description',
                            hintText: 'Describe the issue, landmark, and severity...',
                            alignLabelWithHint: true,
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                          ),
                          validator: (value) {
                            final trimmed = value?.trim() ?? '';
                            if (trimmed.isEmpty) {
                              return 'Please describe the issue';
                            }
                            if (trimmed.length < 10) {
                              return 'Please provide at least 10 characters';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Section 2: Evidence Photo Card
                    _buildSectionCard(
                      title: 'Photo Evidence (Optional)',
                      icon: Icons.camera_alt_outlined,
                      children: [
                        if (_selectedImage != null)
                          Column(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.file(
                                  _selectedImage!,
                                  height: 180,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _isSubmitting ? null : _removeImage,
                                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                                      label: const Text('Remove'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.red.shade700,
                                        side: BorderSide(color: Colors.red.shade300),
                                        padding: const EdgeInsets.symmetric(vertical: 11),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: _isSubmitting ? null : _pickImageFromCamera,
                                      icon: const Icon(Icons.camera_alt_rounded, size: 18),
                                      label: const Text('Retake'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.blue.shade700,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(vertical: 11),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                child: _buildPhotoOptionButton(
                                  icon: Icons.camera_alt_rounded,
                                  label: 'Take Photo',
                                  color: Colors.blue.shade700,
                                  onTap: _isSubmitting ? null : _pickImageFromCamera,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildPhotoOptionButton(
                                  icon: Icons.photo_library_rounded,
                                  label: 'From Gallery',
                                  color: Colors.indigo.shade600,
                                  onTap: _isSubmitting ? null : _pickImageFromGallery,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Section 3: Location Card
                    _buildSectionCard(
                      title: 'Issue Location',
                      icon: Icons.location_on_outlined,
                      children: [
                        if (_locationAddress != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.green.shade200),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: Colors.green.shade700,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _locationAddress!,
                                        style: TextStyle(
                                          color: Colors.green.shade900,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      if (_latitude != null && _longitude != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'GPS: ${_latitude!.toStringAsFixed(5)}, ${_longitude!.toStringAsFixed(5)}',
                                          style: TextStyle(
                                            color: Colors.green.shade700,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: (_isGettingLocation || _isSubmitting)
                                  ? null
                                  : _getCurrentLocation,
                              icon: _isGettingLocation
                                  ? const SizedBox(
                                      height: 16,
                                      width: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.my_location_rounded, size: 18),
                              label: Text(
                                _isGettingLocation
                                    ? 'Updating Location...'
                                    : 'Refresh Current Location',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.blue.shade700,
                                side: BorderSide(color: Colors.blue.shade300),
                                padding: const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ] else
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: (_isGettingLocation || _isSubmitting)
                                  ? null
                                  : _getCurrentLocation,
                              icon: _isGettingLocation
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : Icon(
                                      Icons.my_location_rounded,
                                      color: Colors.blue.shade700,
                                    ),
                              label: Text(
                                _isGettingLocation
                                    ? 'Fetching GPS Location...'
                                    : 'Detect Current Location',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.blue.shade700,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.blue.shade50.withOpacity(0.5),
                                side: BorderSide(color: Colors.blue.shade200),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Submit Button
                    SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: _isSubmitting ? null : _submitComplaint,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                          foregroundColor: Colors.white,
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: _isSubmitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                        label: Text(
                          _isSubmitting ? 'Submitting...' : 'Submit Complaint',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: Colors.blue.shade700),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _buildPhotoOptionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: color.withOpacity(0.06),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withOpacity(0.25)),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}