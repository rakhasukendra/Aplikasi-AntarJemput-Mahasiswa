import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aplikasi_antarjemput_mahasiswa/models/ride_location.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/ride_request.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/trip.dart';
import 'package:aplikasi_antarjemput_mahasiswa/screens/passenger/passenger_home_tab.dart';
import 'package:aplikasi_antarjemput_mahasiswa/services/trip_repository.dart';

void main() {
  testWidgets(
    'tombol tambah penumpang di Langkah 2 tidak overflow di layar HP 360x800',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PassengerHomeTab(
              localMode: true,
              onOrderCreated: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Gerbang Utama Kampus Barat'));
      await tester.tap(find.text('Gerbang Utama Kampus Barat'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Stasiun Kampus'));
      await tester.tap(find.text('Stasiun Kampus'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Lanjut'));
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();

      expect(find.text('1 Orang'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(find.text('2 Orang'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'memilih shortcut lokasi langsung menyertakan koordinat tanpa meminta konfirmasi peta lagi',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakePassengerTripRepository();
      RideRequest? createdRequest;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PassengerHomeTab(
              passengerId: 'passenger-1',
              tripRepository: repo,
              onOrderCreated: (req) => createdRequest = req,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Perpustakaan Pusat'));
      await tester.tap(find.text('Perpustakaan Pusat'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Fakultas Teknik'));
      await tester.tap(find.text('Fakultas Teknik'));
      await tester.pumpAndSettle();

      expect(find.text('Jemput & tujuan dipilih'), findsOneWidget);

      await tester.ensureVisible(find.text('Lanjut'));
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Pesan jemput'));
      await tester.tap(find.text('Pesan jemput'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Pilih titik jemput dan tujuan melalui peta'),
        findsNothing,
      );
      expect(repo.createdDraft, isNotNull);
      expect(repo.createdDraft!.pickup.label, 'Perpustakaan Pusat');
      expect(repo.createdDraft!.destination.label, 'Fakultas Teknik');
      expect(createdRequest, isNotNull);
    },
  );

  testWidgets(
    'pesanan aktif tetap muncul di beranda penumpang dan bisa dibuka kembali',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final activeTrip = Trip(
        id: 'trip-psg-1',
        passengerId: 'passenger-1',
        driverId: 'driver-1',
        driverName: 'Pak Joko',
        pickup: const RideLocation(
          latitude: -7.558,
          longitude: 110.856,
          label: 'Perpustakaan Pusat',
        ),
        destination: const RideLocation(
          latitude: -7.560,
          longitude: 110.853,
          label: 'Fakultas Teknik',
        ),
        passengerCount: 1,
        status: TripStatus.accepted,
      );
      final repo = _FakePassengerTripRepository(trips: [activeTrip]);
      RideRequest? reopened;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PassengerHomeTab(
              passengerId: 'passenger-1',
              tripRepository: repo,
              onOrderCreated: (req) => reopened = req,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pesanan Aktif Anda'), findsOneWidget);
      expect(find.text('Driver menuju Anda'), findsOneWidget);
      expect(find.text('Driver: Pak Joko'), findsOneWidget);

      await tester.tap(find.text('Lacak Pesanan Aktif'));
      await tester.pumpAndSettle();

      expect(reopened, isNotNull);
      expect(reopened!.id, 'trip-psg-1');
    },
  );
}

class _FakePassengerTripRepository extends TripRepository {
  final List<Trip> trips;
  TripDraft? createdDraft;

  _FakePassengerTripRepository({this.trips = const []}) : super.unconfigured();

  @override
  bool get isConfigured => true;

  @override
  Stream<List<Trip>> passengerTrips(String passengerId) => Stream.value(trips);

  @override
  Future<String> createTrip(TripDraft draft) async {
    createdDraft = draft;
    return 'created-trip-1';
  }
}
