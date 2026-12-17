import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/driver_location.dart';
import '../../models/trip.dart';
import '../../services/driver_location_service.dart';
import '../../services/pricing_service.dart';
import '../../services/trip_repository.dart';
import '../../services/ride_repository.dart';
import '../../utils/format.dart';
import '../../widgets/trip_status_timeline.dart';

class TripTrackingScreen extends StatefulWidget {
  final String tripId;
  final String passengerId;
  final TripRepository repository;
  final DriverLocationService locationService;

  const TripTrackingScreen({
    super.key,
    required this.tripId,
    required this.passengerId,
    required this.repository,
    required this.locationService,
  });

  @override
  State<TripTrackingScreen> createState() => _TripTrackingScreenState();
}

class _TripTrackingScreenState extends State<TripTrackingScreen> {
  final MapController _mapController = MapController();
  LatLng? _followedCenter;
  bool _mapReady = false;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _followDriver(DriverLocation? location) {
    if (location == null) return;
    final center = LatLng(location.latitude, location.longitude);
    if (_followedCenter == center) return;
    _followedCenter = center;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_mapReady) return;
      _mapController.move(center, _mapController.camera.zoom);
    });
  }

  void _onMapReady() {
    _mapReady = true;
    final center = _followedCenter;
    if (center != null) {
      _mapController.move(center, _mapController.camera.zoom);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Trip?>(
    stream: widget.repository.watchTrip(widget.tripId),
    builder: (context, tripSnapshot) {
      if (tripSnapshot.hasError) {
        return const Scaffold(
          body: Center(
            child: Text('Perjalanan gagal dimuat. Periksa koneksi.'),
          ),
        );
      }
      if (!tripSnapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final trip = tripSnapshot.data;
      if (trip == null || trip.passengerId != widget.passengerId) {
        return const Scaffold(
          body: Center(
            child: Text('Perjalanan tidak tersedia untuk akun ini.'),
          ),
        );
      }
      if (trip.driverId == null) {
        return _body(context, trip, null, 'Menunggu driver menerima pesanan.');
      }
      if (trip.status == TripStatus.completed ||
          trip.status == TripStatus.cancelled) {
        return _body(context, trip, null, 'Perjalanan sudah berakhir.');
      }
      return StreamBuilder<DriverLocation?>(
        stream: widget.locationService.watchDriverLocation(
          driverId: trip.driverId!,
          tripId: trip.id,
        ),
        builder: (context, locationSnapshot) {
          if (locationSnapshot.hasError) {
            return _body(context, trip, null, 'Koneksi lokasi terputus.');
          }
          final location = locationSnapshot.data;
          _followDriver(location);
          final message =
              locationSnapshot.connectionState == ConnectionState.waiting
              ? 'Menghubungkan ke lokasi driver...'
              : location == null
              ? 'Driver belum membagikan lokasi.'
              : DateTime.now().difference(location.updatedAt) >
                    const Duration(seconds: 30)
              ? 'Lokasi terakhir lebih dari 30 detik lalu.'
              : 'Lokasi driver diperbarui.';
          return _body(context, trip, location, message);
        },
      );
    },
  );

  Widget _body(
    BuildContext context,
    Trip trip,
    DriverLocation? location,
    String message,
  ) {
    final pickup = LatLng(trip.pickup.latitude, trip.pickup.longitude);
    final destination = LatLng(
      trip.destination.latitude,
      trip.destination.longitude,
    );
    final locationIsFresh =
        location != null &&
        DateTime.now().difference(location.updatedAt) <=
            const Duration(seconds: 30);
    final center = location == null
        ? LatLng(
            (pickup.latitude + destination.latitude) / 2,
            (pickup.longitude + destination.longitude) / 2,
          )
        : LatLng(location.latitude, location.longitude);
    final primary = Theme.of(context).colorScheme.primary;
    final progressColor = Theme.of(context).colorScheme.secondary;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'Pesanan #${_shortOrderId(trip.id)}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: primary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Kembali',
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: primary,
          ),
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            tooltip: 'Pusatkan peta',
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: primary,
            ),
            onPressed: _mapReady ? () => _centerMap(trip, location) : null,
            icon: const Icon(Icons.my_location),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final sheetWidth = constraints.maxWidth > 560
              ? 560.0
              : constraints.maxWidth;
          return Stack(
            fit: StackFit.expand,
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: center,
                  initialZoom: 14,
                  onMapReady: _onMapReady,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName:
                        'com.example.aplikasi_antarjemput_mahasiswa',
                  ),
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [pickup, destination],
                        color: progressColor,
                        strokeWidth: 5,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: pickup,
                        child: Icon(
                          Icons.location_on,
                          color: primary,
                          size: 36,
                        ),
                      ),
                      Marker(
                        point: destination,
                        child: const Icon(
                          Icons.flag,
                          color: Color(0xFFB04A3A),
                          size: 30,
                        ),
                      ),
                      if (location != null)
                        Marker(
                          point: LatLng(location.latitude, location.longitude),
                          width: 44,
                          height: 44,
                          child: Container(
                            decoration: BoxDecoration(
                              color: primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                            ),
                            child: const Icon(
                              Icons.two_wheeler,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                    ],
                  ),
                  RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution('© OpenStreetMap contributors'),
                    ],
                  ),
                ],
              ),
              Positioned.fill(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(
                    width: sheetWidth,
                    child: DraggableScrollableSheet(
                      initialChildSize: trip.status == TripStatus.completed
                          ? 0.70
                          : 0.46,
                      minChildSize: 0.36,
                      maxChildSize: 0.92,
                      expand: false,
                      builder: (context, scrollController) => Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F6EE),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x26000000),
                              blurRadius: 16,
                              offset: Offset(0, -4),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListView(
                          controller: scrollController,
                          padding: EdgeInsets.fromLTRB(
                            20,
                            10,
                            20,
                            MediaQuery.paddingOf(context).bottom + 24,
                          ),
                          children: [
                            Center(
                              child: Container(
                                width: 36,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD4D9CE),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (locationIsFresh) ...[
                              const _LiveLocationTag(),
                              const SizedBox(height: 12),
                            ],
                            Text(
                              _statusTitle(trip.status),
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(message, style: const TextStyle(fontSize: 14)),
                            const SizedBox(height: 18),
                            TripStatusTimeline(status: trip.status),
                            if (trip.driverId != null) ...[
                              const SizedBox(height: 18),
                              _DriverCard(
                                name: trip.driverName?.isNotEmpty == true
                                    ? trip.driverName!
                                    : 'Driver terhubung',
                                detail: location == null
                                    ? 'Menunggu pembaruan lokasi'
                                    : 'Pembaruan ${TimeOfDay.fromDateTime(location.updatedAt).format(context)}',
                                primary: primary,
                              ),
                            ],
                            const SizedBox(height: 18),
                            const Divider(height: 1),
                            const SizedBox(height: 14),
                            _RoutePoint(
                              icon: Icons.radio_button_checked,
                              color: primary,
                              title: 'Titik jemput',
                              label: trip.pickup.label,
                            ),
                            const SizedBox(height: 12),
                            _RoutePoint(
                              icon: Icons.flag_outlined,
                              color: const Color(0xFFB04A3A),
                              title: 'Tujuan',
                              label: trip.destination.label,
                            ),
                            if (PricingService.pricingForTrip(trip)
                                case final pricing?) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.payments_outlined,
                                      size: 18,
                                      color: primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Total harga (${formatDistance(pricing.distanceInMeters)})',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      formatRupiah(pricing.totalFare),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // ── Fitur Rating Driver saat perjalanan selesai ──
                            if (trip.status == TripStatus.completed &&
                                trip.driverId != null) ...[
                              const SizedBox(height: 20),
                              _DriverRatingCard(
                                trip: trip,
                                repository: widget.repository,
                              ),
                            ],

                            // ── Tombol Kembali ke Beranda yang mudah & jelas ──
                            if (trip.status == TripStatus.completed ||
                                trip.status == TripStatus.cancelled) ...[
                              const SizedBox(height: 18),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).popUntil(
                                      (route) => route.isFirst,
                                    );
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: primary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: const Icon(Icons.home),
                                  label: const Text(
                                    'Kembali ke Beranda',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _centerMap(Trip trip, DriverLocation? location) {
    final center = location == null
        ? LatLng(
            (trip.pickup.latitude + trip.destination.latitude) / 2,
            (trip.pickup.longitude + trip.destination.longitude) / 2,
          )
        : LatLng(location.latitude, location.longitude);
    _mapController.move(center, location == null ? 14 : 15);
  }

  String _shortOrderId(String id) =>
      id.substring(0, id.length < 6 ? id.length : 6).toUpperCase();

  String _statusTitle(TripStatus status) => switch (status) {
    TripStatus.requested => 'Mencari driver',
    TripStatus.accepted => 'Driver menuju Anda',
    TripStatus.arrived => 'Driver sudah tiba',
    TripStatus.inProgress => 'Dalam perjalanan',
    TripStatus.completed => 'Perjalanan selesai',
    TripStatus.cancelled => 'Perjalanan dibatalkan',
  };
}

class _LiveLocationTag extends StatelessWidget {
  const _LiveLocationTag();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFE7F0D8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 8, color: Color(0xFF5F8A2E)),
            SizedBox(width: 6),
            Text(
              'LOKASI LIVE',
              style: TextStyle(
                color: Color(0xFF3E6120),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DriverCard extends StatelessWidget {
  final String name;
  final String detail;
  final Color primary;

  const _DriverCard({
    required this.name,
    required this.detail,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: primary.withValues(alpha: 0.1),
          child: Icon(Icons.person_outline, color: primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Icon(Icons.two_wheeler, color: primary),
      ],
    ),
  );
}

class _RoutePoint extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String label;

  const _RoutePoint({
    required this.icon,
    required this.color,
    required this.title,
    required this.label,
  });

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 20, color: color),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 14, color: Color(0xFF526052)),
            ),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    ],
  );
}

// ── Komponen Rating Pengemudi ────────────────────────────────────────────────

class _DriverRatingCard extends StatefulWidget {
  final Trip trip;
  final TripRepository repository;

  const _DriverRatingCard({
    required this.trip,
    required this.repository,
  });

  @override
  State<_DriverRatingCard> createState() => _DriverRatingCardState();
}

class _DriverRatingCardState extends State<_DriverRatingCard> {
  int _rating = 5;
  final _commentController = TextEditingController();
  bool _submitting = false;
  bool _submitted = false;
  bool _submittedLocally = false;

  @override
  void initState() {
    super.initState();
    _syncFromTrip();
  }

  @override
  void didUpdateWidget(covariant _DriverRatingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trip.rating != oldWidget.trip.rating ||
        widget.trip.ratingComment != oldWidget.trip.ratingComment) {
      _syncFromTrip();
    }
  }

  void _syncFromTrip() {
    if (widget.trip.rating != null) {
      _rating = widget.trip.rating!;
      _submitted = true;
      if (widget.trip.ratingComment != null) {
        _commentController.text = widget.trip.ratingComment!;
      }
      return;
    }

    final localMatch = RideRepository.instance.items
        .where((r) => r.id == widget.trip.id && r.rating != null)
        .toList();
    if (localMatch.isNotEmpty) {
      _rating = localMatch.first.rating!;
      _submitted = true;
      if (localMatch.first.ratingComment != null) {
        _commentController.text = localMatch.first.ratingComment!;
      }
      return;
    }

    if (!_submitting && !_submittedLocally) {
      _submitted = false;
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  static const _labels = [
    'Sangat Kecewa ⭐',
    'Kurang Puas ⭐⭐',
    'Cukup Baik ⭐⭐⭐',
    'Memuaskan ⭐⭐⭐⭐',
    'Sangat Memuaskan! 🌟',
  ];

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    if (widget.repository.isConfigured) {
      try {
        await widget.repository.submitRating(
          widget.trip.id,
          rating: _rating,
          comment: _commentController.text,
        );
      } catch (error) {
        debugPrint('Rating remote sync skipped: $error');
      }
    }

    RideRepository.instance.updateRating(
      widget.trip.id,
      _rating,
      _commentController.text,
    );

    if (!mounted) return;
    setState(() {
      _submitting = false;
      _submittedLocally = true;
      _submitted = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Terima kasih! Penilaian Anda berhasil disimpan. ⭐'),
        backgroundColor: Color(0xFF2E7D32),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final driverName = widget.trip.driverName?.isNotEmpty == true
        ? widget.trip.driverName!
        : 'Driver';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.star, color: Colors.amber, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Beri Nilai Pengemudi',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Bagikan pengalaman perjalanan bersama $driverName',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (_submitted) ...[
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (int i = 1; i <= 5; i++)
                        Icon(
                          i <= _rating ? Icons.star : Icons.star_border,
                          color: Colors.amber,
                          size: 24,
                        ),
                      const SizedBox(width: 8),
                      Text(
                        '$_rating/5',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Terima kasih atas penilaian Anda! ⭐',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2E7D32),
                    ),
                  ),
                  if (_commentController.text.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '"${_commentController.text}"',
                      style: TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: Colors.grey.shade700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            // Star selector
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (int i = 1; i <= 5; i++)
                  IconButton(
                    onPressed: () => setState(() => _rating = i),
                    icon: Icon(
                      i <= _rating ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: 32,
                    ),
                  ),
              ],
            ),
            Center(
              child: Text(
                _labels[_rating - 1],
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Color(0xFF4A5568),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _commentController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Tulis ulasan untuk driver (opsional)...',
                hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade500),
                contentPadding: const EdgeInsets.all(12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: colors.secondary,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Kirim Penilaian',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

