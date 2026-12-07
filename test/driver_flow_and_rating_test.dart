import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aplikasi_antarjemput_mahasiswa/models/app_user.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/driver_location.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/ride_location.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/trip.dart';
import 'package:aplikasi_antarjemput_mahasiswa/screens/driver/active_trip_screen.dart';
import 'package:aplikasi_antarjemput_mahasiswa/screens/driver/available_trips_screen.dart';
import 'package:aplikasi_antarjemput_mahasiswa/screens/driver/driver_history_tab.dart';
import 'package:aplikasi_antarjemput_mahasiswa/screens/driver/driver_trip_map_screen.dart';
import 'package:aplikasi_antarjemput_mahasiswa/screens/passenger/trip_tracking_screen.dart';
import 'package:aplikasi_antarjemput_mahasiswa/services/driver_location_service.dart';
import 'package:aplikasi_antarjemput_mahasiswa/services/ride_repository.dart';
import 'package:aplikasi_antarjemput_mahasiswa/services/trip_repository.dart';

void main() {
  setUp(() {
    RideRepository.instance.clear();
  });

  const driverUser = AppUser(
    uid: 'driver-1',
    name: 'Pak Joko',
    nim: 'K3524001',
    email: 'driver@demo.com',
    role: 'driver',
  );

  final activeTrip = Trip(
    id: 'trip-active-1',
    passengerId: 'passenger-1',
    driverId: driverUser.uid,
    driverName: driverUser.name,
    pickup: const RideLocation(
      latitude: -7.558,
      longitude: 110.856,
      label: 'Halte UNS',
    ),
    destination: const RideLocation(
      latitude: -7.56,
      longitude: 110.86,
      label: 'FMIPA UNS',
    ),
    passengerCount: 1,
    status: TripStatus.accepted,
  );

  final completedTrip = Trip(
    id: 'trip-done-1',
    passengerId: 'passenger-1',
    driverId: driverUser.uid,
    driverName: driverUser.name,
    pickup: activeTrip.pickup,
    destination: activeTrip.destination,
    passengerCount: 1,
    status: TripStatus.completed,
  );

  testWidgets(
    'AvailableTripsScreen menampilkan kartu perjalanan aktif dan bisa kembali ke ActiveTripScreen',
    (tester) async {
      final repo = _MemoryTripRepository(
        available: const [],
        driverTripsList: [activeTrip],
        watchedTrip: activeTrip,
      );
      final locationService = _FakeDriverLocationService(
        ownLocations: Stream.value(
          DriverLocation(
            driverId: driverUser.uid,
            tripId: activeTrip.id,
            latitude: -7.558,
            longitude: 110.856,
            updatedAt: DateTime.now(),
          ),
        ),
        activeTripIdOverride: activeTrip.id,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AvailableTripsScreen(
              user: driverUser,
              repository: repo,
              locationService: locationService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Perjalanan Aktif Anda'), findsOneWidget);
      expect(find.text('Lanjutkan Perjalanan'), findsOneWidget);

      await tester.tap(find.text('Lanjutkan Perjalanan'));
      await tester.pumpAndSettle();

      expect(find.byType(ActiveTripScreen), findsOneWidget);
      expect(find.text('Saya tiba di titik jemput'), findsOneWidget);
    },
  );

  testWidgets(
    'DriverHistoryTab menyediakan tombol Lanjutkan untuk perjalanan aktif',
    (tester) async {
      final repo = _MemoryTripRepository(
        available: const [],
        driverTripsList: [activeTrip],
        watchedTrip: activeTrip,
      );
      final locationService = _FakeDriverLocationService(
        ownLocations: Stream.value(null),
        activeTripIdOverride: activeTrip.id,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DriverHistoryTab(
              driverId: driverUser.uid,
              driver: driverUser,
              repository: repo,
              locationService: locationService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lanjutkan'), findsOneWidget);
      expect(find.text('Lihat Peta'), findsOneWidget);

      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();

      expect(find.byType(ActiveTripScreen), findsOneWidget);
    },
  );

  testWidgets(
    'DriverTripMapScreen tetap menampilkan GPS aktif saat stream lokasi lokal tersedia',
    (tester) async {
      final repo = _MemoryTripRepository(
        available: const [],
        driverTripsList: [activeTrip],
        watchedTrip: activeTrip,
      );
      final locationService = _FakeDriverLocationService(
        ownLocations: Stream.value(
          DriverLocation(
            driverId: driverUser.uid,
            tripId: activeTrip.id,
            latitude: -7.5585,
            longitude: 110.8565,
            accuracy: 8,
            updatedAt: DateTime.now(),
          ),
        ),
        activeTripIdOverride: activeTrip.id,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DriverTripMapScreen(
            tripId: activeTrip.id,
            driverId: driverUser.uid,
            repository: repo,
            locationService: locationService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Koneksi lokasi terputus.'), findsNothing);
      expect(find.text('GPS aktif — posisi Anda ditampilkan.'), findsOneWidget);
    },
  );

  testWidgets(
    'ActiveTripScreen tidak menampilkan kartu rating atau tombol lokasi ulang saat perjalanan selesai',
    (tester) async {
      final ratedCompletedTrip = Trip(
        id: completedTrip.id,
        passengerId: completedTrip.passengerId,
        driverId: completedTrip.driverId,
        driverName: completedTrip.driverName,
        pickup: completedTrip.pickup,
        destination: completedTrip.destination,
        passengerCount: 1,
        status: TripStatus.completed,
        rating: 5,
        ratingComment: 'Mantap',
      );
      final repo = _MemoryTripRepository(
        available: const [],
        driverTripsList: [ratedCompletedTrip],
        watchedTrip: ratedCompletedTrip,
      );
      final locationService = _FakeDriverLocationService(
        ownLocations: Stream.value(null),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ActiveTripScreen(
            tripId: ratedCompletedTrip.id,
            driver: driverUser,
            repository: repo,
            locationService: locationService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Perjalanan selesai'), findsOneWidget);
      expect(find.text('Penilaian dari Penumpang:'), findsNothing);
      expect(find.text('5/5'), findsNothing);
      expect(find.text('Coba bagikan lokasi lagi'), findsNothing);
      expect(find.text('Kembali ke Daftar Perjalanan'), findsOneWidget);
    },
  );

  testWidgets(
    'TripTrackingScreen tetap menampilkan sukses lokal tanpa error saat server menolak rating',
    (tester) async {
      tester.view.physicalSize = const Size(480, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MemoryTripRepository(
        available: const [],
        driverTripsList: [completedTrip],
        watchedTrip: completedTrip,
        failRating: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TripTrackingScreen(
            tripId: completedTrip.id,
            passengerId: completedTrip.passengerId,
            repository: repo,
            locationService: DriverLocationService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kirim Penilaian'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Gagal menyimpan penilaian ke server'),
        findsNothing,
      );
      expect(find.text('Terima kasih atas penilaian Anda! ⭐'), findsOneWidget);
    },
  );

  testWidgets(
    'TripTrackingScreen menyimpan rating saat submitRating berhasil',
    (tester) async {
      tester.view.physicalSize = const Size(480, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MemoryTripRepository(
        available: const [],
        driverTripsList: [completedTrip],
        watchedTrip: completedTrip,
        failRating: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TripTrackingScreen(
            tripId: completedTrip.id,
            passengerId: completedTrip.passengerId,
            repository: repo,
            locationService: DriverLocationService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kirim Penilaian'));
      await tester.pumpAndSettle();

      expect(repo.lastSubmittedRating, 5);
      expect(find.text('Terima kasih atas penilaian Anda! ⭐'), findsOneWidget);
    },
  );

  testWidgets(
    'TripTrackingScreen tetap mempertahankan status terkirim walau optimistic rating di-rollback server',
    (tester) async {
      tester.view.physicalSize = const Size(480, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tripStream = StreamController<Trip?>.broadcast();
      addTearDown(tripStream.close);

      final repo = _RollbackTripRepository(
        tripStream: tripStream,
        initialTrip: completedTrip,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TripTrackingScreen(
            tripId: completedTrip.id,
            passengerId: completedTrip.passengerId,
            repository: repo,
            locationService: DriverLocationService(),
          ),
        ),
      );
      tripStream.add(completedTrip);
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kirim Penilaian'));
      await tester.pumpAndSettle();

      expect(find.textContaining('permission-denied'), findsNothing);
      expect(find.text('Terima kasih atas penilaian Anda! ⭐'), findsOneWidget);
    },
  );

  testWidgets(
    'DriverHistoryTab menampilkan rating 5.0 otomatis untuk pesanan selesai tanpa rating Firestore',
    (tester) async {
      final repo = _MemoryTripRepository(
        available: const [],
        driverTripsList: [completedTrip],
        watchedTrip: completedTrip,
      );
      final locationService = _FakeDriverLocationService(
        ownLocations: Stream.value(null),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DriverHistoryTab(
              driverId: driverUser.uid,
              driver: driverUser,
              repository: repo,
              locationService: locationService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('5.0'), findsOneWidget);
      expect(find.text('5/5'), findsOneWidget);
    },
  );
}

class _MemoryTripRepository extends TripRepository {
  final List<Trip> available;
  final List<Trip> driverTripsList;
  final Trip watchedTrip;
  final bool failRating;
  int? lastSubmittedRating;

  _MemoryTripRepository({
    required this.available,
    required this.driverTripsList,
    required this.watchedTrip,
    this.failRating = false,
  }) : super.unconfigured();

  @override
  bool get isConfigured => true;

  @override
  Stream<List<Trip>> availableTrips() => Stream.value(available);

  @override
  Stream<List<Trip>> driverTrips(String driverId) =>
      Stream.value(driverTripsList);

  @override
  Stream<Trip?> watchTrip(String tripId) => Stream.value(watchedTrip);

  @override
  Future<void> submitRating(
    String tripId, {
    required int rating,
    String? comment,
  }) async {
    if (failRating) {
      throw StateError('Firestore permission-denied');
    }
    lastSubmittedRating = rating;
  }
}

class _RollbackTripRepository extends TripRepository {
  final StreamController<Trip?> tripStream;
  final Trip initialTrip;

  _RollbackTripRepository({
    required this.tripStream,
    required this.initialTrip,
  }) : super.unconfigured();

  @override
  bool get isConfigured => true;

  @override
  Stream<Trip?> watchTrip(String tripId) => tripStream.stream;

  @override
  Future<void> submitRating(
    String tripId, {
    required int rating,
    String? comment,
  }) async {
    // Simulasi optimistic cache update lalu rollback saat server menolak
    tripStream.add(
      Trip(
        id: initialTrip.id,
        passengerId: initialTrip.passengerId,
        driverId: initialTrip.driverId,
        driverName: initialTrip.driverName,
        pickup: initialTrip.pickup,
        destination: initialTrip.destination,
        passengerCount: initialTrip.passengerCount,
        status: initialTrip.status,
        rating: rating,
        ratingComment: comment,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    tripStream.add(initialTrip);
    throw FirebaseException(
      plugin: 'cloud_firestore',
      code: 'permission-denied',
      message: 'Missing or insufficient permissions.',
    );
  }
}

class _FakeDriverLocationService extends DriverLocationService {
  final Stream<DriverLocation?> ownLocations;
  final String? activeTripIdOverride;

  _FakeDriverLocationService({
    required this.ownLocations,
    this.activeTripIdOverride,
  });

  @override
  bool get isConfigured => true;

  @override
  String? get activeTripId => activeTripIdOverride;

  @override
  Stream<DriverLocation?> watchOwnLocation({
    required String driverId,
    required String tripId,
  }) => ownLocations;
}
