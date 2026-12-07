import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aplikasi_antarjemput_mahasiswa/models/app_user.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/driver_location.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/ride_location.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/trip.dart';
import 'package:aplikasi_antarjemput_mahasiswa/screens/driver/driver_history_tab.dart';
import 'package:aplikasi_antarjemput_mahasiswa/screens/passenger/ride_list_tab.dart';
import 'package:aplikasi_antarjemput_mahasiswa/services/driver_location_service.dart';
import 'package:aplikasi_antarjemput_mahasiswa/services/trip_repository.dart';

class _FakeTripRepo extends TripRepository {
  final List<Trip> trips;
  _FakeTripRepo(this.trips) : super.unconfigured();

  @override
  bool get isConfigured => true;

  @override
  Stream<List<Trip>> driverTrips(String driverId) => Stream.value(trips);

  @override
  Stream<List<Trip>> passengerTrips(String passengerId) => Stream.value(trips);

  @override
  Stream<Trip?> watchTrip(String tripId) => Stream.value(
    trips.cast<Trip?>().firstWhere((t) => t?.id == tripId, orElse: () => null),
  );

  @override
  Stream<List<Trip>> availableTrips() => Stream.value(
    trips.where((t) => t.status == TripStatus.requested).toList(),
  );

  @override
  Future<void> submitRating(
    String tripId, {
    required int rating,
    String? comment,
  }) async {}
}

ThemeData _buildAppTheme() {
  const navy = Color(0xFF1E3A8A);
  const green = Color(0xFF78A632);
  const canvas = Color(0xFFF5F7FA);
  const surface = Color(0xFFFFFFFF);

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Roboto',
    colorScheme: ColorScheme.fromSeed(
      seedColor: navy,
      brightness: Brightness.light,
    ).copyWith(primary: navy, surface: surface, secondary: green),
    scaffoldBackgroundColor: canvas,
    appBarTheme: const AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: navy,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        color: navy,
        fontSize: 17,
        fontWeight: FontWeight.bold,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: green,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 46),
      ),
    ),
  );
}

void main() {
  const phoneSize = Size(400, 600);

  setUpAll(() async {
    const fontDir = r'C:\flutter\flutter_windows_3.47.9-stable\flutter\bin\cache\artifacts\material_fonts';

    final robotoLoader = FontLoader('Roboto');
    final robotoReg = await File('$fontDir\\roboto-regular.ttf').readAsBytes();
    final robotoBold = await File('$fontDir\\roboto-bold.ttf').readAsBytes();
    final robotoMed = await File('$fontDir\\roboto-medium.ttf').readAsBytes();
    robotoLoader.addFont(Future.value(ByteData.view(robotoReg.buffer)));
    robotoLoader.addFont(Future.value(ByteData.view(robotoBold.buffer)));
    robotoLoader.addFont(Future.value(ByteData.view(robotoMed.buffer)));
    await robotoLoader.load();

    final iconLoader = FontLoader('MaterialIcons');
    final iconBytes = await File('$fontDir\\materialicons-regular.otf').readAsBytes();
    iconLoader.addFont(Future.value(ByteData.view(iconBytes.buffer)));
    await iconLoader.load();
  });

  // 1. Rating & Review Driver (Dialog & Card)
  testWidgets('01_screen_rating_review', (tester) async {
    tester.view.physicalSize = phoneSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: _buildAppTheme(),
        home: Scaffold(
          appBar: AppBar(
            title: const Text('Pelacakan Perjalanan'),
            leading: const Icon(Icons.arrow_back),
          ),
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: Color(0xFFE8EEF5),
                          child: Icon(Icons.two_wheeler, color: Color(0xFF1E3A8A)),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Pak Joko (Driver)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              Text('Honda Vario • AD 4521 BZ', style: TextStyle(color: Colors.grey, fontSize: 11)),
                            ],
                          ),
                        ),
                        Chip(
                          label: Text('Selesai', style: TextStyle(color: Color(0xFF2E7D32), fontSize: 10, fontWeight: FontWeight.bold)),
                          backgroundColor: Color(0xFFE8F5E9),
                          padding: EdgeInsets.zero,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'Beri Nilai Pengemudi',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Bagaimana pengalaman perjalanan Anda?',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            5,
                            (index) => const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 3),
                              child: Icon(Icons.star, color: Colors.amber, size: 30),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Sangat Puas (5/5)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Color(0xFF78A632),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: TextEditingController(
                            text: 'Driver ramah, tepat waktu, dan berkendara aman!',
                          ),
                          maxLines: 2,
                          readOnly: true,
                          style: const TextStyle(fontSize: 11),
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                            ),
                            contentPadding: const EdgeInsets.all(10),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () {},
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF78A632),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            icon: const Icon(Icons.send, size: 14),
                            label: const Text('Kirim Penilaian', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {},
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1E3A8A),
                        side: const BorderSide(color: Color(0xFF1E3A8A), width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      icon: const Icon(Icons.home, size: 16),
                      label: const Text(
                        'Kembali ke Beranda',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/01_rating_review.png'));
  });

  // 2. Notifikasi In-App Real-time
  testWidgets('02_screen_in_app_notification', (tester) async {
    tester.view.physicalSize = phoneSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: _buildAppTheme(),
        home: Scaffold(
          appBar: AppBar(
            title: const Text('Antar Jemput Driver'),
            actions: [
              IconButton(onPressed: () {}, icon: const Icon(Icons.power_settings_new)),
            ],
          ),
          body: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 70),
                    const Text(
                      'Permintaan Penjemputan Aktif',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                    ),
                    const SizedBox(height: 10),
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Order #REQ-01', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A), fontSize: 12)),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(color: const Color(0xFFFFF3CD), borderRadius: BorderRadius.circular(6)),
                                  child: const Text('Baru', style: TextStyle(color: Color(0xFF856404), fontSize: 10, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                            const Divider(height: 16),
                            const Row(
                              children: [
                                Icon(Icons.my_location, color: Color(0xFF78A632), size: 16),
                                SizedBox(width: 8),
                                Text('Halte UNS Solo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            const Row(
                              children: [
                                Icon(Icons.location_on, color: Color(0xFFDC2626), size: 16),
                                SizedBox(width: 8),
                                Text('Gedung FMIPA UNS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              ],
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: () {},
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF78A632),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                ),
                                child: const Text('Terima Pesanan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 8,
                left: 12,
                right: 12,
                child: Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(12),
                  color: const Color(0xFF1E3A8A),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Color(0xFF2E54B8),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.notifications_active, color: Colors.amber, size: 20),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Pesanan Baru Masuk!',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                'Halte UNS → FMIPA (1 Penumpang)',
                                style: TextStyle(color: Colors.white70, fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios, color: Colors.white70, size: 12),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: 0,
            destinations: const [
              NavigationDestination(
                icon: Badge(
                  label: Text('1'),
                  child: Icon(Icons.directions_car),
                ),
                label: 'Perjalanan',
              ),
              NavigationDestination(
                icon: Icon(Icons.history_outlined),
                label: 'Riwayat',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/02_in_app_notification.png'));
  });

  // 3. Layar Perjalanan Aktif Driver
  testWidgets('03_screen_driver_active_trip', (tester) async {
    tester.view.physicalSize = phoneSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: _buildAppTheme(),
        home: Scaffold(
          appBar: AppBar(
            title: const Text('Perjalanan Aktif'),
            leading: const Icon(Icons.arrow_back),
            actions: [
              IconButton(onPressed: () {}, icon: const Icon(Icons.refresh)),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Status Perjalanan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0F2FE),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Text(
                                'Driver Menuju Lokasi',
                                style: TextStyle(color: Color(0xFF0369A1), fontWeight: FontWeight.bold, fontSize: 10),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.person, color: Color(0xFF1E3A8A), size: 18),
                            SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Ahmad Dhani (Mahasiswa)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                Text('NIM: K3524003 • 1 Penumpang', style: TextStyle(color: Colors.grey, fontSize: 10)),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.location_pin, color: Color(0xFF78A632), size: 18),
                            SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Jemput: Halte UNS', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11)),
                                  Text('Tujuan: Gedung FMIPA UNS', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  height: 110,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.map, size: 32, color: Color(0xFF64748B)),
                        SizedBox(height: 2),
                        Text('Peta Rute Interaktif (OpenStreetMap)', style: TextStyle(color: Color(0xFF475569), fontSize: 11, fontWeight: FontWeight.bold)),
                        Text('Jarak: 1.2 km • Estimasi: 4 menit', style: TextStyle(color: Color(0xFF64748B), fontSize: 10)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {},
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF78A632),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: const Icon(Icons.check_circle_outline, size: 16),
                    label: const Text('Saya Tiba di Titik Jemput', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1E3A8A),
                      side: const BorderSide(color: Color(0xFF1E3A8A), width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: const Icon(Icons.navigation_outlined, size: 16),
                    label: const Text('Buka Navigasi Rute', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/03_driver_active_trip.png'));
  });

  // 4. Riwayat Driver & Ringkasan Metrik Rating
  testWidgets('04_screen_driver_history', (tester) async {
    tester.view.physicalSize = phoneSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final trip = Trip(
      id: 'trip-h1',
      passengerId: 'p-1',
      driverId: 'driver-1',
      pickup: const RideLocation(latitude: -7.558, longitude: 110.856, label: 'Halte UNS'),
      destination: const RideLocation(latitude: -7.56, longitude: 110.86, label: 'Gedung FMIPA'),
      passengerCount: 1,
      status: TripStatus.completed,
      rating: 5,
      ratingComment: 'Perjalanan aman, driver sangat ramah!',
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    );

    final repo = _FakeTripRepo([trip]);

    await tester.pumpWidget(
      MaterialApp(
        theme: _buildAppTheme(),
        home: Scaffold(
          appBar: AppBar(title: const Text('Riwayat Pengemudi')),
          body: DriverHistoryTab(
            driverId: 'driver-1',
            repository: repo,
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: 1,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.directions_car_outlined), label: 'Perjalanan'),
              NavigationDestination(icon: Icon(Icons.history), label: 'Riwayat'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/04_driver_history.png'));
  });

  // 5. Riwayat Penumpang & Live Tracking
  testWidgets('05_screen_passenger_history', (tester) async {
    tester.view.physicalSize = phoneSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final trip1 = Trip(
      id: 'trip-p1',
      passengerId: 'pass-1',
      driverId: 'driver-1',
      driverName: 'Pak Joko (Driver)',
      pickup: const RideLocation(latitude: -7.558, longitude: 110.856, label: 'Halte UNS'),
      destination: const RideLocation(latitude: -7.56, longitude: 110.86, label: 'Gedung FMIPA'),
      passengerCount: 1,
      status: TripStatus.accepted,
      createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
    );

    final trip2 = Trip(
      id: 'trip-p2',
      passengerId: 'pass-1',
      driverId: 'driver-1',
      driverName: 'Pak Budi (Driver)',
      pickup: const RideLocation(latitude: -7.558, longitude: 110.856, label: 'Gerbang Depan UNS'),
      destination: const RideLocation(latitude: -7.56, longitude: 110.86, label: 'Fakultas Teknik'),
      passengerCount: 1,
      status: TripStatus.completed,
      rating: 5,
      ratingComment: 'Tepat waktu dan nyaman.',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    );

    final repo = _FakeTripRepo([trip1, trip2]);

    await tester.pumpWidget(
      MaterialApp(
        theme: _buildAppTheme(),
        home: Scaffold(
          appBar: AppBar(title: const Text('Riwayat Pesanan')),
          body: RideListTab(
            passengerId: 'pass-1',
            tripRepository: repo,
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: 1,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Beranda'),
              NavigationDestination(icon: Icon(Icons.history), label: 'Riwayat'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/05_passenger_history.png'));
  });

  // 6. Autentikasi Bersih (Tanpa Error)
  testWidgets('06_screen_auth_clean', (tester) async {
    tester.view.physicalSize = phoneSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: _buildAppTheme(),
        home: Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  const Icon(Icons.school, size: 48, color: Color(0xFF1E3A8A)),
                  const SizedBox(height: 6),
                  const Text(
                    'Antar Jemput Mahasiswa',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                  const Text(
                    'Perjalanan kampus, lebih mudah diatur.',
                    style: TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8EEF5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                'Masuk',
                                style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A), fontSize: 12),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: const Center(
                              child: Text(
                                'Daftar',
                                style: TextStyle(color: Colors.grey, fontSize: 12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: TextEditingController(text: 'driver@demo.com'),
                    readOnly: true,
                    style: const TextStyle(fontSize: 12),
                    decoration: InputDecoration(
                      labelText: 'Email kampus',
                      prefixIcon: const Icon(Icons.email_outlined, size: 18),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: TextEditingController(text: '••••••••'),
                    obscureText: true,
                    readOnly: true,
                    style: const TextStyle(fontSize: 12),
                    decoration: InputDecoration(
                      labelText: 'Kata sandi',
                      prefixIcon: const Icon(Icons.lock_outline, size: 18),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {},
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF78A632),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Masuk', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: Color(0xFF1D4ED8), size: 16),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Akun demo driver: driver@demo.com\nAkun demo penumpang: user@demo.com',
                            style: TextStyle(color: Color(0xFF1E40AF), fontSize: 10),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/06_auth_clean.png'));
  });
}
