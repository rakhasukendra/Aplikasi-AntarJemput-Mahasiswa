/// Hasil perhitungan harga perjalanan (menggunakan integer Rupiah).
class TripPricing {
  final int distanceInMeters;
  final int baseFare;
  final int pricePerKm;
  final int distanceFare;
  final int totalFare;
  final int commissionPercentage;
  final int commissionAmount;
  final int driverIncome;
  final bool isEstimatedRoute;

  const TripPricing({
    required this.distanceInMeters,
    required this.baseFare,
    required this.pricePerKm,
    required this.distanceFare,
    required this.totalFare,
    required this.commissionPercentage,
    required this.commissionAmount,
    required this.driverIncome,
    this.isEstimatedRoute = false,
  });

  Map<String, Object> toFirestoreMap() => {
    'distanceInMeters': distanceInMeters,
    'baseFare': baseFare,
    'pricePerKm': pricePerKm,
    'totalFare': totalFare,
    'commissionPercentage': commissionPercentage,
    'commissionAmount': commissionAmount,
    'driverIncome': driverIncome,
  };
}
