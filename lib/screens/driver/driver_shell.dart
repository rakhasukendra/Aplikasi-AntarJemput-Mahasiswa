import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/app_user.dart';
import '../../models/trip.dart';
import '../../services/driver_location_service.dart';
import '../../services/trip_repository.dart';
import 'available_trips_screen.dart';
import 'driver_history_tab.dart';

class DriverShell extends StatefulWidget {
  final AppUser user;
  final TripRepository? tripRepository;
  final DriverLocationService? locationService;

  const DriverShell({
    super.key,
    required this.user,
    this.tripRepository,
    this.locationService,
  });

  @override
  State<DriverShell> createState() => _DriverShellState();
}

class _DriverShellState extends State<DriverShell> {
  int _index = 0;
  static const _titles = ['Perjalanan', 'Riwayat'];

  late final bool _ownsLocationService = widget.locationService == null;
  late final DriverLocationService _locationService =
      widget.locationService ??
      (widget.tripRepository?.isConfigured == true && Firebase.apps.isNotEmpty
          ? DriverLocationService(firestore: FirebaseFirestore.instance)
          : DriverLocationService());

  StreamSubscription<List<Trip>>? _tripsSub;
  StreamSubscription<List<Trip>>? _driverTripsSub;
  final Set<String> _knownTripIds = {};
  final Map<String, int?> _knownRatings = {};
  bool _initialLoad = true;
  bool _initialDriverTripsLoad = true;
  int _pendingCount = 0;

  @override
  void initState() {
    super.initState();
    _subscribeToTrips();
    _subscribeToDriverTrips();
  }

  void _subscribeToTrips() {
    final repo = widget.tripRepository;
    if (repo == null || !repo.isConfigured) return;

    _tripsSub = repo.availableTrips().listen((trips) {
      if (!mounted) return;

      if (_initialLoad) {
        _knownTripIds.addAll(trips.map((t) => t.id));
        _initialLoad = false;
        setState(() => _pendingCount = trips.length);
        return;
      }

      // Deteksi trip baru yang masuk
      final newTrips =
          trips.where((t) => !_knownTripIds.contains(t.id)).toList();
      _knownTripIds.addAll(trips.map((t) => t.id));

      setState(() => _pendingCount = trips.length);

      for (final trip in newTrips) {
        _showNewOrderNotification(trip);
      }
    });
  }

  void _subscribeToDriverTrips() {
    final repo = widget.tripRepository;
    if (repo == null || !repo.isConfigured) return;

    _driverTripsSub = repo.driverTrips(widget.user.uid).listen((trips) {
      if (!mounted) return;

      _syncActiveTripLocation(trips);

      if (_initialDriverTripsLoad) {
        for (final t in trips) {
          _knownRatings[t.id] = t.rating;
        }
        _initialDriverTripsLoad = false;
        return;
      }

      for (final t in trips) {
        final oldRating = _knownRatings[t.id];
        _knownRatings[t.id] = t.rating;

        // Notifikasi ke driver jika ada rating baru masuk dari penumpang
        if (oldRating == null && t.rating != null) {
          _showRatingNotification(t);
        }
      }
    });
  }

  void _syncActiveTripLocation(List<Trip> trips) {
    if (!_locationService.isConfigured) return;
    final activeTrips = trips.where(
      (t) =>
          t.status == TripStatus.accepted ||
          t.status == TripStatus.arrived ||
          t.status == TripStatus.inProgress,
    );
    if (activeTrips.isNotEmpty) {
      final activeTrip = activeTrips.first;
      if (_locationService.activeTripId != activeTrip.id) {
        unawaited(
          _locationService
              .startPublishing(
                driverId: widget.user.uid,
                tripId: activeTrip.id,
              )
              .catchError((Object error) {
                debugPrint('Auto-start GPS failed: $error');
              }),
        );
      }
    } else if (_locationService.activeTripId != null) {
      unawaited(_locationService.stopPublishing(deleteLastLocation: true));
    }
  }

  void _showRatingNotification(Trip trip) {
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
                color: Colors.amber.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.star, color: Colors.amber, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '⭐ Penilaian Masuk (${trip.rating}/5 Bintang)!',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.white,
                    ),
                  ),
                  if (trip.ratingComment != null &&
                      trip.ratingComment!.isNotEmpty)
                    Text(
                      '"${trip.ratingComment}"',
                      style: const TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: Colors.white70,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'Lihat',
          textColor: Colors.amber,
          onPressed: () {
            setState(() => _index = 1); // Pindah ke tab Riwayat
          },
        ),
      ),
    );
  }

  void _showNewOrderNotification(Trip trip) {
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
                Icons.notifications_active,
                color: Colors.amber,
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
                    'Pesanan Baru Masuk! 🔔',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${trip.pickup.label} → ${trip.destination.label}',
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${trip.passengerCount} penumpang',
                    style: const TextStyle(fontSize: 11, color: Colors.white60),
                  ),
                ],
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'Lihat',
          textColor: Colors.amber,
          onPressed: () {
            setState(() => _index = 0);
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _tripsSub?.cancel();
    _driverTripsSub?.cancel();
    if (_ownsLocationService) {
      _locationService.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final repo = widget.tripRepository ?? const TripRepository.unconfigured();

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
        actions: [
          IconButton(
            tooltip: 'Keluar',
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          AvailableTripsScreen(
            user: widget.user,
            repository: repo,
            locationService: _locationService,
          ),
          DriverHistoryTab(
            driverId: widget.user.uid,
            driver: widget.user,
            repository: repo,
            locationService: _locationService,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _pendingCount > 0,
              label: Text('$_pendingCount'),
              child: const Icon(Icons.directions_car_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: _pendingCount > 0,
              label: Text('$_pendingCount'),
              child: const Icon(Icons.directions_car),
            ),
            label: 'Perjalanan',
          ),
          const NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Riwayat',
          ),
        ],
      ),
    );
  }
}
