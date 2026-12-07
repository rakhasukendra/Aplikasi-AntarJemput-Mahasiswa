import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/driver_location.dart';

class DriverLocationService {
  final FirebaseFirestore? _firestore;
  StreamSubscription<Position>? _subscription;
  final StreamController<DriverLocation?> _localController =
      StreamController<DriverLocation?>.broadcast();
  final ValueNotifier<String?> publishError = ValueNotifier<String?>(null);
  DateTime? _lastSentAt;
  Position? _lastSentPosition;
  DriverLocation? _lastLocalLocation;
  String? _activeTripId;
  String? _activeDriverId;

  DriverLocationService({this._firestore});

  bool get isConfigured => _firestore != null;

  DriverLocation? get lastLocalLocation => _lastLocalLocation;

  LocationSettings _locationSettings() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        intervalDuration: const Duration(seconds: 5),
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5,
    );
  }

  Future<LocationPermission> requestPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationServiceDisabledException();
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return permission;
  }

  Future<void> _publishPosition({
    required String driverId,
    required String tripId,
    required Position position,
    bool forceSend = false,
  }) async {
    if (_activeTripId != tripId || _activeDriverId != driverId) return;
    final now = DateTime.now();
    final localLocation = DriverLocation(
      driverId: driverId,
      tripId: tripId,
      latitude: position.latitude,
      longitude: position.longitude,
      accuracy: position.accuracy,
      heading: position.heading,
      updatedAt: now,
    );
    _lastLocalLocation = localLocation;
    if (!_localController.isClosed) {
      _localController.add(localLocation);
    }

    final previous = _lastSentPosition;
    final movedMeters = previous == null
        ? double.infinity
        : Geolocator.distanceBetween(
            previous.latitude,
            previous.longitude,
            position.latitude,
            position.longitude,
          );
    if (!forceSend &&
        _lastSentAt != null &&
        now.difference(_lastSentAt!) < const Duration(seconds: 5) &&
        movedMeters < 10) {
      return;
    }

    final firestore = _firestore;
    if (firestore == null) return;
    try {
      await firestore
          .collection('drivers')
          .doc(driverId)
          .collection('locations')
          .doc('current')
          .set({
            'tripId': tripId,
            'latitude': position.latitude,
            'longitude': position.longitude,
            'accuracy': position.accuracy,
            'heading': position.heading,
            'updatedAt': FieldValue.serverTimestamp(),
          });
      _lastSentAt = now;
      _lastSentPosition = position;
      publishError.value = null;
    } catch (error) {
      debugPrint('Driver location update failed: $error');
      publishError.value =
          'Gagal mengirim lokasi ke server. Periksa koneksi atau aturan Firestore.';
    }
  }

  Future<void> startPublishing({
    required String driverId,
    required String tripId,
  }) async {
    if (_firestore == null) throw StateError('Firebase belum disiapkan.');
    final permission = await requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw PermissionDeniedException('Izin lokasi belum diberikan.');
    }
    await stopPublishing();
    _activeTripId = tripId;
    _activeDriverId = driverId;
    publishError.value = null;

    final settings = _locationSettings();
    _subscription = Geolocator.getPositionStream(locationSettings: settings)
        .listen(
          (position) => _publishPosition(
            driverId: driverId,
            tripId: tripId,
            position: position,
          ),
          onError: (Object error) {
            debugPrint('Driver GPS stream failed: $error');
            publishError.value = 'Aliran GPS perangkat terganggu.';
          },
        );

    // Kirim titik awal secepatnya tanpa menunggu pergerakan minimal.
    unawaited(_emitInitialPosition(driverId: driverId, tripId: tripId));
  }

  Future<void> _emitInitialPosition({
    required String driverId,
    required String tripId,
  }) async {
    try {
      final current = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      await _publishPosition(
        driverId: driverId,
        tripId: tripId,
        position: current,
        forceSend: true,
      );
      return;
    } catch (error) {
      debugPrint('Initial getCurrentPosition failed: $error');
    }

    try {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) {
        await _publishPosition(
          driverId: driverId,
          tripId: tripId,
          position: lastKnown,
          forceSend: true,
        );
      }
    } catch (error) {
      debugPrint('getLastKnownPosition failed: $error');
    }
  }

  Future<void> stopPublishing({bool deleteLastLocation = false}) async {
    await _subscription?.cancel();
    _subscription = null;
    if (deleteLastLocation && _firestore != null && _activeDriverId != null) {
      try {
        await _firestore
            .collection('drivers')
            .doc(_activeDriverId)
            .collection('locations')
            .doc('current')
            .delete();
      } catch (error) {
        debugPrint('Delete last location skipped: $error');
      }
    }
    _activeTripId = null;
    _activeDriverId = null;
    _lastSentAt = null;
    _lastSentPosition = null;
    _lastLocalLocation = null;
    publishError.value = null;
  }

  /// Memantau posisi driver untuk sisi driver sendiri: memprioritaskan stream
  /// GPS lokal perangkat dan menyinkronkan pembaruan dari Firestore tanpa
  /// memutus peta bila terjadi error baca Firestore sementara.
  Stream<DriverLocation?> watchOwnLocation({
    required String driverId,
    required String tripId,
  }) {
    late final StreamController<DriverLocation?> controller;
    StreamSubscription<DriverLocation?>? localSub;
    StreamSubscription<DriverLocation?>? remoteSub;

    controller = StreamController<DriverLocation?>(
      onListen: () {
        final currentLocal = _lastLocalLocation;
        if (currentLocal != null && currentLocal.tripId == tripId) {
          controller.add(currentLocal);
        }

        localSub = _localController.stream
            .where((loc) => loc == null || loc.tripId == tripId)
            .listen(
              (loc) {
                if (!controller.isClosed) controller.add(loc);
              },
              onError: (Object error, StackTrace stack) {
                if (!controller.isClosed) controller.addError(error, stack);
              },
            );

        if (_firestore != null) {
          remoteSub = watchDriverLocation(driverId: driverId, tripId: tripId)
              .listen(
                (loc) {
                  // Jangan timpa dengan null jika GPS lokal sudah aktif.
                  if (loc == null && _lastLocalLocation?.tripId == tripId) {
                    return;
                  }
                  if (!controller.isClosed) controller.add(loc);
                },
                onError: (Object error, StackTrace stack) {
                  debugPrint('Driver remote location watch error: $error');
                  if (_lastLocalLocation?.tripId != tripId &&
                      !controller.isClosed) {
                    controller.addError(error, stack);
                  }
                },
              );
        }
      },
      onCancel: () async {
        await localSub?.cancel();
        await remoteSub?.cancel();
      },
    );

    return controller.stream;
  }

  Stream<DriverLocation?> watchDriverLocation({
    required String driverId,
    required String tripId,
  }) {
    if (_firestore == null) return const Stream.empty();
    return _firestore
        .collection('drivers')
        .doc(driverId)
        .collection('locations')
        .doc('current')
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();
          if (data == null || data['tripId'] != tripId) return null;
          final updatedAt = data['updatedAt'];
          if (updatedAt is! Timestamp) return null;
          return DriverLocation(
            driverId: driverId,
            tripId: tripId,
            latitude: (data['latitude'] as num).toDouble(),
            longitude: (data['longitude'] as num).toDouble(),
            accuracy: (data['accuracy'] as num?)?.toDouble(),
            heading: (data['heading'] as num?)?.toDouble(),
            updatedAt: updatedAt.toDate(),
          );
        });
  }

  String? get activeTripId => _activeTripId;

  Future<void> dispose() async {
    await stopPublishing();
    await _localController.close();
    publishError.dispose();
  }
}
