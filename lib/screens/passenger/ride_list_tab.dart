import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/ride_request.dart';
import '../../models/trip.dart';
import '../../services/ride_repository.dart';
import '../../utils/format.dart';
import '../../services/trip_repository.dart';
import '../../services/driver_location_service.dart';
import 'trip_tracking_screen.dart';

class RideListTab extends StatefulWidget {
  final String? passengerId;
  final TripRepository? tripRepository;

  const RideListTab({super.key, this.passengerId, this.tripRepository});

  @override
  State<RideListTab> createState() => _RideListTabState();
}

class _RideListTabState extends State<RideListTab> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final repo = RideRepository.instance;

    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final localItems = repo.items;
        if (widget.passengerId == null ||
            widget.tripRepository?.isConfigured != true) {
          return _scaffold(localItems);
        }
        return StreamBuilder<List<Trip>>(
          stream: widget.tripRepository!.passengerTrips(widget.passengerId!),
          builder: (context, snapshot) {
            final byId = {for (final item in localItems) item.id: item};
            for (final trip in snapshot.data ?? const <Trip>[]) {
              final existingLocal = byId[trip.id];
              byId[trip.id] = RideRequest(
                id: trip.id,
                pickup: trip.pickup.label,
                destination: trip.destination.label,
                scheduledAt:
                    trip.scheduledAt ?? trip.createdAt ?? DateTime.now(),
                passengerCount: trip.passengerCount,
                pickupLocation: trip.pickup,
                destinationLocation: trip.destination,
                distanceInMeters:
                    trip.distanceInMeters ?? existingLocal?.distanceInMeters,
                baseFare: trip.baseFare ?? existingLocal?.baseFare,
                pricePerKm: trip.pricePerKm ?? existingLocal?.pricePerKm,
                totalFare: trip.totalFare ?? existingLocal?.totalFare,
                commissionPercentage:
                    trip.commissionPercentage ??
                    existingLocal?.commissionPercentage,
                commissionAmount:
                    trip.commissionAmount ?? existingLocal?.commissionAmount,
                driverIncome: trip.driverIncome ?? existingLocal?.driverIncome,
                rating: trip.rating ?? existingLocal?.rating,
                ratingComment:
                    trip.ratingComment ?? existingLocal?.ratingComment,
                status: switch (trip.status) {
                  TripStatus.requested => RideStatus.pending,
                  TripStatus.accepted ||
                  TripStatus.arrived ||
                  TripStatus.inProgress =>
                    RideStatus.accepted,
                  TripStatus.completed => RideStatus.completed,
                  TripStatus.cancelled => RideStatus.cancelled,
                },
              );
            }
            if (snapshot.hasError && byId.isEmpty) {
              return const Center(
                child: Text('Riwayat gagal dimuat. Periksa koneksi.'),
              );
            }
            return _scaffold(byId.values.toList());
          },
        );
      },
    );
  }

  Widget _scaffold(List<RideRequest> allItems) {
    final filtered = _applyFilter(allItems);
    return Column(
      children: [
        _FilterBar(
          selected: _filter,
          onChanged: (f) => setState(() => _filter = f),
          counts: _countByFilter(allItems),
        ),
        Expanded(child: _list(filtered)),
      ],
    );
  }

  List<RideRequest> _applyFilter(List<RideRequest> items) => switch (_filter) {
    _Filter.all => items,
    _Filter.active =>
      items
          .where((r) => r.status == RideStatus.pending ||
              r.status == RideStatus.accepted)
          .toList(),
    _Filter.completed =>
      items.where((r) => r.status == RideStatus.completed).toList(),
    _Filter.cancelled =>
      items.where((r) => r.status == RideStatus.cancelled).toList(),
  };

  Map<_Filter, int> _countByFilter(List<RideRequest> items) => {
    _Filter.all: items.length,
    _Filter.active: items
        .where((r) =>
            r.status == RideStatus.pending || r.status == RideStatus.accepted)
        .length,
    _Filter.completed:
        items.where((r) => r.status == RideStatus.completed).length,
    _Filter.cancelled:
        items.where((r) => r.status == RideStatus.cancelled).length,
  };

  Widget _list(List<RideRequest> items) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.directions_car_outlined, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              _filter == _Filter.all
                  ? 'Belum ada pesanan'
                  : 'Tidak ada pesanan di kategori ini',
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) => _RideCard(
        request: items[i],
        passengerId: widget.passengerId,
        tripRepository: widget.tripRepository,
      ),
    );
  }
}

// ── Filter enum ──────────────────────────────────────────────────────────────

enum _Filter { all, active, completed, cancelled }

class _FilterBar extends StatelessWidget {
  final _Filter selected;
  final ValueChanged<_Filter> onChanged;
  final Map<_Filter, int> counts;

  const _FilterBar({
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
            _chip(context, _Filter.all, 'Semua'),
            const SizedBox(width: 8),
            _chip(context, _Filter.active, 'Aktif'),
            const SizedBox(width: 8),
            _chip(context, _Filter.completed, 'Selesai'),
            const SizedBox(width: 8),
            _chip(context, _Filter.cancelled, 'Dibatalkan'),
          ],
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, _Filter filter, String label) {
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

// ── Card pesanan ──────────────────────────────────────────────────────────────

class _RideCard extends StatelessWidget {
  final RideRequest request;
  final String? passengerId;
  final TripRepository? tripRepository;
  const _RideCard({
    required this.request,
    this.passengerId,
    this.tripRepository,
  });

  Color get _statusColor => switch (request.status) {
    RideStatus.pending => Colors.orange,
    RideStatus.accepted => Colors.blue,
    RideStatus.completed => Colors.green,
    RideStatus.cancelled => Colors.grey,
  };

  Future<void> _cancel(BuildContext context) async {
    try {
      if (tripRepository?.isConfigured == true &&
          passengerId != null &&
          request.pickupLocation != null &&
          request.destinationLocation != null) {
        await tripRepository!.updateTripStatus(
          request.id,
          TripStatus.cancelled,
        );
      }
      RideRepository.instance.updateStatus(request.id, RideStatus.cancelled);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pesanan belum dapat dibatalkan. Coba lagi.'),
          ),
        );
      }
    }
  }

  // Tampilkan tombol lacak untuk pesanan yang masih menunggu maupun diterima
  bool get _canTrack =>
      passengerId != null &&
      tripRepository?.isConfigured == true &&
      request.pickupLocation != null &&
      request.destinationLocation != null &&
      (request.status == RideStatus.pending ||
          request.status == RideStatus.accepted);

  bool get _canRate =>
      passengerId != null &&
      tripRepository?.isConfigured == true &&
      request.pickupLocation != null &&
      request.destinationLocation != null &&
      request.status == RideStatus.completed &&
      request.rating == null;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: request.status == RideStatus.accepted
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
                  formatDateTime(request.scheduledAt),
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
                  request.status.label,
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
              Icon(
                Icons.radio_button_checked,
                size: 16,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(request.pickup)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 7),
            child: Container(width: 2, height: 10, color: Colors.grey.shade300),
          ),

          // Tujuan
          Row(
            children: [
              Icon(Icons.flag, size: 16, color: Colors.green.shade700),
              const SizedBox(width: 8),
              Expanded(child: Text(request.destination)),
            ],
          ),
          const SizedBox(height: 10),

          // Jumlah penumpang & tarif jika tersedia
          Row(
            children: [
              Icon(Icons.person_outline, size: 16, color: Colors.grey.shade600),
              const SizedBox(width: 6),
              Text(
                '${request.passengerCount} penumpang',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
              if (request.totalFare != null) ...[
                const Spacer(),
                Text(
                  formatRupiah(request.totalFare!),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ],
          ),

          // Rating bintang jika sudah dinilai
          if (request.rating != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 1; i <= 5; i++)
                    Icon(
                      i <= request.rating! ? Icons.star : Icons.star_border,
                      size: 15,
                      color: Colors.amber,
                    ),
                  const SizedBox(width: 6),
                  Text(
                    '${request.rating}/5',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFB45309),
                    ),
                  ),
                  if (request.ratingComment != null &&
                      request.ratingComment!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '"${request.ratingComment}"',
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

          // Tombol batalkan (hanya saat pending)
          if (request.status == RideStatus.pending) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _cancel(context),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Batalkan Pesanan'),
              ),
            ),
          ],

          // BUG-3 fix: tombol Lacak hanya tampil untuk status accepted
          if (_canTrack) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => TripTrackingScreen(
                      tripId: request.id,
                      passengerId: passengerId!,
                      repository: tripRepository!,
                      locationService: DriverLocationService(
                        firestore: FirebaseFirestore.instance,
                      ),
                    ),
                  ),
                ),
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text('Lacak perjalanan'),
              ),
            ),
          ],

          if (_canRate) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => TripTrackingScreen(
                      tripId: request.id,
                      passengerId: passengerId!,
                      repository: tripRepository!,
                      locationService: DriverLocationService(
                        firestore: FirebaseFirestore.instance,
                      ),
                    ),
                  ),
                ),
                icon: const Icon(Icons.star_outline, size: 18),
                label: const Text('Beri Nilai Driver'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
