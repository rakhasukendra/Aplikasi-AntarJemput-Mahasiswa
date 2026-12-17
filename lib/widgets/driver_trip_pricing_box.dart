import 'package:flutter/material.dart';

import '../models/trip.dart';
import '../services/pricing_service.dart';
import '../utils/format.dart';

/// Ringkasan informasi jarak, total tarif penumpang, komisi aplikasi, dan
/// estimasi pendapatan bersih Driver menggunakan satu sumber perhitungan harga.
class DriverTripPricingBox extends StatelessWidget {
  final Trip trip;
  final bool showMissingNotice;

  const DriverTripPricingBox({
    super.key,
    required this.trip,
    this.showMissingNotice = false,
  });

  @override
  Widget build(BuildContext context) {
    final pricing = PricingService.pricingForTrip(trip);
    if (pricing == null) {
      if (!showMissingNotice) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          'Informasi tarif tidak tersedia untuk pesanan ini.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PricingDetailRow(
            label: 'Jarak perjalanan',
            value: formatDistance(pricing.distanceInMeters),
          ),
          const SizedBox(height: 4),
          _PricingDetailRow(
            label: 'Total harga',
            value: formatRupiah(pricing.totalFare),
          ),
          const SizedBox(height: 4),
          _PricingDetailRow(
            label: 'Komisi aplikasi (${pricing.commissionPercentage}%)',
            value: formatRupiah(pricing.commissionAmount),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Divider(height: 1),
          ),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Pendapatan Driver',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                formatRupiah(pricing.driverIncome),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF15803D),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PricingDetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _PricingDetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
        ),
      ),
      Text(
        value,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ],
  );
}
