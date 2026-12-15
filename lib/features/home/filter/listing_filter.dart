// lib/features/home/models/listing_filter.dart
import 'dart:math' as math;

class ListingFilter {
  // Price
  final double? minPrice;
  final double? maxPrice;

  // Rental period
  final String? rentalPeriod; // 'day' | 'month' | null (both)

  // Houses only
  final int? minBedrooms;
  final int? minBathrooms;
  final String? propertyType;
  final String? furnishedStatus;
  final List<String> amenities;

  // Cars only
  final String? fuelType;
  final String? transmission;
  final String? carCategory;
  final int? maxMileage;
  final int? minYear;

  // Garages only
  final String? accessType;
  final List<String> garageFeatures;

  // ── Radius filter ──────────────────────────────────────────────────────────
  // centerLat/centerLng: the pin dropped on the mini-map
  // radiusKm: the chosen radius in kilometres (null = no radius filter)
  final double? radiusCenterLat;
  final double? radiusCenterLng;
  final double? radiusKm;

  const ListingFilter({
    this.minPrice,
    this.maxPrice,
    this.rentalPeriod,
    this.minBedrooms,
    this.minBathrooms,
    this.propertyType,
    this.furnishedStatus,
    this.amenities = const [],
    this.fuelType,
    this.transmission,
    this.carCategory,
    this.maxMileage,
    this.minYear,
    this.accessType,
    this.garageFeatures = const [],
    this.radiusCenterLat,
    this.radiusCenterLng,
    this.radiusKm,
  });

  // ── Haversine distance (km) ────────────────────────────────────────────────
  static double _haversineKm(
      double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    final dLat = _deg2rad(lat2 - lat1);
    final dLng = _deg2rad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_deg2rad(lat1)) *
            math.cos(_deg2rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _deg2rad(double deg) => deg * math.pi / 180;

  bool get isEmpty =>
      minPrice == null &&
          maxPrice == null &&
          rentalPeriod == null &&
          minBedrooms == null &&
          minBathrooms == null &&
          propertyType == null &&
          furnishedStatus == null &&
          amenities.isEmpty &&
          fuelType == null &&
          transmission == null &&
          carCategory == null &&
          maxMileage == null &&
          minYear == null &&
          accessType == null &&
          garageFeatures.isEmpty &&
          radiusKm == null;

  int get activeCount {
    int n = 0;
    if (minPrice != null || maxPrice != null) n++;
    if (rentalPeriod != null) n++;
    if (minBedrooms != null) n++;
    if (minBathrooms != null) n++;
    if (propertyType != null) n++;
    if (furnishedStatus != null) n++;
    if (amenities.isNotEmpty) n++;
    if (fuelType != null) n++;
    if (transmission != null) n++;
    if (carCategory != null) n++;
    if (maxMileage != null) n++;
    if (minYear != null) n++;
    if (accessType != null) n++;
    if (garageFeatures.isNotEmpty) n++;
    if (radiusKm != null) n++;
    return n;
  }

  /// Apply filter to a listing map.
  /// [lat] / [lng] are the listing's coordinates (needed for radius check).
  bool matches(Map<String, dynamic> listing,
      {double? lat, double? lng}) {
    final price = (listing['price'] as num?)?.toDouble() ?? 0;
    if (minPrice != null && price < minPrice!) return false;
    if (maxPrice != null && price > maxPrice!) return false;

    if (rentalPeriod != null &&
        listing['rentalPeriod'] != rentalPeriod) return false;

    // House
    if (minBedrooms != null) {
      final beds = (listing['bedrooms'] as num?)?.toInt() ?? 0;
      if (beds < minBedrooms!) return false;
    }
    if (minBathrooms != null) {
      final baths = (listing['bathrooms'] as num?)?.toInt() ?? 0;
      if (baths < minBathrooms!) return false;
    }
    if (propertyType != null &&
        listing['propertyType'] != propertyType) return false;
    if (furnishedStatus != null &&
        listing['furnishedStatus'] != furnishedStatus) return false;
    if (amenities.isNotEmpty) {
      final listingAmenities =
      List<String>.from(listing['amenities'] ?? []);
      if (!amenities.every((a) => listingAmenities.contains(a))) return false;
    }

    // Car
    if (fuelType != null && listing['fuelType'] != fuelType) return false;
    if (transmission != null &&
        listing['transmission'] != transmission) return false;
    if (carCategory != null &&
        listing['category'] != carCategory) return false;
    if (maxMileage != null) {
      final mileage = (listing['mileage'] as num?)?.toInt() ?? 0;
      if (mileage > maxMileage!) return false;
    }
    if (minYear != null) {
      final year = (listing['year'] as num?)?.toInt() ?? 0;
      if (year < minYear!) return false;
    }

    // Garage
    if (accessType != null &&
        listing['accessType'] != accessType) return false;
    if (garageFeatures.isNotEmpty) {
      final features = List<String>.from(listing['features'] ?? []);
      if (!garageFeatures.every((f) => features.contains(f))) return false;
    }

    // ── Radius ────────────────────────────────────────────────────────────
    if (radiusKm != null &&
        radiusCenterLat != null &&
        radiusCenterLng != null) {
      if (lat == null || lng == null) return false;
      final dist = _haversineKm(
          radiusCenterLat!, radiusCenterLng!, lat, lng);
      if (dist > radiusKm!) return false;
    }

    return true;
  }

  ListingFilter copyWith({
    double? minPrice,
    double? maxPrice,
    String? rentalPeriod,
    int? minBedrooms,
    int? minBathrooms,
    String? propertyType,
    String? furnishedStatus,
    List<String>? amenities,
    String? fuelType,
    String? transmission,
    String? carCategory,
    int? maxMileage,
    int? minYear,
    String? accessType,
    List<String>? garageFeatures,
    double? radiusCenterLat,
    double? radiusCenterLng,
    double? radiusKm,
    // clear flags
    // BUGFIX: minPrice/maxPrice previously had no clear flags, so calling
    // copyWith(minPrice: null) to clear the field silently kept the old
    // value because of the `minPrice ?? this.minPrice` fallback — Dart
    // can't tell "not passed" apart from "explicitly passed null" without
    // one of these. Added clearMinPrice/clearMaxPrice to fix it.
    bool clearMinPrice = false,
    bool clearMaxPrice = false,
    bool clearRentalPeriod = false,
    bool clearPropertyType = false,
    bool clearFurnishedStatus = false,
    bool clearFuelType = false,
    bool clearTransmission = false,
    bool clearCarCategory = false,
    bool clearMaxMileage = false,
    bool clearMinYear = false,
    bool clearAccessType = false,
    bool clearMinBedrooms = false,
    bool clearMinBathrooms = false,
    bool clearRadius = false,
  }) {
    return ListingFilter(
      minPrice: clearMinPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      rentalPeriod:
      clearRentalPeriod ? null : (rentalPeriod ?? this.rentalPeriod),
      minBedrooms:
      clearMinBedrooms ? null : (minBedrooms ?? this.minBedrooms),
      minBathrooms:
      clearMinBathrooms ? null : (minBathrooms ?? this.minBathrooms),
      propertyType:
      clearPropertyType ? null : (propertyType ?? this.propertyType),
      furnishedStatus: clearFurnishedStatus
          ? null
          : (furnishedStatus ?? this.furnishedStatus),
      amenities: amenities ?? this.amenities,
      fuelType: clearFuelType ? null : (fuelType ?? this.fuelType),
      transmission:
      clearTransmission ? null : (transmission ?? this.transmission),
      carCategory:
      clearCarCategory ? null : (carCategory ?? this.carCategory),
      maxMileage: clearMaxMileage ? null : (maxMileage ?? this.maxMileage),
      minYear: clearMinYear ? null : (minYear ?? this.minYear),
      accessType: clearAccessType ? null : (accessType ?? this.accessType),
      garageFeatures: garageFeatures ?? this.garageFeatures,
      radiusCenterLat:
      clearRadius ? null : (radiusCenterLat ?? this.radiusCenterLat),
      radiusCenterLng:
      clearRadius ? null : (radiusCenterLng ?? this.radiusCenterLng),
      radiusKm: clearRadius ? null : (radiusKm ?? this.radiusKm),
    );
  }

  static const empty = ListingFilter();
}