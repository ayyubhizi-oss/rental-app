import 'dart:convert';

import 'package:http/http.dart' as http;

/// A location suggestion shared by the home feed and map search.
class LocationSuggestion {
  final String displayName;
  final String toponym;
  final String adminName;
  final String country;
  final double lat;
  final double lng;
  final double zoom;

  const LocationSuggestion({
    required this.displayName,
    required this.toponym,
    required this.adminName,
    required this.country,
    required this.lat,
    required this.lng,
    required this.zoom,
  });

  String get label => toponym.isEmpty ? displayName : toponym;

  List<String> get keywords => <String>{
        if (toponym.trim().length > 1) toponym.trim().toLowerCase(),
        if (adminName.trim().length > 1) adminName.trim().toLowerCase(),
        if (country.trim().length > 1) country.trim().toLowerCase(),
      }.toList();

  /// Matches a listing using the same OR semantics as the map search.
  bool matchesListing(Map<String, dynamic> listing) => matchesFields(
        city: listing['city'],
        state: listing['state'],
        country: listing['country'],
      );

  bool matchesFields({Object? city, Object? state, Object? country}) {
    final fields = [city, state, country]
        .map((value) => value?.toString().toLowerCase() ?? '');
    return keywords.any((keyword) => fields.any((field) => field.contains(keyword)));
  }
}

/// GeoNames lookup used by both the home search and map search.
class LocationSearchService {
  static Future<List<LocationSuggestion>> search(String query) async {
    final uri = Uri.parse(
      'https://secure.geonames.org/searchJSON'
      '?q=${Uri.encodeComponent(query)}&maxRows=6&style=MEDIUM&username=ayoub4hizi',
    );
    final response = await http.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) return const [];

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return const [];
    final geonames = decoded['geonames'];
    if (geonames is! List) return const [];

    final results = <LocationSuggestion>[];
    for (final value in geonames) {
      if (value is! Map) continue;
      final lat = double.tryParse(value['lat']?.toString() ?? '');
      final lng = double.tryParse(value['lng']?.toString() ?? '');
      if (lat == null || lng == null) continue;

      final fcode = value['fcode']?.toString().toUpperCase() ?? '';
      final toponym = (value['toponymName'] ?? value['name'] ?? '').toString().trim();
      if (toponym.isEmpty) continue;
      final adminName = (value['adminName1'] ?? '').toString().trim();
      final country = (value['countryName'] ?? '').toString().trim();
      final parts = <String>[toponym];
      if (adminName.isNotEmpty && adminName != toponym) parts.add(adminName);
      if (country.isNotEmpty) parts.add(country);

      var zoom = 12.0;
      if (fcode == 'PCLI' || fcode.startsWith('PCL')) {
        zoom = 5.5;
      } else if (fcode.startsWith('ADM1')) {
        zoom = 8.0;
      } else if (fcode.startsWith('ADM2')) {
        zoom = 10.0;
      }

      results.add(LocationSuggestion(
        displayName: parts.join(', '),
        toponym: toponym,
        adminName: adminName,
        country: country,
        lat: lat,
        lng: lng,
        zoom: zoom,
      ));
    }
    return results;
  }
}
