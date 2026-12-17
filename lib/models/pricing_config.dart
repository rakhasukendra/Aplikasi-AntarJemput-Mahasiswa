/// Konfigurasi tarif perjalanan sepeda motor dari collection `pricing_configs`.
class PricingConfig {
  final int baseFare;
  final int pricePerKm;
  final int minimumFare;
  final int commissionPercentage;
  final int roundingUnit;
  final bool isActive;

  const PricingConfig({
    this.baseFare = 2000,
    this.pricePerKm = 1500,
    this.minimumFare = 4000,
    this.commissionPercentage = 5,
    this.roundingUnit = 500,
    this.isActive = true,
  });

  static const PricingConfig defaultConfig = PricingConfig();

  Map<String, Object?> toMap() => {
    'baseFare': baseFare,
    'pricePerKm': pricePerKm,
    'minimumFare': minimumFare,
    'commissionPercentage': commissionPercentage,
    'roundingUnit': roundingUnit,
    'isActive': isActive,
  };

  factory PricingConfig.fromMap(Map<String, dynamic> map) {
    int readInt(String key, int fallback) =>
        (map[key] as num?)?.toInt() ?? fallback;

    return PricingConfig(
      baseFare: readInt('baseFare', defaultConfig.baseFare),
      pricePerKm: readInt('pricePerKm', defaultConfig.pricePerKm),
      minimumFare: readInt('minimumFare', defaultConfig.minimumFare),
      commissionPercentage: readInt(
        'commissionPercentage',
        defaultConfig.commissionPercentage,
      ),
      roundingUnit: readInt('roundingUnit', defaultConfig.roundingUnit),
      isActive: map['isActive'] as bool? ?? true,
    );
  }
}
