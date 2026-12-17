import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../models/pricing_config.dart';
import '../models/ride_location.dart';
import '../models/trip.dart';
import '../models/trip_pricing.dart';

typedef RouteDistanceFetcher =
    Future<int> Function(RideLocation pickup, RideLocation destination);

/// Satu service perhitungan harga dan pengambilan rute jalan raya agar
/// Passenger dan Driver selalu memakai rumus dan konfigurasi yang sama.
class PricingService {
  static const String _osrmRouteUrl =
      'https://router.project-osrm.org/route/v1/driving';

  final FirebaseFirestore? firestore;
  final http.Client? httpClient;
  final RouteDistanceFetcher? routeDistanceFetcher;

  const PricingService({
    this.firestore,
    this.httpClient,
    this.routeDistanceFetcher,
  });

  /// Rumus integer tunggal untuk menghitung tarif perjalanan:
  /// - Harga awal = baseFare + (distanceInMeters * pricePerKm) ~/ 1000
  /// - Harga setelah minimum = max(harga awal, minimumFare)
  /// - Pembulatan ke atas ke kelipatan roundingUnit (Rp500)
  /// - Komisi = (totalFare * commissionPercentage) ~/ 100
  /// - Pendapatan driver = totalFare - commissionAmount
  static TripPricing calculateFare({
    required int distanceInMeters,
    PricingConfig config = PricingConfig.defaultConfig,
    bool isEstimatedRoute = false,
  }) {
    final safeMeters = distanceInMeters < 0 ? 0 : distanceInMeters;
    final distanceFare = (safeMeters * config.pricePerKm) ~/ 1000;
    final rawFare = config.baseFare + distanceFare;
    final fareAfterMinimum = rawFare > config.minimumFare
        ? rawFare
        : config.minimumFare;
    final unit = config.roundingUnit > 0 ? config.roundingUnit : 500;
    final totalFare = ((fareAfterMinimum + unit - 1) ~/ unit) * unit;
    final commissionAmount = (totalFare * config.commissionPercentage) ~/ 100;
    final driverIncome = totalFare - commissionAmount;

    return TripPricing(
      distanceInMeters: safeMeters,
      baseFare: config.baseFare,
      pricePerKm: config.pricePerKm,
      distanceFare: distanceFare,
      totalFare: totalFare,
      commissionPercentage: config.commissionPercentage,
      commissionAmount: commissionAmount,
      driverIncome: driverIncome,
      isEstimatedRoute: isEstimatedRoute,
    );
  }

  /// Mengambil rincian harga tersimpan dari dokumen [Trip] agar pesanan lama
  /// tidak berubah ketika konfigurasi tarif diperbarui.
  static TripPricing? pricingForTrip(Trip trip) {
    final distanceInMeters = trip.distanceInMeters;
    final totalFare = trip.totalFare;
    final commissionAmount = trip.commissionAmount;
    final driverIncome = trip.driverIncome;

    if (distanceInMeters != null &&
        totalFare != null &&
        commissionAmount != null &&
        driverIncome != null) {
      final baseFare = trip.baseFare ?? PricingConfig.defaultConfig.baseFare;
      final pricePerKm =
          trip.pricePerKm ?? PricingConfig.defaultConfig.pricePerKm;
      final commissionPercentage =
          trip.commissionPercentage ??
          PricingConfig.defaultConfig.commissionPercentage;
      final distanceFare = (distanceInMeters * pricePerKm) ~/ 1000;

      return TripPricing(
        distanceInMeters: distanceInMeters,
        baseFare: baseFare,
        pricePerKm: pricePerKm,
        distanceFare: distanceFare,
        totalFare: totalFare,
        commissionPercentage: commissionPercentage,
        commissionAmount: commissionAmount,
        driverIncome: driverIncome,
      );
    }

    if (distanceInMeters != null) {
      return calculateFare(
        distanceInMeters: distanceInMeters,
        config: PricingConfig(
          baseFare: trip.baseFare ?? PricingConfig.defaultConfig.baseFare,
          pricePerKm: trip.pricePerKm ?? PricingConfig.defaultConfig.pricePerKm,
          commissionPercentage:
              trip.commissionPercentage ??
              PricingConfig.defaultConfig.commissionPercentage,
        ),
      );
    }

    return null;
  }

  /// Membaca konfigurasi tarif aktif dari collection `pricing_configs`.
  /// Jika belum tersedia atau gagal diakses, memakai konfigurasi default.
  Future<PricingConfig> fetchActiveConfig() async {
    final db = firestore;
    if (db == null) return PricingConfig.defaultConfig;

    try {
      final snapshot = await db
          .collection('pricing_configs')
          .where('isActive', isEqualTo: true)
          .limit(1)
          .get();
      if (snapshot.docs.isEmpty) {
        return PricingConfig.defaultConfig;
      }
      return PricingConfig.fromMap(snapshot.docs.first.data());
    } catch (error) {
      debugPrint('Gagal membaca pricing_configs, memakai default: $error');
      return PricingConfig.defaultConfig;
    }
  }

  /// Menghitung jarak rute jalan raya (OSRM) dalam meter.
  /// Jika layanan rute tidak dapat dijangkau, fallback memakai estimasi jalan
  /// agar pemesanan tetap dapat dilanjutkan.
  Future<({int distanceInMeters, bool isEstimated})> fetchRouteDistanceMeters({
    required RideLocation pickup,
    required RideLocation destination,
  }) async {
    if (pickup.latitude == destination.latitude &&
        pickup.longitude == destination.longitude) {
      return (distanceInMeters: 0, isEstimated: false);
    }

    if (routeDistanceFetcher != null) {
      final meters = await routeDistanceFetcher!(pickup, destination);
      return (distanceInMeters: meters < 0 ? 0 : meters, isEstimated: false);
    }

    final uri = Uri.parse(
      '$_osrmRouteUrl/${pickup.longitude},${pickup.latitude};'
      '${destination.longitude},${destination.latitude}?overview=false',
    );
    final client = httpClient ?? http.Client();
    final ownsClient = httpClient == null;

    try {
      final response = await client
          .get(uri)
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final routes = decoded['routes'];
          if (routes is List && routes.isNotEmpty) {
            final firstRoute = routes.first;
            if (firstRoute is Map<String, dynamic>) {
              final rawDistance = firstRoute['distance'];
              if (rawDistance is num) {
                return (
                  distanceInMeters: rawDistance.round(),
                  isEstimated: false,
                );
              }
            }
          }
        }
      }
    } catch (error) {
      debugPrint('Gagal mengambil jarak rute OSRM, memakai estimasi: $error');
    } finally {
      if (ownsClient) {
        client.close();
      }
    }

    final straightLineMeters = Geolocator.distanceBetween(
      pickup.latitude,
      pickup.longitude,
      destination.latitude,
      destination.longitude,
    );
    final estimatedRoadMeters = ((straightLineMeters * 13) / 10).round();
    return (distanceInMeters: estimatedRoadMeters, isEstimated: true);
  }

  /// Menghitung jarak rute dan rincian tarif lengkap untuk rute tertentu.
  Future<TripPricing> estimateTripPricing({
    required RideLocation pickup,
    required RideLocation destination,
  }) async {
    final configFuture = fetchActiveConfig();
    final distanceFuture = fetchRouteDistanceMeters(
      pickup: pickup,
      destination: destination,
    );
    final config = await configFuture;
    final route = await distanceFuture;
    return calculateFare(
      distanceInMeters: route.distanceInMeters,
      config: config,
      isEstimatedRoute: route.isEstimated,
    );
  }
}
