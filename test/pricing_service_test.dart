import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:aplikasi_antarjemput_mahasiswa/models/app_user.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/pricing_config.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/ride_location.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/trip.dart';
import 'package:aplikasi_antarjemput_mahasiswa/screens/driver/available_trips_screen.dart';
import 'package:aplikasi_antarjemput_mahasiswa/screens/passenger/passenger_home_tab.dart';
import 'package:aplikasi_antarjemput_mahasiswa/services/pricing_service.dart';
import 'package:aplikasi_antarjemput_mahasiswa/services/trip_repository.dart';
import 'package:aplikasi_antarjemput_mahasiswa/utils/format.dart';

void main() {
  group('PricingService.calculateFare', () {
    test('sesuai seluruh contoh perhitungan tarif motor default', () {
      final cases = <int, int>{
        1000: 4000,
        2000: 5000,
        3000: 6500,
        5000: 9500,
        10000: 17000,
      };

      for (final entry in cases.entries) {
        final result = PricingService.calculateFare(
          distanceInMeters: entry.key,
        );
        expect(
          result.totalFare,
          entry.value,
          reason: 'Jarak ${entry.key} m harus menghasilkan Rp${entry.value}',
        );
      }

      final sample5Km = PricingService.calculateFare(distanceInMeters: 5000);
      expect(sample5Km.baseFare, 2000);
      expect(sample5Km.pricePerKm, 1500);
      expect(sample5Km.distanceFare, 7500);
      expect(sample5Km.commissionPercentage, 5);
      expect(sample5Km.commissionAmount, 475);
      expect(sample5Km.driverIncome, 9025);
    });

    test('pembulatan ke atas kelipatan Rp500 dan tarif minimum', () {
      // 0 m -> raw 2000 -> minimum 4000
      final zero = PricingService.calculateFare(distanceInMeters: 0);
      expect(zero.totalFare, 4000);

      // 2200 m -> 2000 + (2200 * 1500 ~/ 1000 = 3300) = 5300 -> ceil 500 = 5500
      final roundedUp = PricingService.calculateFare(distanceInMeters: 2200);
      expect(roundedUp.distanceFare, 3300);
      expect(roundedUp.totalFare, 5500);
      expect(roundedUp.commissionAmount, 275);
      expect(roundedUp.driverIncome, 5225);
    });

    test('formatRupiah dan formatDistance memformat sesuai standar aplikasi', () {
      expect(formatRupiah(4000), 'Rp4.000');
      expect(formatRupiah(9500), 'Rp9.500');
      expect(formatRupiah(475), 'Rp475');
      expect(formatRupiah(9025), 'Rp9.025');
      expect(formatDistance(850), '850 m');
      expect(formatDistance(5000), '5,0 km');
    });

    test('menggunakan jarak rute jalan OSRM daripada jarak garis lurus', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.host, 'router.project-osrm.org');
        return http.Response(
          jsonEncode({
            'code': 'Ok',
            'routes': [
              {'distance': 5000.0},
            ],
          }),
          200,
        );
      });

      final service = PricingService(httpClient: mockClient);
      final pricing = await service.estimateTripPricing(
        pickup: const RideLocation(
          latitude: -7.5608,
          longitude: 110.8543,
          label: 'Gerbang Kampus',
        ),
        destination: const RideLocation(
          latitude: -7.5588,
          longitude: 110.8570,
          label: 'Kantin Pusat',
        ),
      );

      expect(pricing.isEstimatedRoute, isFalse);
      expect(pricing.distanceInMeters, 5000);
      expect(pricing.totalFare, 9500);
      expect(pricing.commissionAmount, 475);
      expect(pricing.driverIncome, 9025);
    });

    test('pricingForTrip menjaga harga lama pesanan yang sudah tersimpan', () {
      const legacySnapshotTrip = Trip(
        id: 'trip-old',
        passengerId: 'p-1',
        driverId: null,
        pickup: RideLocation(latitude: -7.55, longitude: 110.85, label: 'A'),
        destination: RideLocation(
          latitude: -7.56,
          longitude: 110.86,
          label: 'B',
        ),
        passengerCount: 1,
        status: TripStatus.requested,
        distanceInMeters: 5000,
        baseFare: 1500,
        pricePerKm: 1000,
        totalFare: 6500,
        commissionPercentage: 5,
        commissionAmount: 325,
        driverIncome: 6175,
      );

      final pricing = PricingService.pricingForTrip(legacySnapshotTrip);
      expect(pricing, isNotNull);
      expect(pricing!.totalFare, 6500);
      expect(pricing.commissionAmount, 325);
      expect(pricing.driverIncome, 6175);

      const config = PricingConfig(baseFare: 3000, pricePerKm: 2500);
      expect(config.baseFare, 3000);
    });
  });

  group('Integrasi UI Pricing Passenger dan Driver', () {
    testWidgets(
      'PassengerHomeTab menampilkan rincian harga sebelum pemesanan dan menyimpan ke TripDraft',
      (tester) async {
        tester.view.physicalSize = const Size(420, 960);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = _RecordingTripRepository();
        final pricingService = PricingService(
          routeDistanceFetcher: (_, _) async => 5000,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PassengerHomeTab(
                passengerId: 'passenger-1',
                tripRepository: repo,
                pricingService: pricingService,
                onOrderCreated: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Gerbang Utama Kampus Barat'));
        await tester.tap(find.text('Gerbang Utama Kampus Barat'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Kantin Pusat'));
        await tester.tap(find.text('Kantin Pusat'));
        await tester.pumpAndSettle();

        // Sebelum lanjut maupun sebelum pesan, rincian harga harus muncul
        expect(find.text('5,0 km'), findsOneWidget);
        expect(find.text('Rp2.000'), findsOneWidget);
        expect(find.text('Rp7.500'), findsOneWidget);
        expect(find.text('Rp9.500'), findsOneWidget);

        await tester.ensureVisible(find.text('Lanjut'));
        await tester.tap(find.text('Lanjut'));
        await tester.pumpAndSettle();

        expect(find.text('Rp9.500'), findsOneWidget);

        await tester.ensureVisible(find.text('Pesan jemput'));
        await tester.tap(find.text('Pesan jemput'));
        await tester.pumpAndSettle();

        expect(repo.createdDraft, isNotNull);
        final savedPricing = repo.createdDraft!.pricing;
        expect(savedPricing, isNotNull);
        expect(savedPricing!.distanceInMeters, 5000);
        expect(savedPricing.baseFare, 2000);
        expect(savedPricing.pricePerKm, 1500);
        expect(savedPricing.totalFare, 9500);
        expect(savedPricing.commissionPercentage, 5);
        expect(savedPricing.commissionAmount, 475);
        expect(savedPricing.driverIncome, 9025);
      },
    );

    testWidgets(
      'AvailableTripsScreen menampilkan jarak, total harga, komisi 5%, dan pendapatan Driver sebelum mengambil pesanan',
      (tester) async {
        final trip = const Trip(
          id: 'trip-available-1',
          passengerId: 'passenger-1',
          driverId: null,
          pickup: RideLocation(
            latitude: -7.5608,
            longitude: 110.8543,
            label: 'Gerbang Utama Kampus Barat',
          ),
          destination: RideLocation(
            latitude: -7.5588,
            longitude: 110.8570,
            label: 'Kantin Pusat',
          ),
          passengerCount: 1,
          status: TripStatus.requested,
          distanceInMeters: 5000,
          baseFare: 2000,
          pricePerKm: 1500,
          totalFare: 9500,
          commissionPercentage: 5,
          commissionAmount: 475,
          driverIncome: 9025,
        );
        final repo = _RecordingTripRepository(available: [trip]);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AvailableTripsScreen(
                user: const AppUser(
                  uid: 'driver-1',
                  name: 'Pak Budi',
                  nim: 'K3524001',
                  email: 'driver@demo.com',
                  role: 'driver',
                ),
                repository: repo,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ambil'), findsOneWidget);
        expect(find.text('Jarak perjalanan'), findsOneWidget);
        expect(find.text('5,0 km'), findsOneWidget);
        expect(find.text('Total harga'), findsOneWidget);
        expect(find.text('Rp9.500'), findsOneWidget);
        expect(find.text('Komisi aplikasi (5%)'), findsOneWidget);
        expect(find.text('Rp475'), findsOneWidget);
        expect(find.text('Pendapatan Driver'), findsOneWidget);
        expect(find.text('Rp9.025'), findsOneWidget);
      },
    );
  });
}

class _RecordingTripRepository extends TripRepository {
  final List<Trip> available;
  TripDraft? createdDraft;

  _RecordingTripRepository({this.available = const []}) : super.unconfigured();

  @override
  bool get isConfigured => true;

  @override
  Stream<List<Trip>> availableTrips() => Stream.value(available);

  @override
  Stream<List<Trip>> driverTrips(String driverId) => Stream.value(const []);

  @override
  Stream<List<Trip>> passengerTrips(String passengerId) =>
      Stream.value(const []);

  @override
  Future<String> createTrip(TripDraft draft) async {
    createdDraft = draft;
    return 'trip-recorded-1';
  }
}
