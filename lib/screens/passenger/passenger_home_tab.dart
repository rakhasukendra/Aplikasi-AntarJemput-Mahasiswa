import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/ride_request.dart';
import '../../models/ride_location.dart';
import '../../models/trip_pricing.dart';
import '../../services/pricing_service.dart';
import '../../services/ride_repository.dart';
import '../../services/trip_repository.dart';
import '../../models/trip.dart';
import '../../utils/format.dart';
import '../../widgets/location_picker_map.dart';

class PassengerHomeTab extends StatefulWidget {
  /// Dipanggil setelah pesanan berhasil dibuat agar peta perjalanan dibuka.
  final ValueChanged<RideRequest> onOrderCreated;
  final String? passengerId;
  final TripRepository? tripRepository;
  final PricingService? pricingService;
  final bool localMode;

  const PassengerHomeTab({
    super.key,
    required this.onOrderCreated,
    this.passengerId,
    this.tripRepository,
    this.pricingService,
    this.localMode = false,
  });

  @override
  State<PassengerHomeTab> createState() => _PassengerHomeTabState();
}

class _PassengerHomeTabState extends State<PassengerHomeTab> {
  static const _campusCenter = LatLng(-7.558, 110.856);

  static const _pickupSuggestions = [
    RideLocation(
      latitude: -7.5608,
      longitude: 110.8543,
      label: 'Gerbang Utama Kampus Barat',
    ),
    RideLocation(
      latitude: -7.5590,
      longitude: 110.8562,
      label: 'Gedung Kuliah Bersama',
    ),
    RideLocation(
      latitude: -7.5584,
      longitude: 110.8573,
      label: 'Perpustakaan Pusat',
    ),
    RideLocation(
      latitude: -7.5567,
      longitude: 110.8590,
      label: 'Asrama Putri',
    ),
  ];
  static const _destSuggestions = [
    RideLocation(
      latitude: -7.5560,
      longitude: 110.8535,
      label: 'Stasiun Kampus',
    ),
    RideLocation(
      latitude: -7.5588,
      longitude: 110.8570,
      label: 'Kantin Pusat',
    ),
    RideLocation(
      latitude: -7.5602,
      longitude: 110.8538,
      label: 'Fakultas Teknik',
    ),
    RideLocation(
      latitude: -7.5552,
      longitude: 110.8568,
      label: 'Area Kos Putri Sekarwangi',
    ),
  ];

  // (label, menit dari sekarang)
  static const _timeOptions = [
    ('10 menit lagi', 10),
    ('30 Menit lagi', 30),
    ('1 Jam lagi', 60),
  ];
  static const _customIndex = 3; // opsi "Pilih waktu sendiri"

  final _formKey = GlobalKey<FormState>();
  final _pickupCtrl = TextEditingController();
  final _destCtrl = TextEditingController();
  final _homeMapController = MapController();
  int _timeIndex = 0;
  DateTime? _customTime;
  int _count = 1;
  int _stepIndex = 0;
  bool _submitting = false;
  RideLocation? _pickupLocation;
  RideLocation? _destinationLocation;
  TripPricing? _pricing;
  bool _calculatingPricing = false;
  int _pricingGeneration = 0;
  String? _lastPricingKey;

  PricingService get _resolvedPricingService =>
      widget.pricingService ??
      PricingService(
        firestore:
            widget.tripRepository?.isConfigured == true &&
                Firebase.apps.isNotEmpty
            ? FirebaseFirestore.instance
            : null,
      );

  @override
  void initState() {
    super.initState();
    _pickupCtrl.addListener(_onLocationInputsChanged);
    _destCtrl.addListener(_onLocationInputsChanged);
  }

  void _onLocationInputsChanged() {
    if (_pickupCtrl.text.trim().isEmpty) {
      _pickupLocation = null;
    }
    if (_destCtrl.text.trim().isEmpty) {
      _destinationLocation = null;
    }
    setState(() {});
    _refreshPricingIfReady();
  }

  @override
  void dispose() {
    _pickupCtrl.dispose();
    _destCtrl.dispose();
    _homeMapController.dispose();
    super.dispose();
  }

  /// Geser kamera peta agar menampilkan marker yang sudah dipilih.
  void _syncMapCamera() {
    final p = _pickupLocation;
    final d = _destinationLocation;
    if (p != null && d != null) {
      final midLat = (p.latitude + d.latitude) / 2;
      final midLng = (p.longitude + d.longitude) / 2;
      _homeMapController.move(LatLng(midLat, midLng), 14);
    } else if (p != null) {
      _homeMapController.move(LatLng(p.latitude, p.longitude), 15);
    } else if (d != null) {
      _homeMapController.move(LatLng(d.latitude, d.longitude), 15);
    }
  }

  // ---------- Logika ----------

  void _swap() {
    final tempText = _pickupCtrl.text;
    final tempLoc = _pickupLocation;
    setState(() {
      _pickupLocation = _destinationLocation;
      _destinationLocation = tempLoc;
      _pickupCtrl.text = _destCtrl.text;
      _destCtrl.text = tempText;
      _lastPricingKey = null;
    });
    _syncMapCamera();
    _refreshPricingIfReady();
  }

  RideLocation? _matchSuggestion(String trimmed) {
    final normalized = trimmed.toLowerCase();
    for (final s in [..._pickupSuggestions, ..._destSuggestions]) {
      if (s.label.toLowerCase() == normalized) {
        return s;
      }
    }
    return null;
  }

  RideLocation? _effectiveInputLocation(String text, RideLocation? existing) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    if (existing != null) {
      return RideLocation(
        latitude: existing.latitude,
        longitude: existing.longitude,
        label: trimmed,
      );
    }
    return _matchSuggestion(trimmed);
  }

  RideLocation? _resolveRideLocation(String text, RideLocation? existing) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    if (existing != null) {
      return RideLocation(
        latitude: existing.latitude,
        longitude: existing.longitude,
        label: trimmed,
      );
    }
    return _matchSuggestion(trimmed) ??
        RideLocation(
          latitude: _campusCenter.latitude,
          longitude: _campusCenter.longitude,
          label: trimmed,
        );
  }

  String _pricingKeyFor(RideLocation pickup, RideLocation destination) =>
      '${pickup.latitude},${pickup.longitude}|'
      '${destination.latitude},${destination.longitude}';

  bool get _hasSelectedRoute {
    final pickup = _effectiveInputLocation(_pickupCtrl.text, _pickupLocation);
    final dest = _effectiveInputLocation(_destCtrl.text, _destinationLocation);
    if (pickup == null || dest == null) return false;
    return pickup.label.trim().toLowerCase() !=
        dest.label.trim().toLowerCase();
  }

  void _refreshPricingIfReady({bool resolveTextFallback = false}) {
    final pickup = resolveTextFallback
        ? _resolveRideLocation(_pickupCtrl.text, _pickupLocation)
        : _effectiveInputLocation(_pickupCtrl.text, _pickupLocation);
    final dest = resolveTextFallback
        ? _resolveRideLocation(_destCtrl.text, _destinationLocation)
        : _effectiveInputLocation(_destCtrl.text, _destinationLocation);

    if (pickup == null ||
        dest == null ||
        pickup.label.trim().toLowerCase() == dest.label.trim().toLowerCase()) {
      _pricingGeneration++;
      if (_pricing != null || _calculatingPricing || _lastPricingKey != null) {
        setState(() {
          _pricing = null;
          _calculatingPricing = false;
          _lastPricingKey = null;
        });
      }
      return;
    }

    final key = _pricingKeyFor(pickup, dest);
    if (key == _lastPricingKey && (_pricing != null || _calculatingPricing)) {
      return;
    }

    _lastPricingKey = key;
    final gen = ++_pricingGeneration;
    setState(() => _calculatingPricing = true);

    unawaited(() async {
      final result = await _resolvedPricingService.estimateTripPricing(
        pickup: pickup,
        destination: dest,
      );
      if (!mounted || gen != _pricingGeneration) return;
      setState(() {
        _pricing = result;
        _calculatingPricing = false;
      });
    }());
  }

  DateTime? get _scheduledAt {
    if (_timeIndex == _customIndex) return _customTime;
    return DateTime.now().add(Duration(minutes: _timeOptions[_timeIndex].$2));
  }

  Future<DateTime?> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _onTimeChanged(int? index) async {
    if (index == null) return;
    if (index != _customIndex) {
      setState(() => _timeIndex = index);
      return;
    }
    final picked = await _pickDateTime();
    if (picked != null) {
      setState(() {
        _timeIndex = index;
        _customTime = picked;
      });
    }
  }

  Future<void> _submit() async {
    if (_stepIndex != 1 || _submitting) return;
    if (!_formKey.currentState!.validate()) return;

    final scheduled = _scheduledAt;
    if (scheduled == null) {
      _showMessage('Pilih waktu jemput dulu');
      return;
    }
    if (scheduled.isBefore(DateTime.now())) {
      _showMessage('Waktu jemput tidak boleh di masa lalu');
      return;
    }

    final pickupLocation = _resolveRideLocation(
      _pickupCtrl.text,
      _pickupLocation,
    );
    final destinationLocation = _resolveRideLocation(
      _destCtrl.text,
      _destinationLocation,
    );

    if (pickupLocation == null || destinationLocation == null) {
      _showMessage('Pilih titik jemput dan tujuan terlebih dahulu.');
      return;
    }

    final repository = widget.tripRepository;
    final firebaseReady = repository?.isConfigured == true;

    late final String rideId;
    late final TripPricing pricing;

    setState(() => _submitting = true);
    try {
      final pricingKey = _pricingKeyFor(pickupLocation, destinationLocation);
      pricing = (_pricing != null && _lastPricingKey == pricingKey)
          ? _pricing!
          : await _resolvedPricingService.estimateTripPricing(
              pickup: pickupLocation,
              destination: destinationLocation,
            );

      if (firebaseReady) {
        final passengerId = widget.passengerId;

        if (passengerId == null || passengerId.isEmpty) {
          _showMessage('Silakan login terlebih dahulu.');
          return;
        }

        try {
          rideId = await repository!.createTrip(
            TripDraft(
              passengerId: passengerId,
              pickup: pickupLocation,
              destination: destinationLocation,
              passengerCount: _count,
              scheduledAt: scheduled,
              pricing: pricing,
            ),
          );

          debugPrint('Pesanan berhasil dibuat: $rideId');
        } catch (error, stackTrace) {
          debugPrint('Gagal membuat pesanan: $error');
          debugPrint('$stackTrace');

          _showMessage(
            'Pesanan gagal dikirim. Periksa koneksi dan konfigurasi Firebase.',
          );
          return;
        }
      } else {
        if (!widget.localMode) {
          _showMessage('Firebase belum siap. Pesanan belum dapat dikirim.');
          return;
        }

        rideId = DateTime.now().microsecondsSinceEpoch.toString();
      }

      final request = RideRequest(
        id: rideId,
        pickup: _pickupCtrl.text.trim(),
        destination: _destCtrl.text.trim(),
        scheduledAt: scheduled,
        passengerCount: _count,
        pickupLocation: pickupLocation,
        destinationLocation: destinationLocation,
        distanceInMeters: pricing.distanceInMeters,
        baseFare: pricing.baseFare,
        pricePerKm: pricing.pricePerKm,
        totalFare: pricing.totalFare,
        commissionPercentage: pricing.commissionPercentage,
        commissionAmount: pricing.commissionAmount,
        driverIncome: pricing.driverIncome,
      );
      RideRepository.instance.add(request);

      // Reset form kembali ke langkah 1 agar siap untuk pesanan berikutnya
      _pickupLocation = null;
      _destinationLocation = null;
      _lastPricingKey = null;
      _pricing = null;
      _calculatingPricing = false;
      _pricingGeneration++;
      _pickupCtrl.clear();
      _destCtrl.clear();
      if (mounted) {
        setState(() {
          _stepIndex = 0;
          _timeIndex = 0;
          _customTime = null;
          _count = 1;
        });
      }

      _showMessage(
        firebaseReady
            ? 'Pesanan berhasil dikirim ke driver.'
            : 'Pesanan tersimpan secara lokal.',
      );

      widget.onOrderCreated(request);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _continueToSchedule() {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _pickupLocation ??= _resolveRideLocation(_pickupCtrl.text, null);
        _destinationLocation ??= _resolveRideLocation(_destCtrl.text, null);
        _stepIndex = 1;
      });
      _syncMapCamera();
      _refreshPricingIfReady(resolveTextFallback: true);
    }
  }

  Future<void> _pickLocation({
    required bool pickup,
    LatLng? tappedPoint,
  }) async {
    final existing = pickup ? _pickupLocation : _destinationLocation;
    final initial = existing ??
        (tappedPoint != null
            ? RideLocation(
                latitude: tappedPoint.latitude,
                longitude: tappedPoint.longitude,
                label: '',
              )
            : null);
    final selected = await showModalBottomSheet<RideLocation>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height * 0.88,
        child: LocationPickerMap(
          title: pickup ? 'Pilih titik jemput' : 'Pilih tujuan',
          initialLocation: initial,
          onLocationSelected: (location) =>
              Navigator.pop(sheetContext, location),
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (pickup) {
        _pickupLocation = selected;
        _pickupCtrl.text = selected.label;
      } else {
        _destinationLocation = selected;
        _destCtrl.text = selected.label;
      }
      _lastPricingKey = null;
    });
    _syncMapCamera();
    _refreshPricingIfReady();
  }

  // ---------- Tampilan ----------

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sheetWidth = constraints.maxWidth > 560
              ? 560.0
              : constraints.maxWidth;
          return Stack(
            fit: StackFit.expand,
            children: [
              _homeMap(),
              Positioned.fill(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(
                    width: sheetWidth,
                    child: DraggableScrollableSheet(
                      key: ValueKey(_stepIndex),
                      initialChildSize: _stepIndex == 0 ? 0.72 : 0.66,
                      minChildSize: 0.42,
                      maxChildSize: 0.9,
                      expand: false,
                      builder: (context, scrollController) => Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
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
                        child: SingleChildScrollView(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                              const SizedBox(height: 14),
                              _activeOrderBanner(),
                              Text(
                                'Langkah ${_stepIndex + 1} dari 2',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF414B42),
                                ),
                              ),
                              if (widget.localMode) ...[
                                const SizedBox(height: 8),
                                const Card(
                                  child: Padding(
                                    padding: EdgeInsets.all(12),
                                    child: Text(
                                      'Mode lokal: pesanan hanya tersimpan di perangkat ini dan tidak dikirim ke driver.',
                                      style: TextStyle(fontSize: 14),
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: _stepIndex == 0 ? 0.5 : 1,
                              ),
                              const SizedBox(height: 16),
                              if (_stepIndex == 0) ...[
                                _searchCard(),
                                if (_hasSelectedRoute) ...[
                                  const SizedBox(height: 12),
                                  _pricingCard(),
                                ],
                                const SizedBox(height: 16),
                                SizedBox(
                                  height: 52,
                                  child: FilledButton(
                                    onPressed: _continueToSchedule,
                                    child: const Text(
                                      'Lanjut',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ] else ...[
                                _scheduleCard(),
                                const SizedBox(height: 12),
                                _pricingCard(),
                                const SizedBox(height: 12),
                                _safetyCard(),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () =>
                                            setState(() => _stepIndex = 0),
                                        child: const Text('Kembali'),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: _submit,
                                        child: const Text(
                                          'Pesan jemput',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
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

  /// Peta latar untuk area kampus dan marker lokasi.
  Widget _homeMap() {
    final primary = Theme.of(context).colorScheme.primary;
    final markers = <Marker>[];

    if (_pickupLocation != null) {
      markers.add(
        Marker(
          point: LatLng(_pickupLocation!.latitude, _pickupLocation!.longitude),
          width: 40,
          height: 40,
          child: Icon(Icons.location_on, color: primary, size: 36),
        ),
      );
    }
    if (_destinationLocation != null) {
      markers.add(
        Marker(
          point: LatLng(
            _destinationLocation!.latitude,
            _destinationLocation!.longitude,
          ),
          width: 40,
          height: 40,
          child: Icon(Icons.flag, color: Colors.green.shade700, size: 32),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          mapController: _homeMapController,
          options: MapOptions(
            initialCenter: _campusCenter,
            initialZoom: 15,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
            ),
            onTap: (_, point) {
              if (_pickupLocation == null) {
                _pickLocation(pickup: true, tappedPoint: point);
              } else if (_destinationLocation == null) {
                _pickLocation(pickup: false, tappedPoint: point);
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName:
                  'com.example.aplikasi_antarjemput_mahasiswa',
              maxZoom: 19,
            ),
            if (markers.isNotEmpty) MarkerLayer(markers: markers),
            const RichAttributionWidget(
              attributions: [
                TextSourceAttribution('© OpenStreetMap contributors'),
              ],
            ),
          ],
        ),

        Positioned(
          top: 12,
          left: 12,
          child: SafeArea(
            bottom: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _pickupLocation == null && _destinationLocation == null
                    ? 'Ketuk peta untuk pilih lokasi'
                    : _pickupLocation != null && _destinationLocation != null
                    ? 'Jemput & tujuan dipilih'
                    : _pickupLocation != null
                    ? 'Jemput dipilih. Ketuk peta untuk memilih tujuan'
                    : 'Tujuan dipilih. Ketuk peta untuk memilih titik jemput',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _searchCard() {
    final primary = Theme.of(context).colorScheme.primary;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Titik jemput dan tujuan',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),

          // --- Titik jemput ---
          _label('Titik jemput *'),
          const SizedBox(height: 6),
          TextFormField(
            controller: _pickupCtrl,
            decoration: _fieldDecoration(
              hint: 'Masukkan titik jemput',
              icon: Icon(Icons.location_on, color: primary),
            ),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Titik jemput wajib diisi'
                : null,
          ),
          _mapPickerAction(
            label: 'Pilih titik jemput lewat peta',
            onPressed: () => _pickLocation(pickup: true),
          ),
          const SizedBox(height: 8),
          _chips(
            _pickupSuggestions,
            onSelected: (loc) {
              setState(() {
                _pickupLocation = loc;
                _pickupCtrl.text = loc.label;
                _lastPricingKey = null;
              });
              _syncMapCamera();
              _refreshPricingIfReady();
            },
          ),

          // --- Tombol tukar ---
          Center(
            child: IconButton.outlined(
              onPressed: _swap,
              icon: const Icon(Icons.swap_vert),
            ),
          ),

          // --- Tujuan ---
          _label('Tujuan *'),
          const SizedBox(height: 6),
          TextFormField(
            controller: _destCtrl,
            decoration: _fieldDecoration(
              hint: 'Masukkan tujuan',
              icon: Icon(Icons.flag, color: Colors.green.shade700),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Tujuan wajib diisi';
              if (v.trim().toLowerCase() ==
                  _pickupCtrl.text.trim().toLowerCase()) {
                return 'Tujuan tidak boleh sama dengan titik jemput';
              }
              return null;
            },
          ),
          _mapPickerAction(
            label: 'Pilih tujuan lewat peta',
            onPressed: () => _pickLocation(pickup: false),
          ),
          const SizedBox(height: 8),
          _chips(
            _destSuggestions,
            onSelected: (loc) {
              setState(() {
                _destinationLocation = loc;
                _destCtrl.text = loc.label;
                _lastPricingKey = null;
              });
              _syncMapCamera();
              _refreshPricingIfReady();
            },
          ),
        ],
      ),
    );
  }

  Widget _scheduleCard() {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Atur jadwal',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 300) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _IconLabel(Icons.schedule, 'Waktu Jemput'),
                    const SizedBox(height: 6),
                    _timeDropdown(),
                    const SizedBox(height: 14),
                    const _IconLabel(Icons.group_outlined, 'Penumpang'),
                    const SizedBox(height: 6),
                    _passengerStepper(),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _IconLabel(Icons.schedule, 'Waktu Jemput'),
                        const SizedBox(height: 6),
                        _timeDropdown(),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _IconLabel(Icons.group_outlined, 'Penumpang'),
                        const SizedBox(height: 6),
                        _passengerStepper(),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _timeDropdown() {
    final customLabel = _customTime == null
        ? 'Pilih waktu sendiri…'
        : formatDateTime(_customTime!);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButton<int>(
        value: _timeIndex,
        isExpanded: true,
        underline: const SizedBox.shrink(),
        style: const TextStyle(fontSize: 14, color: Colors.black87),
        items: [
          for (var i = 0; i < _timeOptions.length; i++)
            DropdownMenuItem(
              value: i,
              child: Text(_timeOptions[i].$1, overflow: TextOverflow.ellipsis),
            ),
          DropdownMenuItem(
            value: _customIndex,
            child: Text(customLabel, overflow: TextOverflow.ellipsis),
          ),
        ],
        onChanged: _onTimeChanged,
      ),
    );
  }

  Widget _passengerStepper() {
    final primary = Theme.of(context).colorScheme.primary;

    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _StepButton(
            icon: Icons.remove,
            color: Colors.grey.shade300,
            iconColor: Colors.black54,
            onTap: _count > 1 ? () => setState(() => _count--) : null,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$_count Orang',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
          _StepButton(
            icon: Icons.add,
            color: primary,
            iconColor: Colors.white,
            onTap: _count < 4 ? () => setState(() => _count++) : null,
          ),
        ],
      ),
    );
  }

  Widget _pricingCard() {
    final pricing = _pricing;
    final primary = Theme.of(context).colorScheme.primary;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.two_wheeler, size: 20, color: primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Rincian harga (Sepeda motor)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              if (_calculatingPricing)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (pricing == null)
            Text(
              'Menghitung jarak rute jalan raya dan tarif...',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            )
          else ...[
            _pricingRow(
              'Jarak perjalanan',
              formatDistance(pricing.distanceInMeters),
            ),
            const SizedBox(height: 6),
            _pricingRow('Tarif dasar', formatRupiah(pricing.baseFare)),
            const SizedBox(height: 6),
            _pricingRow('Biaya jarak', formatRupiah(pricing.distanceFare)),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1),
            ),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total harga',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
                Text(
                  formatRupiah(pricing.totalFare),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
              ],
            ),
            if (pricing.totalFare != pricing.baseFare + pricing.distanceFare) ...[
              const SizedBox(height: 4),
              Text(
                'Sudah disesuaikan dengan tarif minimum dan pembulatan ke atas Rp500.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
            if (pricing.isEstimatedRoute) ...[
              const SizedBox(height: 4),
              Text(
                'Menggunakan estimasi rute karena layanan rute jalan sedang tidak terjangkau.',
                style: TextStyle(fontSize: 12, color: Colors.orange.shade800),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _pricingRow(String label, String value) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(fontSize: 14, color: Colors.grey.shade800),
        ),
      ),
      Text(
        value,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ],
  );

  Widget _safetyCard() {
    return _SectionCard(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.shield_outlined, color: Colors.red.shade700),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Keselamatan perjalanan',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 2),
                Text(
                  'Gunakan helm selama perjalanan.',
                  style: TextStyle(fontSize: 14, color: Colors.black87),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Helper kecil ----------

  Widget _label(String text) => Text(
    text,
    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
  );

  Widget _mapPickerAction({
    required String label,
    required VoidCallback onPressed,
  }) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.map_outlined, size: 18),
      label: Text(label),
    ),
  );

  InputDecoration _fieldDecoration({
    required String hint,
    required Widget icon,
    Widget? suffix,
  }) => InputDecoration(
    hintText: hint,
    prefixIcon: icon,
    suffixIcon: suffix,
    filled: true,
    fillColor: const Color(0xFFF3F4F6),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
  );

  Widget _chips(
    List<RideLocation> items, {
    required ValueChanged<RideLocation> onSelected,
  }) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final loc in items)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              label: Text(loc.label, style: const TextStyle(fontSize: 14)),
              visualDensity: VisualDensity.compact,
              onPressed: () => onSelected(loc),
            ),
          ),
      ],
    ),
  );

  Widget _activeOrderBanner() {
    final repo = widget.tripRepository;
    final passengerId = widget.passengerId;
    if (repo?.isConfigured == true && passengerId != null) {
      return StreamBuilder<List<Trip>>(
        stream: repo!.passengerTrips(passengerId),
        builder: (context, snapshot) {
          final activeTrips = (snapshot.data ?? const <Trip>[])
              .where(
                (t) =>
                    t.status == TripStatus.requested ||
                    t.status == TripStatus.accepted ||
                    t.status == TripStatus.arrived ||
                    t.status == TripStatus.inProgress,
              )
              .toList()
            ..sort((a, b) {
              final aTime = a.updatedAt ?? a.createdAt ?? DateTime(0);
              final bTime = b.updatedAt ?? b.createdAt ?? DateTime(0);
              return bTime.compareTo(aTime);
            });
          if (activeTrips.isEmpty) return const SizedBox.shrink();
          return Column(
            children: [
              for (final trip in activeTrips)
                _ActivePassengerOrderCard(
                  routeLabel:
                      '${trip.pickup.label} → ${trip.destination.label}',
                  statusLabel: switch (trip.status) {
                    TripStatus.requested => 'Mencari driver',
                    TripStatus.accepted => 'Driver menuju Anda',
                    TripStatus.arrived => 'Driver sudah tiba',
                    TripStatus.inProgress => 'Dalam perjalanan',
                    TripStatus.completed => 'Selesai',
                    TripStatus.cancelled => 'Dibatalkan',
                  },
                  driverName: trip.driverName,
                  onTrack: () => widget.onOrderCreated(
                    RideRequest(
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
                      status: trip.status == TripStatus.requested
                          ? RideStatus.pending
                          : RideStatus.accepted,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
            ],
          );
        },
      );
    }

    if (widget.localMode) {
      return ListenableBuilder(
        listenable: RideRepository.instance,
        builder: (context, _) {
          final active = RideRepository.instance.items
              .where(
                (r) =>
                    r.status == RideStatus.pending ||
                    r.status == RideStatus.accepted,
              )
              .toList();
          if (active.isEmpty) return const SizedBox.shrink();
          return Column(
            children: [
              for (final req in active)
                _ActivePassengerOrderCard(
                  routeLabel: '${req.pickup} → ${req.destination}',
                  statusLabel: req.status.label,
                  onTrack: () => widget.onOrderCreated(req),
                ),
              const SizedBox(height: 10),
            ],
          );
        },
      );
    }

    return const SizedBox.shrink();
  }
}

class _ActivePassengerOrderCard extends StatelessWidget {
  final String routeLabel;
  final String statusLabel;
  final String? driverName;
  final VoidCallback onTrack;

  const _ActivePassengerOrderCard({
    required this.routeLabel,
    required this.statusLabel,
    this.driverName,
    required this.onTrack,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F7EC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.secondary, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.two_wheeler, color: colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Pesanan Aktif Anda',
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
          const SizedBox(height: 8),
          Text(
            routeLabel,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (driverName != null && driverName!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Driver: $driverName',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onTrack,
              icon: const Icon(Icons.map_outlined),
              label: const Text('Lacak Pesanan Aktif'),
            ),
          ),
        ],
      ),
    );
  }
}

// ================= Widget pendukung =================

class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

class _IconLabel extends StatelessWidget {
  final IconData icon;
  final String text;
  const _IconLabel(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 16),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ),
    ],
  );
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color iconColor;
  final VoidCallback? onTap;
  const _StepButton({
    required this.icon,
    required this.color,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 34,
          height: 36,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
      ),
    );
  }
}
