// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';
// lib/features/listings/add_listing_page.dart

import 'package:currency_picker/currency_picker.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show kIsWeb, Uint8List;
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'dart:convert';
import 'dart:io';

import 'widgets/basic_info_step.dart';
import 'widgets/details_step.dart';
import 'widgets/images_step.dart';
import 'widgets/listing_form_fields.dart';
import 'widgets/listing_step_progress.dart';

import '../../../translation/App Strings.dart';
const _kPrimary = kPrimary;
const _kTeal    = kTeal;
const _kBg      = kColorFFF6F5FF;

const _cloudName    = 'dq1ztkiqj';
const _uploadPreset = 'my_uploads';

class AddListingPage extends StatefulWidget {
  final String type;
  const AddListingPage({Key? key, required this.type}) : super(key: key);

  @override
  State<AddListingPage> createState() => _AddListingPageState();
}

class _AddListingPageState extends State<AddListingPage>
    with SingleTickerProviderStateMixin {

  final _formKey = GlobalKey<FormState>();
  final _picker  = ImagePicker();

  // ── FIX 1: One stable phone key, replaced only when country actually changes
  GlobalKey<PhoneFieldState> _phoneKey = GlobalKey<PhoneFieldState>();
  String _lastPhoneCountry = '';

  // Returns same key object if country unchanged, new key only when country changes
  GlobalKey<PhoneFieldState> get _stablePhoneKey {
    final current = _pinCountryCode.isNotEmpty ? _pinCountryCode : (userCountryCode ?? 'TN');
    if (current != _lastPhoneCountry) {
      _lastPhoneCountry = current;
      _phoneKey = GlobalKey<PhoneFieldState>();
    }
    return _phoneKey;
  }

  late AnimationController _fadeCtrl;
  late Animation<double>   _fadeAnim;

  int  _currentStep = 0;
  bool _isUploading = false;

  List<dynamic> _selectedImages = [];
  final List<int> _imageKeys    = [];
  int _imageKeyCounter          = 0;

  // ── Location ────────────────────────────────────────────────────────────────
  String? userCity, userState, userCountry, userCountryCode;

  double? _pickedLat;
  double? _pickedLng;
  String? _pickedAddress;
  String? _pickedStreetName;

  // ── FIX 2: _pinCountryCode drives BOTH currency and phone key
  // It gets set from GPS on open AND from map pin changes
  String _pinCountryCode = 'TN';

  // ── Basic fields ─────────────────────────────────────────────────────────────
  final _titleCtrl   = TextEditingController();
  final _descCtrl    = TextEditingController();
  final _priceCtrl   = TextEditingController();
  final _phoneCtrl   = TextEditingController();
  final _rueCtrl     = TextEditingController();
  String _rentalPeriod   = 'month';
  String _currency       = 'TND';
  String _currencySymbol = 'DT';

  // ── House ────────────────────────────────────────────────────────────────────
  String   _propertyType    = 'Apartment';
  String   _furnishedStatus = 'Unfurnished';
  final _bedroomsCtrl  = TextEditingController();
  final _bathroomsCtrl = TextEditingController();
  final _sqftCtrl      = TextEditingController();
  final _floorCtrl     = TextEditingController();

  // ── Availability — 'now' or 'scheduled' + optional date when scheduled ───────
  String    _availabilityMode = 'now';
  DateTime? _availabilityDate;

  List<String> _amenities = [];
  List<String> _utilities = [];
// ── Availability — 'now' or 'scheduled' + optional date when scheduled ───────


  // ── Roommate ─────────────────────────────────────────────────────────────────
  bool   _isRoommateListing    = false;
  final  _maleOccupantsCtrl    = TextEditingController();
  final  _femaleOccupantsCtrl  = TextEditingController();
  String _preferredRoommateGender = 'Any';
  // ── Car ──────────────────────────────────────────────────────────────────────
  final _makeModelCtrl = TextEditingController();
  final _yearCtrl      = TextEditingController();
  final _mileageCtrl   = TextEditingController();
  final _seatsCtrl     = TextEditingController();
  String _carCategory  = 'Sedan';
  String _carColor     = 'Black';
  String _fuelType     = 'Petrol';
  String _transmission = 'Manual';

  // ── Garage ───────────────────────────────────────────────────────────────────
  final _sizeCtrl     = TextEditingController();
  final _capacityCtrl = TextEditingController();
  String       _garageAccessType = 'Remote Control';
  List<String> _garageFeatures   = [];
  List<String> _garageUtilities  = [];

  // ── Country → currency map ───────────────────────────────────────────────────
  static const _countryCurrencyMap = {
    'TN': 'TND','DZ': 'DZD','MA': 'MAD','EG': 'EGP',
    'FR': 'EUR','DE': 'EUR','ES': 'EUR','IT': 'EUR',
    'GB': 'GBP','US': 'USD','CA': 'CAD','AU': 'AUD',
    'SA': 'SAR','AE': 'AED','TR': 'TRY','NG': 'NGN',
    'SN': 'XOF','CI': 'XOF','ML': 'XOF',
    'QA': 'QAR','KW': 'KWD','BH': 'BHD','OM': 'OMR',
    'JO': 'JOD','LB': 'LBP','IQ': 'IQD','LY': 'LYD',
    'SD': 'SDG','MR': 'MRU','DJ': 'DJF','KM': 'KMF',
    'JP': 'JPY','CN': 'CNY','IN': 'INR','BR': 'BRL',
    'MX': 'MXN','ZA': 'ZAR','CH': 'CHF','SE': 'SEK',
    'NO': 'NOK','DK': 'DKK','PL': 'PLN','RU': 'RUB',
  };
  static const _currencySymbolMap = {
    'TND':'DT','DZD':'DA','MAD':'MAD','EGP':'E£',
    'EUR':'€','GBP':'£','USD':'\$','CAD':'CA\$',
    'AUD':'A\$','SAR':'SR','AED':'AED','TRY':'₺',
    'NGN':'₦','XOF':'CFA','QAR':'QR','KWD':'KD',
    'BHD':'BD','OMR':'OMR','JOD':'JD','LBP':'L£',
    'IQD':'IQD','LYD':'LD','JPY':'¥','CNY':'¥',
    'INR':'₹','BRL':'R\$','MXN':'MX\$','ZAR':'R',
    'CHF':'Fr','RUB':'₽',
  };



  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
        duration: const Duration(milliseconds: 400), vsync: this);
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();

    // Load profile first, then auto-detect GPS
    _loadUserLocation().then((_) {
      _autoDetectOnOpen();
    });
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    for (final c in _allControllers) c.dispose();
    super.dispose();
  }

  List<TextEditingController> get _allControllers => [
    _titleCtrl, _descCtrl, _priceCtrl, _phoneCtrl, _rueCtrl,
    _bedroomsCtrl, _bathroomsCtrl, _sqftCtrl, _floorCtrl,
    _makeModelCtrl, _yearCtrl, _mileageCtrl, _seatsCtrl,
    _sizeCtrl, _capacityCtrl,
    _maleOccupantsCtrl, _femaleOccupantsCtrl,
  ];

  // ── Load profile city from SharedPreferences ──────────────────────────────
  Future<void> _loadUserLocation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final countryCode = prefs.getString('countryCode') ?? 'TN';
      final currency    = _countryCurrencyMap[countryCode] ?? 'TND';
      setState(() {
        userCity        = prefs.getString('city');
        userState       = prefs.getString('state');
        userCountry     = prefs.getString('country');
        userCountryCode = countryCode;
        // Set pin country to profile country as starting default
        _pinCountryCode = countryCode;
        _currency       = currency;
        _currencySymbol = _currencySymbolMap[currency] ?? currency;
      });
    } catch (e) { debugPrint('_loadUserLocation: $e'); }
  }

  // ── FIXED: Auto-detect GPS on page open ───────────────────────────────────
  // Now correctly updates _pinCountryCode AND userCountryCode so the
  // PhoneField key changes and the widget rebuilds with correct dial code
  Future<void> _autoDetectOnOpen() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return;

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 10),
      );
      if (!mounted) return;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('latitude', pos.latitude);
      await prefs.setDouble('longitude', pos.longitude);

      // Reverse geocode
      final res = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/reverse'
              '?lat=${pos.latitude}&lon=${pos.longitude}'
              '&format=json&addressdetails=1',
        ),
        headers: {'Accept-Language': 'en', 'User-Agent': 'HiziApp/1.0'},
      ).timeout(const Duration(seconds: 8));

      if (!mounted || res.statusCode != 200) return;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final a    = (data['address'] as Map<String, dynamic>?) ?? {};

      final street = _pickAddr(a, [
        'road','pedestrian','footway','path','cycleway',
        'track','service','neighbourhood','quarter'
      ]);

      final cc = (a['country_code'] as String? ?? '').toUpperCase();

      final locality = _pickAddr(a, ['city','town','village','municipality','county','state_district']);
      final suburb   = _pickAddr(a, ['suburb','district','city_district','quarter','neighbourhood']);
      final state    = (a['state'] as String? ?? '').trim();
      final parts    = <String>[];
      if (street.isNotEmpty) parts.add(street);
      if (suburb.isNotEmpty && suburb != street) parts.add(suburb);
      if (locality.isNotEmpty) parts.add(locality);
      if (state.isNotEmpty) parts.add(state);

      String address = '';
      if (parts.isNotEmpty) {
        address = parts.take(4).join(', ');
      } else {
        final raw = (data['display_name'] as String? ?? '').trim();
        address = raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).take(3).join(', ');
      }

      final currency = cc.isNotEmpty
          ? (_countryCurrencyMap[cc] ?? _currency)
          : _currency;
      final symbol = _currencySymbolMap[currency] ?? currency;

      if (!mounted) return;
      setState(() {
        // Set pin location
        _pickedLat        = double.parse(pos.latitude.toStringAsFixed(6));
        _pickedLng        = double.parse(pos.longitude.toStringAsFixed(6));
        _pickedAddress    = address.isNotEmpty ? address : null;
        _pickedStreetName = street.isNotEmpty ? street : null;

        // Pre-fill street field
        if (street.isNotEmpty && _rueCtrl.text.trim().isEmpty) {
          _rueCtrl.text = street;
        }

        if (cc.isNotEmpty) {
          // ── FIX 2: update BOTH _pinCountryCode AND userCountryCode ──────
          // _pinCountryCode drives _stablePhoneKey getter → new key → PhoneField rebuilds
          // userCountryCode is what BasicInfoStep passes as defaultCountryCode
          _pinCountryCode = cc;
          userCountryCode = cc; // ← THIS was missing before
          _currency       = currency;
          _currencySymbol = symbol;
        }
      });
    } catch (e) {
      debugPrint('_autoDetectOnOpen: $e');
    }
  }

  String _pickAddr(Map<String, dynamic> a, List<String> keys) {
    for (final k in keys) {
      final v = (a[k] as String? ?? '').trim();
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  // ── Image handling ────────────────────────────────────────────────────────
  Future<void> _pickImages() async {
    if (_selectedImages.length >= 6) {
      _snack('Maximum 6 images allowed', isError: false); return;
    }
    try {
      if (kIsWeb) {
        final XFile? f = await _picker.pickImage(
            source: ImageSource.gallery, imageQuality: 60,
            maxWidth: 1024, maxHeight: 1024);
        if (f == null || !mounted) return;
        final bytes = await f.readAsBytes();
        setState(() {
          if (_selectedImages.length < 6) {
            _selectedImages.add(bytes); _imageKeys.add(_imageKeyCounter++);
          }
        });
      } else {
        final files = await _picker.pickMultiImage(imageQuality: 65, maxWidth: 1024);
        if (files.isEmpty || !mounted) return;
        setState(() {
          for (final f in files) {
            if (_selectedImages.length < 6) {
              _selectedImages.add(File(f.path)); _imageKeys.add(_imageKeyCounter++);
            }
          }
        });
      }
    } catch (e) { _snack('Failed to pick image: $e', isError: true); }
  }

  void _removeImage(int i) => setState(() {
    _selectedImages.removeAt(i); _imageKeys.removeAt(i);
  });

  void _reorderImages(int oldI, int newI) {
    setState(() {
      if (newI > oldI) newI--;
      final img = _selectedImages.removeAt(oldI);
      _selectedImages.insert(newI, img);
      final key = _imageKeys.removeAt(oldI);
      _imageKeys.insert(newI, key);
    });
  }

  Future<List<String>> _uploadImages() async {
    final futures = _selectedImages.asMap().entries.map((e) async {
      final bytes = kIsWeb
          ? e.value as Uint8List
          : await (e.value as File).readAsBytes();
      final uri = Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload');
      final req = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = _uploadPreset
        ..fields['folder'] = 'listings'
        ..files.add(http.MultipartFile.fromBytes('file', bytes,
            filename: '${DateTime.now().millisecondsSinceEpoch}_${e.key}.jpg'));
      final res  = await req.send();
      final body = jsonDecode(await res.stream.bytesToString());
      if (res.statusCode != 200) throw Exception('Upload failed: ${body['error']}');
      return body['secure_url'] as String;
    });
    return Future.wait(futures);
  }

  Future<void> _submitListing() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _snack('Please fill all required fields', isError: true); return;
    }
    if (_selectedImages.isEmpty) {
      _snack('Please add at least one photo', isError: true); return;
    }
    if (userCity == null) {
      _snack('Location not found. Please restart the app.', isError: true); return;
    }

    setState(() => _isUploading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        _snack('Please login first', isError: true);
        setState(() => _isUploading = false); return;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Row(children: [
            SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(kWhite))),
            SizedBox(width: 12),
            Text(AppStrings.s("uploading_photos"), style: TextStyle(fontWeight: FontWeight.w600)),
          ]),
          backgroundColor: _kPrimary,
          duration: const Duration(minutes: 5),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }

      final imageUrls = await _uploadImages();
      if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();

      // ── FIX 3: read from _phoneKey (the current stable key), fallback to text
      final fullPhone = _phoneKey.currentState?.fullNumber ?? _phoneCtrl.text.trim();

      final data = <String, dynamic>{
        'userId':         user.uid,
        'userEmail':      user.email,
        'userName':       user.displayName ?? user.email?.split('@').first ?? 'Owner',
        'title':          _titleCtrl.text.trim(),
        'description':    _descCtrl.text.trim(),
        'price':          double.tryParse(_priceCtrl.text.trim()) ?? 0.0,
        'phone':          fullPhone,
        'address':        _pickedAddress ?? '',
        'street':         _rueCtrl.text.trim().isNotEmpty
            ? _rueCtrl.text.trim()
            : (_pickedStreetName ?? ''),
        'streetName':     _pickedStreetName ?? '',
        'latitude':       _pickedLat,
        'longitude':      _pickedLng,
        'images':         imageUrls,
        'city':           userCity,
        'state':          userState,
        'country':        userCountry,
        'type':           widget.type,
        'rentalPeriod':   _rentalPeriod,
        'currency':       _currency,
        'currencySymbol': _currencySymbol,
        'views':          0,
        'favoriteCount':  0,
        'isActive':       true,
        'createdAt':      FieldValue.serverTimestamp(),
      };

      data.removeWhere((_, v) => v == null || v == '');

      if (widget.type == 'houses') {
        data['propertyType'] = _propertyType;
        if (_furnishedStatus.isNotEmpty) data['furnishedStatus'] = _furnishedStatus;
        if (_bedroomsCtrl.text.trim().isNotEmpty)
          data['bedrooms']    = int.tryParse(_bedroomsCtrl.text.trim()) ?? 0;
        if (_bathroomsCtrl.text.trim().isNotEmpty)
          data['bathrooms']   = int.tryParse(_bathroomsCtrl.text.trim()) ?? 0;
        if (_sqftCtrl.text.trim().isNotEmpty)
          data['squareFeet']  = int.tryParse(_sqftCtrl.text.trim()) ?? 0;
        if (_floorCtrl.text.trim().isNotEmpty)
          data['floorNumber'] = int.tryParse(_floorCtrl.text.trim()) ?? 0;
        if (_amenities.isNotEmpty) data['amenities'] = _amenities;
        if (_utilities.isNotEmpty) data['utilities'] = _utilities;

        // ── Roommate info ──────────────────────────────────────────────────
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
        }

        // ── Availability: always store the mode; only store a date when scheduled
        data['availabilityMode'] = _availabilityMode; // 'now' or 'scheduled'
        if (_availabilityMode == 'scheduled' && _availabilityDate != null) {
          data['availabilityDate'] = Timestamp.fromDate(_availabilityDate!);
        }
      } else if (widget.type == 'cars') {
        data['makeModel'] = _makeModelCtrl.text.trim();
        data['seats']     = int.tryParse(_seatsCtrl.text.trim()) ?? 0;
        if (_carCategory.isNotEmpty)  data['category']     = _carCategory;
        if (_carColor.isNotEmpty)     data['color']        = _carColor;
        if (_yearCtrl.text.trim().isNotEmpty)
          data['year']    = int.tryParse(_yearCtrl.text.trim()) ?? 0;
        if (_mileageCtrl.text.trim().isNotEmpty)
          data['mileage'] = int.tryParse(_mileageCtrl.text.trim()) ?? 0;
        if (_fuelType.isNotEmpty)     data['fuelType']     = _fuelType;
        if (_transmission.isNotEmpty) data['transmission'] = _transmission;
      } else if (widget.type == 'garages') {
        data['capacity'] = int.tryParse(_capacityCtrl.text.trim()) ?? 1;
        if (_sizeCtrl.text.trim().isNotEmpty) data['size'] = _sizeCtrl.text.trim();
        if (_garageAccessType.isNotEmpty) data['accessType'] = _garageAccessType;
        if (_garageFeatures.isNotEmpty)   data['features']   = _garageFeatures;
        if (_garageUtilities.isNotEmpty)  data['utilities']  = _garageUtilities;
      }

      await FirebaseFirestore.instance.collection(widget.type).add(data);

      if (!mounted) return;
      setState(() => _isUploading = false);
      _snack('Listed in $userCity! 🎉', isError: false);
      await Future.delayed(const Duration(milliseconds: 1200));
      if (mounted) Navigator.pop(context);

    } catch (e, st) {
      if (!mounted) return;
      setState(() => _isUploading = false);
      debugPrint('AddListing error: $e\n$st');
      final msg = e.toString().contains('Upload failed')
          ? 'Photo upload failed. Check your connection.'
          : 'Could not save listing. Please try again.';
      _snack(msg, isError: true);
    }
  }

  bool get _rueRequired => widget.type == 'houses' || widget.type == 'cars';

  bool _validateStep0() {
    final baseOk = _titleCtrl.text.trim().isNotEmpty &&
        _descCtrl.text.trim().isNotEmpty &&
        _priceCtrl.text.trim().isNotEmpty &&
        _phoneCtrl.text.trim().isNotEmpty &&
        _pickedLat != null;
    final rueOk = !_rueRequired || _rueCtrl.text.trim().isNotEmpty;
    if (!baseOk || !rueOk) {
      _snack(
        _pickedLat == null ? 'Please pick a location on the map'
            : !rueOk        ? 'Street name is required'
            :                 'Please fill all required fields',
        isError: true,
      );
      return false;
    }
    return true;
  }

  bool _validateStep1() {
    if (widget.type == 'cars') {
      if (_makeModelCtrl.text.trim().isEmpty || _seatsCtrl.text.trim().isEmpty) {
        _snack('Make & Model and Seats are required', isError: true); return false;
      }
    }
    if (widget.type == 'garages') {
      if (_capacityCtrl.text.trim().isEmpty) {
        _snack('Capacity is required', isError: true); return false;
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
      backgroundColor: isError ? kColorFFEF4444 : kColorFF10B981,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  void _toggleAmenity(String v)       => setState(() => _amenities.contains(v)       ? _amenities.remove(v)       : _amenities.add(v));
  void _toggleUtility(String v)       => setState(() => _utilities.contains(v)       ? _utilities.remove(v)       : _utilities.add(v));
  void _toggleGarageFeature(String v) => setState(() => _garageFeatures.contains(v)  ? _garageFeatures.remove(v)  : _garageFeatures.add(v));
  void _toggleGarageUtility(String v) => setState(() => _garageUtilities.contains(v) ? _garageUtilities.remove(v) : _garageUtilities.add(v));

  Future<bool> _onWillPop() async {
    final hasData = _titleCtrl.text.isNotEmpty || _descCtrl.text.isNotEmpty || _selectedImages.isNotEmpty;
    if (!hasData) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(AppStrings.s("discard_listing"), style: TextStyle(fontWeight: FontWeight.w800)),
        content: Text(AppStrings.s("you_have_unsaved_changes_leave_without_sav")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(AppStrings.s("keep_editing"))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: kColorFFEF4444,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: Text(AppStrings.s("discard"), style: TextStyle(color: kWhite)),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  // ── FIXED: _applyCountry — single source of truth for country changes ────────
  // Called from both _autoDetectOnOpen and onLocationPicked callback
  void _applyCountry(String cc) {
    if (cc.isEmpty) return;
    final currency = _countryCurrencyMap[cc] ?? _currency;
    final symbol   = _currencySymbolMap[currency] ?? currency;
    // Both must update so _stablePhoneKey getter detects the change
    _pinCountryCode = cc;
    userCountryCode = cc;
    _currency       = currency;
    _currencySymbol = symbol;
  }

  @override
  Widget build(BuildContext context) {
    final typeLabel = widget.type[0].toUpperCase() + widget.type.substring(1, widget.type.length - 1);
    return Scaffold(
      backgroundColor: _kBg,
      body: WillPopScope(
        onWillPop: _onWillPop,
        child: _isUploading
            ? _UploadingOverlay(imageCount: _selectedImages.length, city: userCity)
            : Column(children: [
          _buildAppBar(typeLabel),
          Expanded(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  children: [
                    ListingStepProgress(currentStep: _currentStep),
                    const SizedBox(height: 24),
                    _buildStepCard(),
                  ],
                ),
              ),
            ),
          ),
          _buildNavBar(),
        ]),
      ),
    );
  }

  Widget _buildAppBar(String typeLabel) {
    return Container(
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              colors: [_kPrimary, _kTeal],
              begin: Alignment.centerLeft, end: Alignment.centerRight)),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: kWhite),
              onPressed: () async { if (await _onWillPop()) Navigator.pop(context); },
            ),
            Expanded(child: Text(AppStrings.s("add_0").replaceAll("{0}", "$typeLabel"),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kWhite, fontSize: 18,
                    fontWeight: FontWeight.w800, letterSpacing: -0.3))),
            const SizedBox(width: 48),
          ]),
        ),
      ),
    );
  }

  Widget _buildStepCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(
            color: _kPrimary.withOpacity(0.06),
            blurRadius: 24, offset: const Offset(0, 6))],
      ),
      child: _buildCurrentStep(),
    );
  }

  Widget _buildCurrentStep() {
    if (_currentStep == 0) {
      // ── FIX: _stablePhoneKey is stable between builds unless country changes
      // userCountryCode is now synced with GPS/pin country so it's correct
      final phoneKey = _stablePhoneKey;
      final countryForPhone = userCountryCode ?? 'TN';

      return BasicInfoStep(
        titleController:       _titleCtrl,
        descriptionController: _descCtrl,
        priceController:       _priceCtrl,
        phoneController:       _phoneCtrl,
        phoneFieldKey:         phoneKey,
        rueController:         _rueCtrl,
        listingType:           widget.type,
        rentalPeriod:          _rentalPeriod,
        onRentalPeriodChanged: (v) => setState(() => _rentalPeriod = v),
        userCity:              userCity,
        userState:             userState,
        userCountry:           userCountry,
        userCountryCode:       countryForPhone,
        selectedCurrency:      _currency,
        onCurrencyChanged: (code) {
          setState(() {
            _currency = code;
            final c = CurrencyService().findByCode(code);
            _currencySymbol = c?.symbol ?? code;
          });
        },
        pickedLat:     _pickedLat,
        pickedLng:     _pickedLng,
        pickedAddress: _pickedAddress,
        onLocationPicked: (lat, lng, addr, streetName, countryCode) {
          setState(() {
            _pickedLat        = lat == 0 ? null : lat;
            _pickedLng        = lng == 0 ? null : lng;
            _pickedAddress    = addr.isEmpty ? null : addr;
            _pickedStreetName = streetName.isEmpty ? null : streetName;

            if (lat == 0) {
              // User cleared the pin — revert to profile country
              _rueCtrl.clear();
              _applyCountry(userCountryCode ?? 'TN');
            } else if (countryCode.isNotEmpty) {
              // ── FIXED: use _applyCountry so both _pinCountryCode
              // and userCountryCode update → PhoneField key changes
              // → PhoneField rebuilds with correct dial code
              _applyCountry(countryCode);
            }

            // Pre-fill street if empty
            if (streetName.isNotEmpty && _rueCtrl.text.trim().isEmpty) {
              _rueCtrl.text = streetName;
            }
          });
        },
      );
    }

    if (_currentStep == 1) {
      return DetailsStep(
        type:                     widget.type,
        propertyType:             _propertyType,
        onPropertyTypeChanged:    (v) => setState(() => _propertyType = v!),
        furnishedStatus:          _furnishedStatus,
        onFurnishedStatusChanged: (v) => setState(() => _furnishedStatus = v!),
        bedroomsController:       _bedroomsCtrl,
        bathroomsController:      _bathroomsCtrl,
        squareFeetController:     _sqftCtrl,
        floorNumberController:    _floorCtrl,
        availabilityMode:         _availabilityMode,
        onAvailabilityModeChanged:(v) => setState(() => _availabilityMode = v),
        availabilityDate:         _availabilityDate,
        onAvailabilityDateChanged:(v) => setState(() => _availabilityDate = v),
        selectedAmenities:        _amenities,
        onAmenityToggle:          _toggleAmenity,
        selectedUtilities:        _utilities,
        onUtilityToggle:          _toggleUtility,
        makeModelController:      _makeModelCtrl,
        yearController:           _yearCtrl,
        mileageController:        _mileageCtrl,
        seatsController:          _seatsCtrl,
        carCategory:              _carCategory,
        onCarCategoryChanged:     (v) => setState(() => _carCategory = v!),
        carColor:                 _carColor,
        onCarColorChanged:        (v) => setState(() => _carColor = v!),
        fuelType:                 _fuelType,
        onFuelTypeChanged:        (v) => setState(() => _fuelType = v!),
        transmission:             _transmission,
        onTransmissionChanged:    (v) => setState(() => _transmission = v!),
        sizeController:           _sizeCtrl,
        capacityController:       _capacityCtrl,
        garageAccessType:         _garageAccessType,
        onGarageAccessTypeChanged:(v) => setState(() => _garageAccessType = v!),
        selectedGarageFeatures:   _garageFeatures,
        onGarageFeatureToggle:    _toggleGarageFeature,
        selectedGarageUtilities:  _garageUtilities,
        onGarageUtilityToggle:    _toggleGarageUtility,

        isRoommateListing:        _isRoommateListing,
        onRoommateListingChanged: (v) => setState(() => _isRoommateListing = v),
        maleOccupantsController:  _maleOccupantsCtrl,
        femaleOccupantsController:_femaleOccupantsCtrl,
        preferredRoommateGender:  _preferredRoommateGender,
        onPreferredRoommateGenderChanged: (v) => setState(() => _preferredRoommateGender = v!),
      );
    }

    return ImagesStep(
      images: _selectedImages, imageKeys: _imageKeys,
      onAddTapped: _pickImages, onRemove: _removeImage, onReorder: _reorderImages,
    );
  }

  Widget _buildNavBar() {
    final isFirst = _currentStep == 0;
    final isLast  = _currentStep == 2;
    return Container(
      decoration: BoxDecoration(color: kWhite,
          boxShadow: [BoxShadow(color: _kPrimary.withOpacity(0.08),
              blurRadius: 16, offset: const Offset(0, -4))]),
      child: SafeArea(top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(children: [
            if (!isFirst) ...[
              _NavBtn(label: AppStrings.s("back"), icon: Icons.arrow_back_rounded,
                  isPrimary: false, onTap: _prevStep),
              const SizedBox(width: 12),
            ],
            Expanded(child: _NavBtn(
              label: isLast ? 'Submit Listing' : 'Continue',
              icon:  isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
              isPrimary: true, onTap: _nextStep,
            )),
          ]),
        ),
      ),
    );
  }
}

class _NavBtn extends StatelessWidget {
  final String label; final IconData icon;
  final bool isPrimary; final VoidCallback onTap;
  const _NavBtn({required this.label, required this.icon,
    required this.isPrimary, required this.onTap});

  @override
  Widget build(BuildContext context) {
    if (isPrimary) {
      return SizedBox(height: 52,
          child: DecoratedBox(
            decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [kPrimary, kTeal],
                    begin: Alignment.centerLeft, end: Alignment.centerRight),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [BoxShadow(color: kPrimary.withOpacity(0.32),
                    blurRadius: 14, offset: const Offset(0, 4))]),
            child: Material(color: kTransparent, borderRadius: BorderRadius.circular(14),
                child: InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(
                      child: Text(label, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15,
                              fontWeight: FontWeight.w800, color: kWhite)),
                    ),
                    const SizedBox(width: 8),
                    Icon(icon, size: 18, color: kWhite),
                  ]),
                )),
          ));
    }
    return SizedBox(height: 52,
        child: OutlinedButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 18), label: Text(label),
          style: OutlinedButton.styleFrom(
            foregroundColor: kPrimary,
            side: const BorderSide(color: kDivider, width: 1.5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ));
  }
}

class _UploadingOverlay extends StatelessWidget {
  final int imageCount; final String? city;
  const _UploadingOverlay({required this.imageCount, required this.city});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kColorFFF6F5FF,
      body: SafeArea(child: Center(child: Container(
        margin: const EdgeInsets.all(32), padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(color: kWhite,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: kPrimary.withOpacity(0.10),
                blurRadius: 28, offset: const Offset(0, 8))]),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(alignment: Alignment.center, children: [
            SizedBox(width: 72, height: 72,
                child: CircularProgressIndicator(strokeWidth: 5,
                    valueColor: const AlwaysStoppedAnimation(kPrimary),
                    backgroundColor: kGrey100)),
            const Icon(Icons.cloud_upload_outlined, size: 32, color: kPrimary),
          ]),
          const SizedBox(height: 24),
          Text(AppStrings.s("creating_your_listing"),
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: kInk)),
          if (city != null) ...[
            const SizedBox(height: 6),
            Text(AppStrings.s("publishing_to_0").replaceAll("{0}", "$city"),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: kColorFF8B87A8)),
          ],
          const SizedBox(height: 16),
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                  color: kPrimary.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(8)),
              child: Text(imageCount == 1
                  ? AppStrings.s('ui_photo_uploading')
                  : AppStrings.s('ui_photos_uploading')
                      .replaceAll('{0}', '$imageCount'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                      color: kPrimary))),
        ]),
      ))),
    );
  }
}
