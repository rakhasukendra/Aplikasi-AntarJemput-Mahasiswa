import 'package:cloud_firestore/cloud_firestore.dart';

import 'ride_location.dart';
import 'trip_pricing.dart';

enum TripStatus {
  requested,
  accepted,
  arrived,
  inProgress,
  completed,
  cancelled,
}

class Trip {
  final String id;
  final String passengerId;
  final String? driverId;
  final String? driverName;
  final RideLocation pickup;
  final RideLocation destination;
  final int passengerCount;
  final TripStatus status;
  final DateTime? scheduledAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int? rating;
  final String? ratingComment;
  final int? distanceInMeters;
  final int? baseFare;
  final int? pricePerKm;
  final int? totalFare;
  final int? commissionPercentage;
  final int? commissionAmount;
  final int? driverIncome;

  const Trip({
    required this.id,
    required this.passengerId,
    required this.driverId,
    this.driverName,
    required this.pickup,
    required this.destination,
    required this.passengerCount,
    required this.status,
    this.scheduledAt,
    this.createdAt,
    this.updatedAt,
    this.rating,
    this.ratingComment,
    this.distanceInMeters,
    this.baseFare,
    this.pricePerKm,
    this.totalFare,
    this.commissionPercentage,
    this.commissionAmount,
    this.driverIncome,
  });

  Map<String, Object?> toMap() => {
    'passengerId': passengerId,
    'driverId': driverId,
    'driverName': driverName,
    'pickup': pickup.toMap(),
    'destination': destination.toMap(),
    'passengerCount': passengerCount,
    'status': status.name,
    'scheduledAt': scheduledAt,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    if (rating != null) 'rating': rating,
    if (ratingComment != null) 'ratingComment': ratingComment,
    if (distanceInMeters != null) 'distanceInMeters': distanceInMeters,
    if (baseFare != null) 'baseFare': baseFare,
    if (pricePerKm != null) 'pricePerKm': pricePerKm,
    if (totalFare != null) 'totalFare': totalFare,
    if (commissionPercentage != null)
      'commissionPercentage': commissionPercentage,
    if (commissionAmount != null) 'commissionAmount': commissionAmount,
    if (driverIncome != null) 'driverIncome': driverIncome,
  };

  factory Trip.fromMap(String id, Map<String, dynamic> map) {
    DateTime? readDate(Object? value) {
      if (value is DateTime) return value;
      if (value is Timestamp) return value.toDate();
      return null;
    }

    int? readInt(Object? value) => (value as num?)?.toInt();

    return Trip(
      id: id,
      passengerId: map['passengerId'] as String,
      driverId: map['driverId'] as String?,
      driverName: map['driverName'] as String?,
      pickup: RideLocation.fromMap(
        Map<String, dynamic>.from(map['pickup'] as Map),
      ),
      destination: RideLocation.fromMap(
        Map<String, dynamic>.from(map['destination'] as Map),
      ),
      passengerCount: map['passengerCount'] as int,
      status: TripStatus.values.byName(map['status'] as String),
      scheduledAt: readDate(map['scheduledAt']),
      createdAt: readDate(map['createdAt']),
      updatedAt: readDate(map['updatedAt']),
      rating: readInt(map['rating']),
      ratingComment: map['ratingComment'] as String?,
      distanceInMeters: readInt(map['distanceInMeters']),
      baseFare: readInt(map['baseFare']),
      pricePerKm: readInt(map['pricePerKm']),
      totalFare: readInt(map['totalFare']),
      commissionPercentage: readInt(map['commissionPercentage']),
      commissionAmount: readInt(map['commissionAmount']),
      driverIncome: readInt(map['driverIncome']),
    );
  }
}

class TripDraft {
  final String passengerId;
  final RideLocation pickup;
  final RideLocation destination;
  final int passengerCount;
  final DateTime scheduledAt;
  final TripPricing? pricing;

  const TripDraft({
    required this.passengerId,
    required this.pickup,
    required this.destination,
    required this.passengerCount,
    required this.scheduledAt,
    this.pricing,
  });
}
