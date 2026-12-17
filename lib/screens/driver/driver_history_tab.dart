import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/trip.dart';
import '../../services/driver_location_service.dart';
import '../../services/trip_repository.dart';
import '../../utils/format.dart';
import '../../widgets/driver_trip_pricing_box.dart';
import 'active_trip_screen.dart';
import 'driver_trip_map_screen.dart';

enum _DriverTripFilter { all, active, completed, cancelled }

/// Tab riwayat perjalanan driver — menampilkan semua trip yang pernah
/// ditangani oleh driver ini dengan filter kategori.
class DriverHistoryTab extends StatefulWidget {
  final String driverId;
  final AppUser? driver;
  final TripRepository repository;
  final DriverLocationService? locationService;

  const DriverHistoryTab({
    super.key,
    required this.driverId,
    this.driver,
    required this.repository,
    this.locationService,
  });

  @override
  State<DriverHistoryTab> createState() => _DriverHistoryTabState();
}

class _DriverHistoryTabState extends State<DriverHistoryTab> {
  _DriverTripFilter _filter = _DriverTripFilter.all;

  @override
  Widget build(BuildContext context) {
    if (!widget.repository.isConfigured) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Firebase belum disiapkan. Hubungkan Firebase untuk melihat riwayat perjalanan.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return StreamBuilder<List<Trip>>(
      stream: widget.repository.driverTrips(widget.driverId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Riwayat gagal dimuat. Periksa koneksi.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final trips = snapshot.data!;

        // Urutkan: perjalanan aktif duluan, lalu yang terbaru
        final sorted = [...trips]..sort((a, b) {
          final aActive = _isActive(a.status);
          final bActive = _isActive(b.status);
          if (aActive != bActive) return aActive ? -1 : 1;
          final aTime = a.updatedAt ?? a.createdAt ?? DateTime(0);
          final bTime = b.updatedAt ?? b.createdAt ?? DateTime(0);
          return bTime.compareTo(aTime);
        });

        final filtered = _applyFilter(sorted);
        final counts = _countByFilter(sorted);

        final ratedTrips = trips
            .map((t) => _effectiveRating(t))
            .whereType<int>()
            .toList();
        final double avgRating = ratedTrips.isEmpty
            ? 0.0
            : ratedTrips.reduce((a, b) => a + b) / ratedTrips.length;
        final int totalCompleted =
            trips.where((t) => t.status == TripStatus.completed).length;

        return Column(
          children: [
            _DriverRatingSummaryHeader(
              averageRating: avgRating,
              totalReviews: ratedTrips.length,
              totalCompleted: totalCompleted,
            ),
            _DriverFilterBar(
              selected: _filter,
              onChanged: (f) => setState(() => _filter = f),
              counts: counts,
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.two_wheeler_outlined,
                            size: 64,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _filter == _DriverTripFilter.all
                                ? 'Belum ada perjalanan yang ditangani'
                                : 'Tidak ada perjalanan di kategori ini',
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) => _TripCard(
                        trip: filtered[i],
                        driverId: widget.driverId,
                        driver: widget.driver,
                        repository: widget.repository,
                        locationService: widget.locationService,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  static int? _effectiveRating(Trip trip) =>
      trip.rating ?? (trip.status == TripStatus.completed ? 5 : null);

  static bool _isActive(TripStatus s) =>
      s == TripStatus.accepted ||
      s == TripStatus.arrived ||
      s == TripStatus.inProgress;

  List<Trip> _applyFilter(List<Trip> items) => switch (_filter) {
    _DriverTripFilter.all => items,
    _DriverTripFilter.active => items.where((t) => _isActive(t.status)).toList(),
    _DriverTripFilter.completed =>
      items.where((t) => t.status == TripStatus.completed).toList(),
    _DriverTripFilter.cancelled =>
      items.where((t) => t.status == TripStatus.cancelled).toList(),
  };

  Map<_DriverTripFilter, int> _countByFilter(List<Trip> items) => {
    _DriverTripFilter.all: items.length,
    _DriverTripFilter.active: items.where((t) => _isActive(t.status)).length,
    _DriverTripFilter.completed:
        items.where((t) => t.status == TripStatus.completed).length,
    _DriverTripFilter.cancelled:
        items.where((t) => t.status == TripStatus.cancelled).length,
  };
}

class _DriverFilterBar extends StatelessWidget {
  final _DriverTripFilter selected;
  final ValueChanged<_DriverTripFilter> onChanged;
  final Map<_DriverTripFilter, int> counts;

  const _DriverFilterBar({
    required this.selected,
    required this.onChanged,
    required this.counts,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            _chip(context, _DriverTripFilter.all, 'Semua'),
            const SizedBox(width: 8),
            _chip(context, _DriverTripFilter.active, 'Aktif'),
            const SizedBox(width: 8),
            _chip(context, _DriverTripFilter.completed, 'Selesai'),
            const SizedBox(width: 8),
            _chip(context, _DriverTripFilter.cancelled, 'Dibatalkan'),
          ],
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, _DriverTripFilter filter, String label) {
    final isSelected = selected == filter;
    final count = counts[filter] ?? 0;
    final colorScheme = Theme.of(context).colorScheme;
    return FilterChip(
      selected: isSelected,
      onSelected: (_) => onChanged(filter),
      label: Text('$label${count > 0 ? ' ($count)' : ''}'),
      selectedColor: colorScheme.primary.withValues(alpha: 0.15),
      checkmarkColor: colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected ? colorScheme.primary : colorScheme.onSurface,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
      side: BorderSide(
        color: isSelected ? colorScheme.primary : Colors.grey.shade300,
      ),
      showCheckmark: false,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _TripCard extends StatelessWidget {
  final Trip trip;
  final String driverId;
  final AppUser? driver;
  final TripRepository repository;
  final DriverLocationService? locationService;

  const _TripCard({
    required this.trip,
    required this.driverId,
    this.driver,
    required this.repository,
    this.locationService,
  });

  Color get _statusColor => switch (trip.status) {
    TripStatus.requested => Colors.orange,
    TripStatus.accepted => Colors.blue,
    TripStatus.arrived => Colors.indigo,
    TripStatus.inProgress => Colors.purple,
    TripStatus.completed => Colors.green,
    TripStatus.cancelled => Colors.grey,
  };

  String get _statusLabel => switch (trip.status) {
    TripStatus.requested => 'Menunggu',
    TripStatus.accepted => 'Menuju jemput',
    TripStatus.arrived => 'Tiba di jemput',
    TripStatus.inProgress => 'Dalam perjalanan',
    TripStatus.completed => 'Selesai',
    TripStatus.cancelled => 'Dibatalkan',
  };

  bool get _isActive =>
      trip.status == TripStatus.accepted ||
      trip.status == TripStatus.arrived ||
      trip.status == TripStatus.inProgress;

  int? get _effectiveTripRating =>
      trip.rating ?? (trip.status == TripStatus.completed ? 5 : null);

  @override
  Widget build(BuildContext context) {
    final dateTime = trip.scheduledAt ?? trip.createdAt ?? DateTime.now();
    final primary = Theme.of(context).colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: _isActive
            ? Border.all(
                color: Theme.of(context).colorScheme.secondary,
                width: 1.5,
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: tanggal + badge status
          Row(
            children: [
              Expanded(
                child: Text(
                  formatDateTime(dateTime),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _statusLabel,
                  style: TextStyle(
                    color: _statusColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Titik jemput
          Row(
            children: [
              Icon(Icons.location_on, size: 18, color: primary),
              const SizedBox(width: 8),
              Expanded(child: Text(trip.pickup.label)),
            ],
          ),
          const SizedBox(height: 6),

          // Tujuan
          Row(
            children: [
              Icon(
                Icons.flag,
                size: 18,
                color: Colors.green.shade700,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(trip.destination.label)),
            ],
          ),
          const SizedBox(height: 8),

          // Jumlah penumpang
          Text(
            '${trip.passengerCount} penumpang',
            style: const TextStyle(fontSize: 14, color: Colors.black87),
          ),
          DriverTripPricingBox(trip: trip),

          // Rating bintang dari penumpang (atau otomatis bintang 5 saat selesai)
          if (_effectiveTripRating case final rating?) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 1; i <= 5; i++)
                    Icon(
                      i <= rating ? Icons.star : Icons.star_border,
                      size: 15,
                      color: Colors.amber,
                    ),
                  const SizedBox(width: 6),
                  Text(
                    '$rating/5',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFB45309),
                    ),
                  ),
                  if (trip.ratingComment != null &&
                      trip.ratingComment!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '"${trip.ratingComment}"',
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: Colors.grey.shade700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          // Tombol lanjutkan & lihat peta — hanya untuk trip aktif
          if (_isActive) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      final activeDriver = driver ??
                          AppUser(
                            uid: driverId,
                            name: '',
                            nim: '',
                            email: '',
                            role: 'driver',
                          );
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => ActiveTripScreen(
                            tripId: trip.id,
                            driver: activeDriver,
                            repository: repository,
                            locationService: locationService,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Lanjutkan'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final service = locationService ??
                          (repository.isConfigured && Firebase.apps.isNotEmpty
                              ? DriverLocationService(
                                  firestore: FirebaseFirestore.instance,
                                )
                              : DriverLocationService());
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => DriverTripMapScreen(
                            tripId: trip.id,
                            driverId: driverId,
                            repository: repository,
                            locationService: service,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Lihat Peta'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ── Ringkasan Statistik Rating Driver ────────────────────────────────────────

class _DriverRatingSummaryHeader extends StatelessWidget {
  final double averageRating;
  final int totalReviews;
  final int totalCompleted;

  const _DriverRatingSummaryHeader({
    required this.averageRating,
    required this.totalReviews,
    required this.totalCompleted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E3A8A).withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star, color: Colors.amber, size: 22),
                  const SizedBox(width: 4),
                  Text(
                    totalReviews > 0 ? averageRating.toStringAsFixed(1) : '-',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              const Text(
                'Rating Driver',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
          Container(width: 1, height: 36, color: Colors.white24),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$totalReviews',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Total Ulasan',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
          Container(width: 1, height: 36, color: Colors.white24),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$totalCompleted',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Selesai Antar',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

