import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aplikasi_antarjemput_mahasiswa/models/ride_request.dart';
import 'package:aplikasi_antarjemput_mahasiswa/screens/passenger/ride_list_tab.dart';
import 'package:aplikasi_antarjemput_mahasiswa/services/ride_repository.dart';

void main() {
  testWidgets('RideListTab menampilkan filter dan menyaring item sesuai status', (
    tester,
  ) async {
    // Reset data lokal
    final repo = RideRepository.instance;
    repo.clear();

    final req1 = RideRequest(
      id: 'req-1',
      pickup: 'Perpustakaan',
      destination: 'Stasiun',
      scheduledAt: DateTime.now(),
      passengerCount: 1,
      status: RideStatus.pending,
    );
    final req2 = RideRequest(
      id: 'req-2',
      pickup: 'Kantin',
      destination: 'Kos',
      scheduledAt: DateTime.now(),
      passengerCount: 2,
      status: RideStatus.completed,
    );
    repo.add(req1);
    repo.add(req2);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RideListTab(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default filter adalah "Semua" -> kedua pesanan harus tampil
    expect(find.text('Perpustakaan'), findsOneWidget);
    expect(find.text('Kantin'), findsOneWidget);

    // Tekan filter "Selesai"
    await tester.tap(find.textContaining('Selesai'));
    await tester.pumpAndSettle();

    // Hanya req2 (Kantin) yang tampil
    expect(find.text('Perpustakaan'), findsNothing);
    expect(find.text('Kantin'), findsOneWidget);

    // Tekan filter "Dibatalkan" -> harus kosong
    await tester.tap(find.textContaining('Dibatalkan'));
    await tester.pumpAndSettle();

    expect(find.text('Perpustakaan'), findsNothing);
    expect(find.text('Kantin'), findsNothing);
    expect(find.text('Tidak ada pesanan di kategori ini'), findsOneWidget);
  });
}
