import 'package:flutter/foundation.dart';

import '../models/ride_request.dart';

class RideRepository extends ChangeNotifier {
  // Satu objek yang dipakai bersama oleh semua layar (singleton).
  static final RideRepository instance = RideRepository();

  final List<RideRequest> _items = [];

  // Pesanan terbaru di paling atas.
  List<RideRequest> get items => _items.reversed.toList();

  void add(RideRequest request) {
    _items.add(request);
    notifyListeners();
  }

  void updateStatus(String id, RideStatus status) {
    final index = _items.indexWhere((r) => r.id == id);
    if (index == -1) return; // ID tidak ditemukan, abaikan
    _items[index].status = status;
    notifyListeners();
  }

  void updateRating(String id, int rating, String? comment) {
    final index = _items.indexWhere((r) => r.id == id);
    if (index == -1) return;
    _items[index].rating = rating;
    if (comment != null && comment.trim().isNotEmpty) {
      _items[index].ratingComment = comment.trim();
    }
    notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }
}
