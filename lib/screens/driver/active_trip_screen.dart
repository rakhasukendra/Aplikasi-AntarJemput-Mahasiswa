import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../models/app_user.dart';
import '../../models/trip.dart';
import '../../services/driver_location_service.dart';
import '../../services/trip_repository.dart';
import 'driver_trip_map_screen.dart';

class ActiveTripScreen extends StatefulWidget {
  final String tripId;
  final AppUser driver;
  final TripRepository repository;
  final DriverLocationService? locationService;

  const ActiveTripScreen({
    super.key,
    required this.tripId,
    required this.driver,
    required this.repository,
    this.locationService,
  });

  @override
  State<ActiveTripScreen> createState() => _ActiveTripScreenState();
}

class _ActiveTripScreenState extends State<ActiveTripScreen> {
  late final DriverLocationService _locationService =
      widget.locationService ?? DriverLocationService();
  String? _message;
  TripStatus? _lastPublishedStatus;
  bool _startingLocation = false;
  bool _locationAttempted = false;

  Future<void> _ensurePublishing() async {
    if (_startingLocation ||
        _lastPublishedStatus != null ||
        _locationAttempted) {
      return;
    }
    _locationAttempted = true;
    _startingLocation = true;
    try {
      await _locationService.startPublishing(
        driverId: widget.driver.uid,
        tripId: widget.tripId,
      );
      _lastPublishedStatus = TripStatus.accepted;
      if (mounted) setState(() => _message = 'Lokasi driver sedang dibagikan.');
    } on PermissionDeniedException {
      if (mounted) {
        setState(
          () => _message = 'Izin lokasi ditolak. Aktifkan izin lokasi untuk membagikan posisi.',
        );
      }
    } on LocationServiceDisabledException {
      if (mounted) {
        setState(() => _message = 'Aktifkan GPS untuk membagikan posisi.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Lokasi belum dapat dibagikan. Periksa koneksi dan konfigurasi.',
        );
      }
    } finally {
      _startingLocation = false;
    }
  }

  Future<void> _setStatus(TripStatus status) async {
    try {
      await widget.repository.updateTripStatus(widget.tripId, status);
      if (status == TripStatus.accepted ||
          status == TripStatus.arrived ||
          status == TripStatus.inProgress) {
        _lastPublishedStatus = status;
      } else {
        await _locationService.stopPublishing(deleteLastLocation: true);
        _lastPublishedStatus = null;
      }
      if (mounted) setState(() => _message = 'Status perjalanan diperbarui.');
    } on PermissionDeniedException {
      if (mounted) {
        setState(
          () => _message = 'Izin lokasi ditolak. Aktifkan izin lokasi untuk membagikan posisi.',
        );
      }
    } on LocationServiceDisabledException {
      if (mounted) {
        setState(() => _message = 'Aktifkan GPS untuk membagikan posisi.');
      }
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    }
  }

  @override
  void dispose() {
    _locationService.stopPublishing();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Trip?>(
    stream: widget.repository.watchTrip(widget.tripId),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Scaffold(
          body: Center(child: Text('Perjalanan gagal dimuat.')),
        );
      }
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final trip = snapshot.data;
      if (trip == null) {
        return const Scaffold(
          body: Center(child: Text('Perjalanan tidak ditemukan.')),
        );
      }
      if ((trip.status == TripStatus.accepted ||
              trip.status == TripStatus.arrived ||
              trip.status == TripStatus.inProgress) &&
          _lastPublishedStatus == null &&
          !_locationAttempted) {
        _ensurePublishing();
      }
      return Scaffold(
        appBar: AppBar(title: const Text('Perjalanan aktif')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Jemput: ${trip.pickup.label}'),
                    const SizedBox(height: 10),
                    Text('Tujuan: ${trip.destination.label}'),
                    const SizedBox(height: 12),
                    _StatusBadge(status: trip.status),
                  ],
                ),
              ),
            ),
            if (_message != null) ...[
              const SizedBox(height: 12),
              Text(_message!),
            ],
            const SizedBox(height: 12),
            if (trip.status == TripStatus.accepted)
              FilledButton(
                onPressed: () => _setStatus(TripStatus.arrived),
                child: const Text('Saya tiba di titik jemput'),
              ),
            if (trip.status == TripStatus.arrived)
              FilledButton(
                onPressed: () => _setStatus(TripStatus.inProgress),
                child: const Text('Mulai perjalanan'),
              ),
            if (trip.status == TripStatus.inProgress)
              FilledButton(
                onPressed: () => _setStatus(TripStatus.completed),
                child: const Text('Selesaikan perjalanan'),
              ),
            if (trip.status == TripStatus.accepted ||
                trip.status == TripStatus.arrived ||
                trip.status == TripStatus.inProgress)
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => DriverTripMapScreen(
                      tripId: widget.tripId,
                      driverId: widget.driver.uid,
                      repository: widget.repository,
                      locationService: _locationService,
                    ),
                  ),
                ),
                icon: const Icon(Icons.map_outlined),
                label: const Text('Lihat peta perjalanan'),
              ),
            if (_locationAttempted && _lastPublishedStatus == null)
              OutlinedButton.icon(
                onPressed: () {
                  _locationAttempted = false;
                  _ensurePublishing();
                },
                icon: const Icon(Icons.my_location),
                label: const Text('Coba bagikan lokasi lagi'),
              ),
            if (trip.status == TripStatus.accepted ||
                trip.status == TripStatus.arrived ||
                trip.status == TripStatus.inProgress)
              TextButton(
                onPressed: () => _setStatus(TripStatus.cancelled),
                child: const Text('Batalkan perjalanan'),
              ),
            if (trip.status == TripStatus.completed && trip.rating != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.amber.shade400, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.amber.withValues(alpha: 0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.star, color: Colors.amber, size: 20),
                        SizedBox(width: 6),
                        Text(
                          'Penilaian dari Penumpang:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (int i = 1; i <= 5; i++)
                          Icon(
                            i <= trip.rating! ? Icons.star : Icons.star_border,
                            color: Colors.amber,
                            size: 22,
                          ),
                        const SizedBox(width: 8),
                        Text(
                          '${trip.rating}/5',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                    if (trip.ratingComment != null &&
                        trip.ratingComment!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        '"${trip.ratingComment}"',
                        style: TextStyle(
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (trip.status == TripStatus.completed ||
                trip.status == TripStatus.cancelled) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.arrow_back),
                label: const Text(
                  'Kembali ke Daftar Perjalanan',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

// ── BUG-7 fix: label status bahasa Indonesia ─────────────────────────────────

class _StatusBadge extends StatelessWidget {
  final TripStatus status;
  const _StatusBadge({required this.status});

  static String _label(TripStatus s) => switch (s) {
    TripStatus.requested => 'Menunggu driver',
    TripStatus.accepted => 'Menuju titik jemput',
    TripStatus.arrived => 'Tiba di titik jemput',
    TripStatus.inProgress => 'Dalam perjalanan',
    TripStatus.completed => 'Perjalanan selesai',
    TripStatus.cancelled => 'Dibatalkan',
  };

  static Color _color(TripStatus s) => switch (s) {
    TripStatus.requested => Colors.orange,
    TripStatus.accepted => Colors.blue,
    TripStatus.arrived => Colors.indigo,
    TripStatus.inProgress => Colors.purple,
    TripStatus.completed => Colors.green,
    TripStatus.cancelled => Colors.grey,
  };

  @override
  Widget build(BuildContext context) {
    final color = _color(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 8, color: color),
          const SizedBox(width: 6),
          Text(
            _label(status),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
