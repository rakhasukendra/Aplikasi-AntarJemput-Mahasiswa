import 'ride_location.dart';

enum RideStatus {
  pending('Menunggu'),
  accepted('Diterima'),
  completed('Selesai'),
  cancelled('Dibatalkan');

  final String label;
  const RideStatus(this.label);
}

class RideRequest {
  final String id;
  final String pickup;
  final String destination;
  final DateTime scheduledAt;
  final int passengerCount;
  final RideLocation? pickupLocation;
  final RideLocation? destinationLocation;
  final int? distanceInMeters;
  final int? baseFare;
  final int? pricePerKm;
  final int? totalFare;
  final int? commissionPercentage;
  final int? commissionAmount;
  final int? driverIncome;
  int? rating;
  String? ratingComment;
  RideStatus status;

  RideRequest({
    required this.id,
    required this.pickup,
    required this.destination,
    required this.scheduledAt,
    required this.passengerCount,
    this.pickupLocation,
    this.destinationLocation,
    this.distanceInMeters,
    this.baseFare,
    this.pricePerKm,
    this.totalFare,
    this.commissionPercentage,
    this.commissionAmount,
    this.driverIncome,
    this.rating,
    this.ratingComment,
    this.status = RideStatus.pending,
  });
}
