import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/trip.dart';
import '../../services/trip_repository.dart';
import 'active_trip_screen.dart';

class AvailableTripsScreen extends StatelessWidget {
  final AppUser user;
  final TripRepository repository;

  const AvailableTripsScreen({
    super.key,
    required this.user,
    this.repository = const TripRepository.unconfigured(),
  });

  @override
  Widget build(BuildContext context) {
    if (!repository.isConfigured) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Firebase belum disiapkan. Hubungkan Firebase untuk melihat pesanan yang tersedia.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return StreamBuilder<List<Trip>>(
      stream: repository.availableTrips(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Pesanan gagal dimuat. Coba lagi.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data!.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.inbox_outlined, size: 64, color: Colors.grey),
                SizedBox(height: 8),
                Text('Belum ada permintaan jemput.'),
              ],
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.length,
          itemBuilder: (context, index) {
            final trip = snapshot.data![index];
            return Card(
              child: ListTile(
                title: Text(
                  '${trip.pickup.label} → ${trip.destination.label}',
                ),
                subtitle: Text(
                  '${trip.passengerCount} penumpang',
                ),
                trailing: _AcceptButton(
                  trip: trip,
                  user: user,
                  repository: repository,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ── BUG-5 fix: stateful tombol dengan try-catch untuk race condition ──────────

class _AcceptButton extends StatefulWidget {
  final Trip trip;
  final AppUser user;
  final TripRepository repository;

  const _AcceptButton({
    required this.trip,
    required this.user,
    required this.repository,
  });

  @override
  State<_AcceptButton> createState() => _AcceptButtonState();
}

class _AcceptButtonState extends State<_AcceptButton> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: _loading ? null : _accept,
      child: _loading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Text('Ambil'),
    );
  }

  Future<void> _accept() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      await widget.repository.acceptTrip(
        widget.trip.id,
        widget.user.uid,
        driverName: widget.user.name.trim().isEmpty
            ? 'Driver'
            : widget.user.name.trim(),
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ActiveTripScreen(
            tripId: widget.trip.id,
            driver: widget.user,
            repository: widget.repository,
          ),
        ),
      );
    } on StateError catch (e) {
      // Race condition: pesanan sudah diambil driver lain
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: Colors.orange,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal mengambil pesanan. Periksa koneksi dan coba lagi.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}
