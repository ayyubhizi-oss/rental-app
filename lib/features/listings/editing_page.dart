// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb, Uint8List;

import '../../translation/App Strings.dart';
// ─── Design tokens ────────────────────────────────────────────────────────────
const _kPrimary  = kColorFF5B4FE9;
const _kBg       = kColorFFF4F5FB;
const _kSurface  = kColorFFF7F8FC;
const _kBorder   = kColorFFE4E6F0;
const _kText     = kColorFF1A1D2E;
const _kMuted    = kColorFF8A8FAB;
const _kSuccess  = kColorFF10B981;
const _kDanger   = kColorFFE53935;

// ─── Cloudinary config ────────────────────────────────────────────────────────
const _cloudName    = 'dq1ztkiqj';
const _uploadPreset = 'my_uploads';

class EditListingPage extends StatefulWidget {
  final String listingId;
  final String listingType; // 'houses' | 'cars' | 'garages'
  final Map<String, dynamic> listingData;

  const EditListingPage({
    Key? key,
    required this.listingId,
    required this.listingType,
    required this.listingData,
  }) : super(key: key);

  @override
  State<EditListingPage> createState() => _EditListingPageState();
}

class _EditListingPageState extends State<EditListingPage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _picker  = ImagePicker();

  // ── Controllers ───────────────────────────────────────────────────────────
  final _titleCtrl       = TextEditingController();
  final _descCtrl        = TextEditingController();
  final _priceCtrl       = TextEditingController();
  final _phoneCtrl       = TextEditingController();
  final _addressCtrl     = TextEditingController();
  // House
  final _bedroomsCtrl    = TextEditingController();
  final _bathroomsCtrl   = TextEditingController();
  final _sqftCtrl        = TextEditingController();
  final _rueCtrl         = TextEditingController();
  // Car
  final _makeModelCtrl   = TextEditingController();
  final _yearCtrl        = TextEditingController();
  final _mileageCtrl     = TextEditingController();
  final _seatsCtrl       = TextEditingController();
  final _carAddressCtrl  = TextEditingController();
  // Garage
  final _sizeCtrl        = TextEditingController();
  final _capacityCtrl    = TextEditingController();

  // ── Image state ───────────────────────────────────────────────────────────
  // Mixed list: String (existing URL) | File | Uint8List (new)
  List<dynamic> _images = [];
  // Stable reorder keys — same pattern as add_listing_page.dart
  final List<int> _imageKeys = [];
  int _imageKeyCounter = 0;

  bool _isUploading = false;

  // ── Dropdowns ─────────────────────────────────────────────────────────────
  String _rentalPeriod   = 'month';
  String _propertyType   = 'Apartment';
  String _furnishedStatus= 'Unfurnished';
  String _carCategory    = 'Sedan';
  String _carColor       = 'Black';
  String _fuelType       = 'Petrol';
  String _transmission   = 'Manual';
  String _garageAccess   = 'Remote Control';

  // ── Multi-select ──────────────────────────────────────────────────────────
  List<String> _amenities       = [];
  List<String> _utilities       = [];
  List<String> _garageFeatures  = [];
  List<String> _garageUtilities = [];

  // ── Animation ─────────────────────────────────────────────────────────────
  late AnimationController _fadeCtrl;
  late Animation<double>   _fadeAnim;
  int _currentStep = 0;

  // ── Roommate ─────────────────────────────────────────────────────────────
  bool   _isRoommateListing       = false;
  final  _maleOccupantsCtrl       = TextEditingController();
  final  _femaleOccupantsCtrl     = TextEditingController();
  String _preferredRoommateGender = 'Any';
  // ─── Constant options ─────────────────────────────────────────────────────
  static const _houseAmenities = [
    'Parking', 'Pool', 'Garden', 'Balcony', 'Pet Friendly',
    'AC', 'Heating', 'Laundry', 'WiFi', 'Elevator',
  ];
  static const _houseUtilities  = ['Water', 'Electricity', 'Internet', 'Gas'];
  static const _garageFeatureOpts = [
    'Covered', 'Security Camera', 'Electric Gate', '24/7 Access', 'Lighting', 'EV Charging',
  ];
  static const _garageUtilOpts = ['Water', 'Electricity', 'Gas'];

  // ─────────────────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _prefillData();
    _fadeCtrl = AnimationController(
        duration: const Duration(milliseconds: 400), vsync: this);
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    for (final c in _allControllers) c.dispose();
    super.dispose();
  }

  List<TextEditingController> get _allControllers => [
    _titleCtrl, _descCtrl, _priceCtrl, _phoneCtrl, _addressCtrl,
    _bedroomsCtrl, _bathroomsCtrl, _sqftCtrl, _rueCtrl,
    _makeModelCtrl, _yearCtrl, _mileageCtrl, _seatsCtrl, _carAddressCtrl,
    _sizeCtrl, _capacityCtrl,
    _maleOccupantsCtrl, _femaleOccupantsCtrl,
  ];

  // ── Pre-fill ───────────────────────────────────────────────────────────────
  void _prefillData() {
    final d = widget.listingData;

    _titleCtrl.text  = d['title']        ?? '';
    _descCtrl.text   = d['description']  ?? '';
    _priceCtrl.text  = d['price']?.toString() ?? '';
    _phoneCtrl.text  = d['phone']        ?? '';
    _rentalPeriod    = d['rentalPeriod'] ?? 'month';

    // Images — seed stable keys
    final existingImages = (d['images'] as List?)?.cast<String>() ?? [];
    for (final url in existingImages) {
      _images.add(url);
      _imageKeys.add(_imageKeyCounter++);
    }

    if (widget.listingType == 'houses') {
      _propertyType    = d['propertyType']    ?? 'Apartment';
      _furnishedStatus = d['furnishedStatus'] ?? 'Unfurnished';
      _bedroomsCtrl.text  = d['bedrooms']?.toString()   ?? '';
      _bathroomsCtrl.text = d['bathrooms']?.toString()  ?? '';
      _sqftCtrl.text      = d['squareFeet']?.toString() ?? '';
      _addressCtrl.text   = d['address']                ?? '';
      _rueCtrl.text       = d['rue']                    ?? '';
      _amenities       = List<String>.from(d['amenities']  ?? []);
      _utilities       = List<String>.from(d['utilities']  ?? []);

      _isRoommateListing = d['isRoommateListing'] == true;
      final occupants = d['currentOccupants'] as Map<String, dynamic>?;
      _maleOccupantsCtrl.text   = occupants?['male']?.toString()   ?? '';
      _femaleOccupantsCtrl.text = occupants?['female']?.toString() ?? '';
      _preferredRoommateGender  = d['preferredRoommateGender'] as String? ?? 'Any';

    } else if (widget.listingType == 'cars') {
      _makeModelCtrl.text  = d['makeModel']          ?? '';
      _yearCtrl.text       = d['year']?.toString()   ?? '';
      _mileageCtrl.text    = d['mileage']?.toString()    ?? '';
      _seatsCtrl.text      = d['seats']?.toString()  ?? '';
      _carAddressCtrl.text = d['pickupAddress']          ?? '';
      _carCategory = d['category']    ?? 'Sedan';
      _carColor    = d['color']       ?? 'Black';
      _fuelType    = d['fuelType']    ?? 'Petrol';
      _transmission= d['transmission']?? 'Manual';

    } else if (widget.listingType == 'garages') {
      _sizeCtrl.text     = d['size']              ?? '';
      _capacityCtrl.text = d['capacity']?.toString() ?? '';
      _garageAccess      = d['accessType']        ?? 'Remote Control';
      _garageFeatures  = List<String>.from(d['features']  ?? []);
      _garageUtilities = List<String>.from(d['utilities'] ?? []);
    }
  }

  // ── Image picking ──────────────────────────────────────────────────────────
  Future<void> _pickImages() async {
    if (_images.length >= 6) {
      _snack('Maximum 6 images allowed', isError: false);
      return;
    }
    try {
      if (kIsWeb) {
        final XFile? f = await _picker.pickImage(
            source: ImageSource.gallery, imageQuality: 65,
            maxWidth: 1024, maxHeight: 1024);
        if (f == null || !mounted) return;
        final bytes = await f.readAsBytes();
        setState(() {
          if (_images.length < 6) {
            _images.add(bytes);
            _imageKeys.add(_imageKeyCounter++);
          }
        });
      } else {
        final List<XFile> files =
        await _picker.pickMultiImage(imageQuality: 65, maxWidth: 1024);
        if (files.isEmpty || !mounted) return;
        setState(() {
          for (final f in files) {
            if (_images.length < 6) {
              _images.add(File(f.path));
              _imageKeys.add(_imageKeyCounter++);
            }
          }
        });
      }
    } catch (e) {
      _snack('Failed to pick image: $e', isError: true);
    }
  }

  void _removeImage(int i) => setState(() {
    _images.removeAt(i);
    _imageKeys.removeAt(i);
  });

  void _reorderImages(int oldI, int newI) {
    setState(() {
      if (newI > oldI) newI--;
      final img = _images.removeAt(oldI);
      _images.insert(newI, img);
      final key = _imageKeys.removeAt(oldI);
      _imageKeys.insert(newI, key);
    });
  }

  // ── Upload (new images only) ───────────────────────────────────────────────
  Future<List<String>> _processImages() async {
    final results = <String>[];
    for (var i = 0; i < _images.length; i++) {
      final item = _images[i];
      if (item is String) {
        // Existing URL — keep as-is
        results.add(item);
        continue;
      }
      // New image — upload to Cloudinary
      final bytes = kIsWeb
          ? item as Uint8List
          : await (item as File).readAsBytes();

      final uri = Uri.parse(
          'https://api.cloudinary.com/v1_1/$_cloudName/image/upload');
      final request = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = _uploadPreset
        ..fields['folder'] = 'listings'
        ..files.add(http.MultipartFile.fromBytes(
            'file', bytes,
            filename: '${DateTime.now().millisecondsSinceEpoch}_$i.jpg'));

      final response = await request.send();
      final body = jsonDecode(await response.stream.bytesToString());
      if (response.statusCode != 200) {
        throw Exception('Upload failed: ${body['error']}');
      }
      results.add(body['secure_url'] as String);
    }
    return results;
  }

  // ── Submit ─────────────────────────────────────────────────────────────────
  Future<void> _submitListing() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _snack('Please fill all required fields', isError: true);
      return;
    }
    if (_images.isEmpty) {
      _snack('Please add at least one photo', isError: true);
      return;
    }

    // FIX: Guard against unauthenticated state
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _snack('You must be logged in to edit a listing.', isError: true);
      return;
    }

    setState(() => _isUploading = true);

    try {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Row(children: [
            SizedBox(
              width: 18, height: 18,
              child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(kWhite)),
            ),
            SizedBox(width: 12),
            Text(AppStrings.s("updating_listing"),
                style: TextStyle(fontWeight: FontWeight.w600)),
          ]),
          backgroundColor: _kPrimary,
          duration: const Duration(minutes: 5),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ));
      }

      final imageUrls = await _processImages();
      if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();

      final data = <String, dynamic>{
        'title':       _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'price':       double.tryParse(_priceCtrl.text.trim()) ?? 0.0,
        'phone':       _phoneCtrl.text.trim(),
        'images':      imageUrls,
        'rentalPeriod':_rentalPeriod,
        'updatedAt':   FieldValue.serverTimestamp(),
      };

      if (widget.listingType == 'houses') {
        data['propertyType']    = _propertyType;
        data['furnishedStatus'] = _furnishedStatus;
        data['address']         = _addressCtrl.text.trim();
        if (_bedroomsCtrl.text.trim().isNotEmpty)
          data['bedrooms']   = int.tryParse(_bedroomsCtrl.text.trim())   ?? 0;
        if (_bathroomsCtrl.text.trim().isNotEmpty)
          data['bathrooms']  = int.tryParse(_bathroomsCtrl.text.trim())  ?? 0;
        if (_sqftCtrl.text.trim().isNotEmpty)
          data['squareFeet'] = int.tryParse(_sqftCtrl.text.trim())       ?? 0;
        if (_rueCtrl.text.trim().isNotEmpty)
          data['rue']        = _rueCtrl.text.trim();
        if (_amenities.isNotEmpty) data['amenities'] = _amenities;
        if (_utilities.isNotEmpty) data['utilities'] = _utilities;

        data['isRoommateListing'] = _isRoommateListing;
        if (_isRoommateListing) {
          final males   = int.tryParse(_maleOccupantsCtrl.text.trim()) ?? 0;
          final females = int.tryParse(_femaleOccupantsCtrl.text.trim()) ?? 0;
          data['currentOccupants'] = {
            'male':   males,
            'female': females,
            'total':  males + females,
          };
          data['preferredRoommateGender'] = _preferredRoommateGender;
        } else {
          // Clear stale roommate data if the owner turns this off
          data['currentOccupants']        = FieldValue.delete();
          data['preferredRoommateGender'] = FieldValue.delete();
        }

      } else if (widget.listingType == 'cars') {
        data['makeModel']   = _makeModelCtrl.text.trim();
        data['category']    = _carCategory;
        data['color']       = _carColor;
        data['fuelType']    = _fuelType;
        data['transmission']= _transmission;
        if (_seatsCtrl.text.trim().isNotEmpty)
          data['seats']   = int.tryParse(_seatsCtrl.text.trim())   ?? 0;
        if (_yearCtrl.text.trim().isNotEmpty)
          data['year']    = int.tryParse(_yearCtrl.text.trim())    ?? 0;
        if (_mileageCtrl.text.trim().isNotEmpty)
          data['mileage'] = int.tryParse(_mileageCtrl.text.trim()) ?? 0;
        if (_carAddressCtrl.text.trim().isNotEmpty)
          data['pickupAddress'] = _carAddressCtrl.text.trim();

      } else if (widget.listingType == 'garages') {
        data['accessType'] = _garageAccess;
        if (_capacityCtrl.text.trim().isNotEmpty)
          data['capacity'] = int.tryParse(_capacityCtrl.text.trim()) ?? 1;
        if (_sizeCtrl.text.trim().isNotEmpty)
          data['size']     = _sizeCtrl.text.trim();
        if (_garageFeatures.isNotEmpty)  data['features']  = _garageFeatures;
        if (_garageUtilities.isNotEmpty) data['utilities'] = _garageUtilities;
      }

      await FirebaseFirestore.instance
          .collection(widget.listingType)
          .doc(widget.listingId)
          .update(data);

      if (!mounted) return;
      setState(() => _isUploading = false);
      _snack('Listing updated!', isError: false);
      await Future.delayed(const Duration(milliseconds: 900));
      if (mounted) Navigator.pop(context, true);

    } catch (e, st) {
      if (!mounted) return;
      setState(() => _isUploading = false);
      debugPrint('EditListing error: $e\n$st');
      final msg = e.toString().contains('Upload failed')
          ? 'Photo upload failed. Check your connection.'
          : 'Could not update listing. Please try again.';
      _snack(msg, isError: true);
    }
  }

  // ── Step validation ────────────────────────────────────────────────────────
  bool _validateStep0() {
    final ok = _titleCtrl.text.trim().isNotEmpty &&
        _descCtrl.text.trim().isNotEmpty &&
        _priceCtrl.text.trim().isNotEmpty &&
        _phoneCtrl.text.trim().isNotEmpty;
    if (!ok) _snack('Please fill all required fields', isError: true);
    return ok;
  }

  bool _validateStep1() {
    if (widget.listingType == 'cars') {
      if (_makeModelCtrl.text.trim().isEmpty) {
        _snack('Make & Model is required', isError: true);
        return false;
      }
    }
    if (widget.listingType == 'garages') {
      if (_capacityCtrl.text.trim().isEmpty) {
        _snack('Capacity is required', isError: true);
        return false;
      }
    }
    return true;
  }

  void _nextStep() {
    if (_currentStep == 0 && !_validateStep0()) return;
    if (_currentStep == 1 && !_validateStep1()) return;
    if (_currentStep < 2) {
      setState(() => _currentStep++);
      _fadeCtrl..reset()..forward();
    } else {
      _submitListing();
    }
  }

  void _prevStep() {
    setState(() => _currentStep--);
    _fadeCtrl..reset()..forward();
  }

  // ── Snack ──────────────────────────────────────────────────────────────────
  void _snack(String msg, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        Icon(isError ? Icons.error_outline : Icons.check_circle_outline,
            color: kWhite, size: 18),
        const SizedBox(width: 10),
        Expanded(child: Text(msg,
            style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
      backgroundColor: isError ? _kDanger : _kSuccess,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  // ── Toggle helpers ─────────────────────────────────────────────────────────
  void _toggleAmenity(String v) => setState(
        () => _amenities.contains(v) ? _amenities.remove(v) : _amenities.add(v),
  );
  void _toggleUtility(String v) => setState(
        () => _utilities.contains(v) ? _utilities.remove(v) : _utilities.add(v),
  );
  void _toggleGarageFeature(String v) => setState(
        () => _garageFeatures.contains(v)
        ? _garageFeatures.remove(v)
        : _garageFeatures.add(v),
  );
  void _toggleGarageUtility(String v) => setState(
        () => _garageUtilities.contains(v)
        ? _garageUtilities.remove(v)
        : _garageUtilities.add(v),
  );

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final typeLabel = () {
      final t = widget.listingType;
      final base = t.substring(0, t.length - 1);
      return base[0].toUpperCase() + base.substring(1);
    }();

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        backgroundColor: _kBg,
        body: _isUploading
            ? _UploadingOverlay()
            : Column(
          children: [
            _buildAppBar(typeLabel),
            Expanded(
              child: FadeTransition(
                opacity: _fadeAnim,
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    children: [
                      _buildStepProgress(),
                      const SizedBox(height: 24),
                      _buildStepCard(),
                    ],
                  ),
                ),
              ),
            ),
            _buildNavBar(),
          ],
        ),
      ),
    );
  }

  // FIX: Warn before discarding unsaved changes
  Future<bool> _onWillPop() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppStrings.s("discard_changes"),
            style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(AppStrings.s("your_changes_will_not_be_saved")),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppStrings.s("keep_editing")),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _kDanger,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(AppStrings.s("discard"),
                style: TextStyle(color: kWhite)),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  // ── App bar ────────────────────────────────────────────────────────────────
  Widget _buildAppBar(String typeLabel) {
    return Container(
      color: _kPrimary,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: kWhite),
                onPressed: () async {
                  if (await _onWillPop()) Navigator.pop(context);
                },
              ),
              Expanded(
                child: Text(AppStrings.s("edit_0").replaceAll("{0}", "$typeLabel"),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: kWhite,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roommateSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _isRoommateListing ? kColorFFEEECFD : _kSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _isRoommateListing ? _kPrimary.withOpacity(0.3) : _kBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.people_alt_rounded,
                size: 18, color: _isRoommateListing ? _kPrimary : _kMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(AppStrings.s("looking_for_a_roommate"),
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _kText)),
            ),
            Switch(
              value: _isRoommateListing,
              activeColor: _kPrimary,
              onChanged: (v) => setState(() => _isRoommateListing = v),
            ),
          ]),
          if (_isRoommateListing) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _textField(_maleOccupantsCtrl, 'Males', '0',
                  Icons.male_rounded,
                  keyboardType: TextInputType.number, optional: true)),
              const SizedBox(width: 12),
              Expanded(child: _textField(_femaleOccupantsCtrl, 'Females', '0',
                  Icons.female_rounded,
                  keyboardType: TextInputType.number, optional: true)),
            ]),
            const SizedBox(height: 16),
            _dropdown('Preferred Roommate', _preferredRoommateGender,
                ['Male', 'Female', 'Any'],
                Icons.diversity_3_rounded,
                    (v) => setState(() => _preferredRoommateGender = v!),
                optional: true),
          ],
        ],
      ),
    );
  }
  // ── Step progress ──────────────────────────────────────────────────────────
  Widget _buildStepProgress() {
    const steps = [
      _StepMeta('Basic Info', Icons.edit_note_rounded),
      _StepMeta('Details',    Icons.list_alt_rounded),
      _StepMeta('Photos',     Icons.camera_alt_rounded),
    ];

    return Column(
      children: [
        Row(
          children: [
            for (int i = 0; i < steps.length; i++) ...[
              Expanded(
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: _currentStep > i
                            ? _kSuccess
                            : _currentStep == i
                            ? _kPrimary
                            : _kBorder,
                        shape: BoxShape.circle,
                        boxShadow: _currentStep == i
                            ? [BoxShadow(
                            color: _kPrimary.withOpacity(0.35),
                            blurRadius: 12,
                            offset: const Offset(0, 4))]
                            : [],
                      ),
                      child: Center(
                        child: _currentStep > i
                            ? const Icon(Icons.check_rounded,
                            color: kWhite, size: 18)
                            : Icon(steps[i].icon,
                            color: _currentStep == i
                                ? kWhite
                                : _kMuted,
                            size: 20),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(steps[i].label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: _currentStep == i
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _currentStep > i
                              ? _kSuccess
                              : _currentStep == i
                              ? _kPrimary
                              : _kMuted,
                        )),
                  ],
                ),
              ),
              if (i < steps.length - 1)
                Expanded(
                  child: Container(
                    height: 2,
                    margin: const EdgeInsets.only(bottom: 26),
                    color: _currentStep > i ? _kSuccess : _kBorder,
                  ),
                ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (_currentStep + 1) / 3,
            backgroundColor: _kBorder,
            valueColor: const AlwaysStoppedAnimation(_kPrimary),
            minHeight: 3,
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            'Step ${_currentStep + 1} of 3',
            style: const TextStyle(
                fontSize: 11, fontWeight: FontWeight.w600, color: _kMuted),
          ),
        ),
      ],
    );
  }

  // ── Step card wrapper ──────────────────────────────────────────────────────
  Widget _buildStepCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: kBlack.withOpacity(0.04),
              blurRadius: 20,
              offset: const Offset(0, 4)),
        ],
      ),
      child: _buildCurrentStep(),
    );
  }

  Widget _buildCurrentStep() {
    switch (_currentStep) {
      case 0:  return _buildBasicStep();
      case 1:  return _buildDetailsStep();
      default: return _buildImagesStep();
    }
  }

  // ─── Step 0 — Basic Info ───────────────────────────────────────────────────
  Widget _buildBasicStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Basic Information', Icons.edit_note_rounded),
        const SizedBox(height: 20),
        _textField(_titleCtrl, 'Title', 'e.g. Cozy 2BR Apartment',
            Icons.title_rounded),
        const SizedBox(height: 16),
        _textField(_descCtrl, 'Description',
            'Describe your listing…', Icons.description_rounded,
            maxLines: 4),
        const SizedBox(height: 16),
        _textField(_addressCtrl, 'Address',
            '12 Rue Ibn Khaldoun', Icons.location_on_rounded,
            maxLines: 2),
        const SizedBox(height: 16),
        // Price row
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: _textField(_priceCtrl, 'Price', '0',
                Icons.payments_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          ),
          const SizedBox(width: 12),
          Padding(
            padding: const EdgeInsets.only(top: 21),
            child: _RentalPeriodToggle(
              value: _rentalPeriod,
              onChanged: (v) => setState(() => _rentalPeriod = v),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _textField(_phoneCtrl, 'Phone Number', '+216 20 123 456',
            Icons.phone_rounded,
            keyboardType: TextInputType.phone),
        const SizedBox(height: 16),
        // Location is fixed — show read-only chip
        _locationReadOnly(),
      ],
    );
  }

  Widget _locationReadOnly() {
    final city  = widget.listingData['city']  ?? '—';
    final state = widget.listingData['state'] ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel('Location'),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: kColorFFEEECFD,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _kPrimary.withOpacity(0.2)),
          ),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: _kPrimary, borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.location_on_rounded,
                  color: kWhite, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(city,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _kText)),
                if (state.isNotEmpty)
                  Text(state,
                      style: const TextStyle(fontSize: 12, color: _kMuted)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                  color: _kPrimary, borderRadius: BorderRadius.circular(6)),
              child: Text(AppStrings.s("fixed"),
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: kWhite)),
            ),
          ]),
        ),
        const SizedBox(height: 6),
        Text(AppStrings.s("location_cannot_be_changed_after_creation"),
          style: TextStyle(fontSize: 11, color: _kMuted),
        ),
      ],
    );
  }

  // ─── Step 1 — Details ─────────────────────────────────────────────────────
  Widget _buildDetailsStep() {
    switch (widget.listingType) {
      case 'houses':  return _houseDetails();
      case 'cars':    return _carDetails();
      default:        return _garageDetails();
    }
  }

  Widget _houseDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('House Details', Icons.home_rounded),
        const SizedBox(height: 20),
        _dropdown('Property Type', _propertyType,
            ['Apartment', 'House', 'Villa', 'Studio', 'Townhouse', 'Room'],
            Icons.home_work_rounded,
                (v) => setState(() => _propertyType = v!)),
        const SizedBox(height: 16),
        _textField(_rueCtrl, 'Rue / Street', 'e.g. Rue Ibn Khaldoun',
            Icons.signpost_rounded, optional: true),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _textField(_bedroomsCtrl, 'Bedrooms', 'e.g. 2',
              Icons.bed_rounded, keyboardType: TextInputType.number, optional: true)),
          const SizedBox(width: 12),
          Expanded(child: _textField(_bathroomsCtrl, 'Bathrooms', 'e.g. 1',
              Icons.bathroom_rounded, keyboardType: TextInputType.number, optional: true)),
        ]),
        const SizedBox(height: 16),
        _textField(_sqftCtrl, 'Area (m²)', 'e.g. 90',
            Icons.square_foot_rounded,
            keyboardType: TextInputType.number, optional: true),
        const SizedBox(height: 16),
        _dropdown('Furnished Status', _furnishedStatus,
            ['Fully Furnished', 'Partially Furnished', 'Unfurnished'],
            Icons.weekend_rounded,
                (v) => setState(() => _furnishedStatus = v!),
            optional: true),
        const SizedBox(height: 16),
        _roommateSection(),
        const SizedBox(height: 16),
        _chipSelector('Utilities Included', _houseUtilities, _utilities,
            _toggleUtility, optional: true),
        const SizedBox(height: 16),
        _chipSelector('Amenities', _houseAmenities, _amenities,
            _toggleAmenity, optional: true),
      ],
    );
  }

  Widget _carDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Car Details', Icons.directions_car_rounded),
        const SizedBox(height: 20),
        _textField(_makeModelCtrl, 'Make & Model', 'e.g. Toyota Camry',
            Icons.directions_car_rounded),
        const SizedBox(height: 16),
        _textField(_carAddressCtrl, 'Pickup Address',
            'Where to pick up the car', Icons.location_on_rounded,
            maxLines: 2, optional: true),
        const SizedBox(height: 16),
        _dropdown('Category', _carCategory,
            ['Sedan', 'SUV', 'Truck', 'Compact', 'Luxury', 'Sports', 'Van'],
            Icons.category_rounded,
                (v) => setState(() => _carCategory = v!), optional: true),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _textField(_yearCtrl, 'Year', '2024',
              Icons.calendar_today_rounded,
              keyboardType: TextInputType.number, optional: true)),
          const SizedBox(width: 12),
          Expanded(child: _textField(_mileageCtrl, 'Mileage (km)', '0',
              Icons.speed_rounded,
              keyboardType: TextInputType.number, optional: true)),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _dropdown('Color', _carColor,
              ['Black', 'White', 'Silver', 'Gray', 'Red', 'Blue', 'Green', 'Yellow', 'Other'],
              Icons.palette_rounded,
                  (v) => setState(() => _carColor = v!), optional: true)),
          const SizedBox(width: 12),
          Expanded(child: _textField(_seatsCtrl, 'Seats', '5',
              Icons.airline_seat_recline_normal_rounded,
              keyboardType: TextInputType.number)),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _dropdown('Fuel Type', _fuelType,
              ['Petrol', 'Diesel', 'Electric', 'Hybrid'],
              Icons.local_gas_station_rounded,
                  (v) => setState(() => _fuelType = v!), optional: true)),
          const SizedBox(width: 12),
          Expanded(child: _dropdown('Transmission', _transmission,
              ['Manual', 'Automatic'],
              Icons.settings_rounded,
                  (v) => setState(() => _transmission = v!), optional: true)),
        ]),
      ],
    );
  }

  Widget _garageDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Garage Details', Icons.garage_rounded),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(child: _textField(_sizeCtrl, 'Size', 'e.g. 20×10 m',
              Icons.straighten_rounded, optional: true)),
          const SizedBox(width: 12),
          Expanded(child: _textField(_capacityCtrl, 'Capacity (cars)', '1',
              Icons.garage_rounded, keyboardType: TextInputType.number)),
        ]),
        const SizedBox(height: 16),
        _dropdown('Access Type', _garageAccess,
            ['Remote Control', 'Key', 'Code', 'Manual'],
            Icons.vpn_key_rounded,
                (v) => setState(() => _garageAccess = v!), optional: true),
        const SizedBox(height: 16),
        _chipSelector('Available Utilities', _garageUtilOpts,
            _garageUtilities, _toggleGarageUtility, optional: true),
        const SizedBox(height: 16),
        _chipSelector('Features', _garageFeatureOpts,
            _garageFeatures, _toggleGarageFeature, optional: true),
      ],
    );
  }

  // ─── Step 2 — Images ──────────────────────────────────────────────────────
  Widget _buildImagesStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          _sectionTitle('Photos', Icons.image_rounded),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: kColorFFEEECFD,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text('${_images.length} / 6',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _kPrimary)),
          ),
        ]),
        const SizedBox(height: 6),
        Text(AppStrings.s("first_photo_is_the_cover_hold_drag_to_reor"),
          style: TextStyle(fontSize: 12, color: _kMuted),
        ),
        const SizedBox(height: 16),
        if (_images.isNotEmpty)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _images.length,
            onReorder: _reorderImages,
            itemBuilder: (_, index) => _ImageCard(
              // FIX: stable key
              key: ValueKey(_imageKeys[index]),
              image: _images[index],
              index: index,
              onRemove: () => _removeImage(index),
            ),
          ),
        const SizedBox(height: 12),
        // Add button
        GestureDetector(
          onTap: _images.length < 6 ? _pickImages : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 100,
            decoration: BoxDecoration(
              color: _images.length < 6
                  ? kColorFFEEECFD
                  : _kSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _images.length < 6 ? _kPrimary : _kBorder,
                width: 1.5,
              ),
            ),
            child: Center(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_photo_alternate_rounded,
                    size: 28,
                    color: _images.length < 6 ? _kPrimary : _kMuted),
                const SizedBox(height: 6),
                Text(
                  _images.length < 6
                      ? 'Add Photos (${6 - _images.length} remaining)'
                      : 'Maximum reached',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _images.length < 6 ? _kPrimary : _kMuted,
                  ),
                ),
              ]),
            ),
          ),
        ),
      ],
    );
  }

  // ── Nav bar ────────────────────────────────────────────────────────────────
  Widget _buildNavBar() {
    final isFirst = _currentStep == 0;
    final isLast  = _currentStep == 2;

    return Container(
      decoration: BoxDecoration(
        color: kWhite,
        boxShadow: [
          BoxShadow(
              color: kBlack.withOpacity(0.06),
              blurRadius: 16,
              offset: const Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              if (!isFirst) ...[
                _NavBtn(
                    label: AppStrings.s("back"),
                    icon: Icons.arrow_back_rounded,
                    isPrimary: false,
                    onTap: _prevStep),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: _NavBtn(
                  label: isLast ? 'Save Changes' : 'Continue',
                  icon: isLast
                      ? Icons.check_rounded
                      : Icons.arrow_forward_rounded,
                  isPrimary: true,
                  onTap: _nextStep,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Reusable field builders ────────────────────────────────────────────────

  Widget _sectionTitle(String title, IconData icon) {
    return Row(children: [
      Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: kColorFFEEECFD,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: _kPrimary),
      ),
      const SizedBox(width: 12),
      Text(title,
          style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _kText,
              letterSpacing: -0.3)),
    ]);
  }

  Widget _textField(
      TextEditingController ctrl,
      String label,
      String hint,
      IconData icon, {
        TextInputType? keyboardType,
        int maxLines = 1,
        bool optional = false,
      }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label, optional: optional),
        const SizedBox(height: 8),
        TextFormField(
          controller: ctrl,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: optional
              ? null
              : (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          style: const TextStyle(
              fontSize: 15, color: _kText, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: _kMuted, fontSize: 14),
            prefixIcon: Icon(icon, color: _kPrimary, size: 20),
            filled: true,
            fillColor: _kSurface,
            contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _kBorder)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _kBorder)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _kPrimary, width: 1.5)),
            errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _kDanger, width: 1.5)),
          ),
        ),
      ],
    );
  }

  Widget _dropdown(
      String label,
      String value,
      List<String> items,
      IconData icon,
      ValueChanged<String?> onChanged, {
        bool optional = false,
      }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label, optional: optional),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: value,
          items: items
              .map((i) => DropdownMenuItem(
              value: i,
              child: Text(i,
                  style: const TextStyle(
                      fontSize: 15,
                      color: _kText,
                      fontWeight: FontWeight.w500))))
              .toList(),
          onChanged: onChanged,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _kMuted),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: _kPrimary, size: 20),
            filled: true,
            fillColor: _kSurface,
            contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _kBorder)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _kBorder)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _kPrimary, width: 1.5)),
          ),
        ),
      ],
    );
  }

  Widget _chipSelector(
      String title,
      List<String> options,
      List<String> selected,
      ValueChanged<String> onToggle, {
        bool optional = true,
      }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(title, optional: optional),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8, runSpacing: 8,
          children: options.map((item) {
            final isSel = selected.contains(item);
            return GestureDetector(
              onTap: () => onToggle(item),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isSel ? kColorFFEEECFD : _kSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: isSel ? _kPrimary : _kBorder,
                      width: isSel ? 1.5 : 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSel) ...[
                      const Icon(Icons.check_rounded,
                          size: 14, color: _kPrimary),
                      const SizedBox(width: 5),
                    ],
                    Text(item,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isSel ? _kPrimary : _kMuted,
                        )),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ─── Uploading overlay ────────────────────────────────────────────────────────
class _UploadingOverlay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: SafeArea(
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(32),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: kWhite,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                    color: kBlack.withOpacity(0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 8)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(alignment: Alignment.center, children: [
                  SizedBox(
                    width: 72, height: 72,
                    child: CircularProgressIndicator(
                      strokeWidth: 5,
                      valueColor:
                      const AlwaysStoppedAnimation(_kPrimary),
                      backgroundColor: kGrey100,
                    ),
                  ),
                  const Icon(Icons.edit_rounded,
                      size: 30, color: _kPrimary),
                ]),
                const SizedBox(height: 24),
                Text(AppStrings.s("saving_your_changes"),
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: _kText)),
                const SizedBox(height: 6),
                Text(AppStrings.s("please_wait_a_moment"),
                    style: TextStyle(fontSize: 13, color: _kMuted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Image card ───────────────────────────────────────────────────────────────
class _ImageCard extends StatelessWidget {
  final dynamic image;
  final int index;
  final VoidCallback onRemove;

  const _ImageCard({
    Key? key,
    required this.image,
    required this.index,
    required this.onRemove,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Widget imageWidget;
    if (image is String) {
      imageWidget = Image.network(
        image as String,
        fit: BoxFit.cover,
        width: double.infinity, height: 180,
        errorBuilder: (_, __, ___) => Container(
          height: 180, color: kGrey200,
          child: const Icon(Icons.broken_image, color: kGrey, size: 40),
        ),
      );
    } else if (kIsWeb && image is Uint8List) {
      imageWidget = Image.memory(image as Uint8List,
          fit: BoxFit.cover, width: double.infinity, height: 180);
    } else {
      imageWidget = Image.file(image as File,
          fit: BoxFit.cover, width: double.infinity, height: 180);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      height: 180,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          imageWidget,
          // Gradient
          Positioned(
            bottom: 0, left: 0, right: 0, height: 56,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    kBlack.withOpacity(0.55),
                    kTransparent,
                  ],
                ),
              ),
            ),
          ),
          // Cover badge / drag handle
          Positioned(
            top: 10, left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: index == 0 ? _kPrimary : kBlack54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.drag_indicator_rounded,
                    color: kWhite, size: 14),
                const SizedBox(width: 4),
              Text(index == 0
                  ? AppStrings.s('ui_cover')
                  : AppStrings.s('ui_photo_number')
                      .replaceAll('{0}', '${index + 1}'),
                    style: const TextStyle(
                        color: kWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
          // Remove button
          Positioned(
            top: 8, right: 8,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                width: 30, height: 30,
                decoration: const BoxDecoration(
                    color: _kDanger, shape: BoxShape.circle),
                child: const Icon(Icons.close_rounded,
                    color: kWhite, size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Nav button ───────────────────────────────────────────────────────────────
class _NavBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isPrimary;
  final VoidCallback onTap;

  const _NavBtn({
    required this.label,
    required this.icon,
    required this.isPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (isPrimary) {
      return SizedBox(
        height: 52,
        child: ElevatedButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 18),
          label: Text(label),
          style: ElevatedButton.styleFrom(
            backgroundColor: _kPrimary,
            foregroundColor: kWhite,
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }
    return SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: _kPrimary,
          side: const BorderSide(color: _kBorder, width: 1.5),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(
              fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

// ─── Rental period toggle ─────────────────────────────────────────────────────
class _RentalPeriodToggle extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _RentalPeriodToggle(
      {required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kBorder),
      ),
      child: Row(
        children: ['Day', 'Month'].map((label) {
          final optVal = label.toLowerCase();
          final isSel  = value == optVal;
          return GestureDetector(
            onTap: () => onChanged(optVal),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.all(3),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: isSel ? _kPrimary : kTransparent,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Center(
                child: Text(label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isSel ? kWhite : _kMuted,
                    )),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ─── Field label helper ───────────────────────────────────────────────────────
class _FieldLabel extends StatelessWidget {
  final String text;
  final bool optional;
  const _FieldLabel(this.text, {this.optional = false});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Text(text,
          style: const TextStyle(
              fontSize: 13, fontWeight: FontWeight.w600, color: _kText)),
      if (optional) ...[
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: _kSurface,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: _kBorder),
          ),
          child: Text(AppStrings.s("optional"),
              style: TextStyle(
                  fontSize: 10, color: _kMuted, fontWeight: FontWeight.w500)),
        ),
      ],
    ]);
  }
}

// ─── Step meta ────────────────────────────────────────────────────────────────
class _StepMeta {
  final String label;
  final IconData icon;
  const _StepMeta(this.label, this.icon);
}
