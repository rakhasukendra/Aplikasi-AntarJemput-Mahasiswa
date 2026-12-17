import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/trip.dart';
import '../../services/driver_location_service.dart';
import '../../services/trip_repository.dart';
import '../../widgets/driver_trip_pricing_box.dart';
import 'active_trip_screen.dart';
import 'driver_trip_map_screen.dart';

class AvailableTripsScreen extends StatelessWidget {
  final AppUser user;
  final TripRepository repository;
  final DriverLocationService? locationService;

  const AvailableTripsScreen({
    super.key,
    required this.user,
    this.repository = const TripRepository.unconfigured(),
    this.locationService,
  });

  static bool _isActiveStatus(TripStatus status) =>
      status == TripStatus.accepted ||
      status == TripStatus.arrived ||
      status == TripStatus.inProgress;

  static String _statusLabel(TripStatus status) => switch (status) {
    TripStatus.requested => 'Menunggu',
    TripStatus.accepted => 'Menuju titik jemput',
    TripStatus.arrived => 'Tiba di titik jemput',
    TripStatus.inProgress => 'Dalam perjalanan',
    TripStatus.completed => 'Selesai',
    TripStatus.cancelled => 'Dibatalkan',
  };

  DriverLocationService _resolveLocationService() =>
      locationService ??
      (repository.isConfigured && Firebase.apps.isNotEmpty
          ? DriverLocationService(firestore: FirebaseFirestore.instance)
          : DriverLocationService());

  void _openActiveTrip(BuildContext context, String tripId) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ActiveTripScreen(
          tripId: tripId,
          driver: user,
          repository: repository,
          locationService: locationService,
        ),
      ),
    );
  }

  void _openTripMap(BuildContext context, String tripId) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => DriverTripMapScreen(
          tripId: tripId,
          driverId: user.uid,
          repository: repository,
          locationService: _resolveLocationService(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!repository.isConfigured) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Firebase belum disiapkan. Hubungkan Firebase untuk melihat pesanan yang tersedia.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return StreamBuilder<List<Trip>>(
      stream: repository.driverTrips(user.uid),
      builder: (context, driverSnapshot) {
        final activeTrips = (driverSnapshot.data ?? const <Trip>[])
            .where((t) => _isActiveStatus(t.status))
            .toList();

        return StreamBuilder<List<Trip>>(
          stream: repository.availableTrips(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(
                child: Text('Pesanan gagal dimuat. Coba lagi.'),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final available = snapshot.data!;

            if (available.isEmpty && activeTrips.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.inbox_outlined, size: 64, color: Colors.grey),
                    SizedBox(height: 8),
                    Text('Belum ada permintaan jemput.'),
                  ],
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (activeTrips.isNotEmpty) ...[
                  for (final activeTrip in activeTrips)
                    _ActiveTripBannerCard(
                      trip: activeTrip,
                      statusLabel: _statusLabel(activeTrip.status),
                      onResume: () => _openActiveTrip(context, activeTrip.id),
                      onOpenMap: () => _openTripMap(context, activeTrip.id),
                    ),
                  const SizedBox(height: 12),
                ],
                if (available.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inbox_outlined,
                          size: 56,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 8),
                        Text('Belum ada permintaan jemput baru.'),
                      ],
                    ),
                  )
                else ...[
                  if (activeTrips.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Permintaan jemput tersedia',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  for (final trip in available)
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${trip.pickup.label} → ${trip.destination.label}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${trip.passengerCount} penumpang',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                _AcceptButton(
                                  trip: trip,
                                  user: user,
                                  repository: repository,
                                  locationService: locationService,
                                ),
                              ],
                            ),
                            DriverTripPricingBox(
                              trip: trip,
                              showMissingNotice: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _ActiveTripBannerCard extends StatelessWidget {
  final Trip trip;
  final String statusLabel;
  final VoidCallback onResume;
  final VoidCallback onOpenMap;

  const _ActiveTripBannerCard({
    required this.trip,
    required this.statusLabel,
    required this.onResume,
    required this.onOpenMap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: const Color(0xFFF0F7EC),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.secondary, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.two_wheeler, color: colorScheme.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Perjalanan Aktif Anda',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      color: colorScheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${trip.pickup.label} → ${trip.destination.label}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              '${trip.passengerCount} penumpang',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            ),
            DriverTripPricingBox(trip: trip),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onResume,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Lanjutkan Perjalanan'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: onOpenMap,
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Peta'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── BUG-5 fix: stateful tombol dengan try-catch untuk race condition ──────────

class _AcceptButton extends StatefulWidget {
  final Trip trip;
  final AppUser user;
  final TripRepository repository;
  final DriverLocationService? locationService;

  const _AcceptButton({
    required this.trip,
    required this.user,
    required this.repository,
    this.locationService,
  });

  @override
  State<_AcceptButton> createState() => _AcceptButtonState();
}

class _AcceptButtonState extends State<_AcceptButton> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: _loading ? null : _accept,
      child: _loading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Text('Ambil'),
    );
  }

  Future<void> _accept() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      await widget.repository.acceptTrip(
        widget.trip.id,
        widget.user.uid,
        driverName: widget.user.name.trim().isEmpty
            ? 'Driver'
            : widget.user.name.trim(),
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ActiveTripScreen(
            tripId: widget.trip.id,
            driver: widget.user,
            repository: widget.repository,
            locationService: widget.locationService,
          ),
        ),
      );
    } on StateError catch (e) {
      // Race condition: pesanan sudah diambil driver lain
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: Colors.orange,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal mengambil pesanan. Periksa koneksi dan coba lagi.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}
