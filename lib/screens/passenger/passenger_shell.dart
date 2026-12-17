import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/app_user.dart';
import '../../models/ride_request.dart';
import '../../models/trip.dart';
import '../../services/driver_location_service.dart';
import '../../services/trip_repository.dart';

import 'passenger_home_tab.dart';
import 'ride_list_tab.dart';
import 'trip_tracking_screen.dart';
import 'local_ride_tracking_screen.dart';

class PassengerShell extends StatefulWidget {
  final AppUser? user;
  final TripRepository? tripRepository;
  final bool localMode;

  const PassengerShell({
    super.key,
    this.user,
    this.tripRepository,
    this.localMode = false,
  });

  @override
  State<PassengerShell> createState() => _PassengerShellState();
}

class _PassengerShellState extends State<PassengerShell> {
  static const _titles = ['Beranda', 'Riwayat'];
  int _index = 0;

  StreamSubscription<List<Trip>>? _tripsSub;
  final Map<String, TripStatus> _knownTripStatus = {};
  bool _initialLoad = true;

  @override
  void initState() {
    super.initState();
    _subscribeToTrips();
  }

  void _subscribeToTrips() {
    final repo = widget.tripRepository;
    final userId = widget.user?.uid;
    if (repo == null || !repo.isConfigured || userId == null) return;

    _tripsSub = repo.passengerTrips(userId).listen((trips) {
      if (!mounted) return;

      if (_initialLoad) {
        for (final t in trips) {
          _knownTripStatus[t.id] = t.status;
        }
        _initialLoad = false;
        return;
      }

      for (final trip in trips) {
        final oldStatus = _knownTripStatus[trip.id];
        _knownTripStatus[trip.id] = trip.status;

        // Notifikasi saat driver menerima pesanan
        if (oldStatus == TripStatus.requested &&
            trip.status == TripStatus.accepted) {
          _showTripAcceptedNotification(trip);
        } else if (oldStatus == TripStatus.accepted &&
            trip.status == TripStatus.arrived) {
          _showStatusNotification(
            title: 'Driver Tiba di Titik Jemput! 📍',
            message: 'Driver sudah sampai di ${trip.pickup.label}.',
            icon: Icons.place,
            color: Colors.indigo,
            trip: trip,
          );
        } else if (oldStatus == TripStatus.arrived &&
            trip.status == TripStatus.inProgress) {
          _showStatusNotification(
            title: 'Perjalanan Dimulai 🛵',
            message: 'Menuju ${trip.destination.label}. Selamat berkendara!',
            icon: Icons.two_wheeler,
            color: Colors.purple,
            trip: trip,
          );
        } else if (oldStatus == TripStatus.inProgress &&
            trip.status == TripStatus.completed) {
          _showStatusNotification(
            title: 'Perjalanan Selesai 🎉',
            message: 'Anda telah sampai di tujuan. Beri nilai driver Anda!',
            icon: Icons.check_circle,
            color: const Color(0xFF2E7D32),
            trip: trip,
            actionLabel: 'Beri Nilai',
          );
        }
      }
    });
  }

  void _showTripAcceptedNotification(Trip trip) {
    final driver =
        trip.driverName?.isNotEmpty == true ? trip.driverName! : 'Driver';
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: const Color(0xFF1E3A8A),
        duration: const Duration(seconds: 10),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.two_wheeler,
                color: Colors.greenAccent,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pesanan Diterima Driver! 🛵',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$driver sedang menuju ke titik jemput (${trip.pickup.label}).',
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'Lacak',
          textColor: Colors.greenAccent,
          onPressed: () {
            final req = RideRequest(
              id: trip.id,
              pickup: trip.pickup.label,
              destination: trip.destination.label,
              scheduledAt:
                  trip.scheduledAt ?? trip.createdAt ?? DateTime.now(),
              passengerCount: trip.passengerCount,
              pickupLocation: trip.pickup,
              destinationLocation: trip.destination,
              status: RideStatus.accepted,
            );
            _openTracking(req);
          },
        ),
      ),
    );
  }

  void _showStatusNotification({
    required String title,
    required String message,
    required IconData icon,
    required Color color,
    Trip? trip,
    String actionLabel = 'Lihat',
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: color,
        duration: const Duration(seconds: 8),
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
        action: trip != null
            ? SnackBarAction(
                label: actionLabel,
                textColor: Colors.white,
                onPressed: () {
                  final req = RideRequest(
                    id: trip.id,
                    pickup: trip.pickup.label,
                    destination: trip.destination.label,
                    scheduledAt:
                        trip.scheduledAt ?? trip.createdAt ?? DateTime.now(),
                    passengerCount: trip.passengerCount,
                    pickupLocation: trip.pickup,
                    destinationLocation: trip.destination,
                    distanceInMeters: trip.distanceInMeters,
                    baseFare: trip.baseFare,
                    pricePerKm: trip.pricePerKm,
                    totalFare: trip.totalFare,
                    commissionPercentage: trip.commissionPercentage,
                    commissionAmount: trip.commissionAmount,
                    driverIncome: trip.driverIncome,
                    rating: trip.rating,
                    ratingComment: trip.ratingComment,
                    status: trip.status == TripStatus.completed
                        ? RideStatus.completed
                        : RideStatus.accepted,
                  );
                  _openTracking(req);
                },
              )
            : null,
      ),
    );
  }

  @override
  void dispose() {
    _tripsSub?.cancel();
    super.dispose();
  }

  void _openTracking(RideRequest request) {
    final repository = widget.tripRepository;
    final userId = widget.user?.uid;
    final hasRoute =
        request.pickupLocation != null && request.destinationLocation != null;

    final Widget screen;
    if (repository?.isConfigured == true && userId != null && hasRoute) {
      screen = TripTrackingScreen(
        tripId: request.id,
        passengerId: userId,
        repository: repository!,
        locationService: DriverLocationService(
          firestore: FirebaseFirestore.instance,
        ),
      );
    } else {
      final message = repository?.isConfigured != true || widget.localMode
          ? 'Mode lokal: pesanan tidak dikirim ke driver, jadi lokasi driver belum tersedia.'
          : userId == null
          ? 'Akun penumpang diperlukan untuk membuka pelacakan perjalanan.'
          : 'Titik jemput dan tujuan dari peta diperlukan untuk melacak perjalanan.';
      screen = LocalRideTrackingScreen(request: request, message: message);
    }

    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.two_wheeler, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Text(
              _titles[_index],
              style: TextStyle(color: primary, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: widget.user == null
            ? null
            : [
                IconButton(
                  tooltip: 'Keluar',
                  onPressed: () => FirebaseAuth.instance.signOut(),
                  icon: const Icon(Icons.logout),
                ),
              ],
      ),
      // IndexedStack menjaga isi form tetap ada saat pindah tab.
      body: IndexedStack(
        index: _index,
        children: [
          PassengerHomeTab(
            localMode: widget.localMode,
            passengerId: widget.user?.uid,
            tripRepository: widget.tripRepository,
            onOrderCreated: _openTracking,
          ),
          RideListTab(
            passengerId: widget.user?.uid,
            tripRepository: widget.tripRepository,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Riwayat',
          ),
        ],
      ),
    );
  }
}
