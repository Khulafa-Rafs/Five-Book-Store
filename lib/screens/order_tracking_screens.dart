import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';

/// ============================================================================
/// 1. TAB PESANAN MASUK (KHUSUS ADMIN TOKO)
/// ============================================================================
class AdminOrdersTab extends StatelessWidget {
  const AdminOrdersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('orders')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return const Center(
            child: Text('Belum ada pesanan masuk dari pembeli.'),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;
            final buyerName = data['buyerName'] ?? 'Pembeli';
            final status = data['status'] ?? 'Menunggu Pengantaran';
            final items = (data['items'] as List<dynamic>? ?? []);
            final summaryBooks =
                items.map((e) => '${e['title']} (${e['qty']}x)').join(', ');

            Color badgeColor = Colors.orange.shade100;
            if (status == 'Sedang Diantar') badgeColor = Colors.blue.shade100;
            if (status == 'Selesai') badgeColor = Colors.green.shade100;

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                contentPadding: const EdgeInsets.all(14),
                title: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Pemesan: $buyerName',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Chip(
                      label: Text(status, style: const TextStyle(fontSize: 11)),
                      backgroundColor: badgeColor,
                    ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Buku: $summaryBooks'),
                      const SizedBox(height: 4),
                      Text(
                        'Total: ${currency.format(data['totalPaid'] ?? 0)} • Jarak: ${data['distanceKm']} km',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A237E),
                        ),
                      ),
                    ],
                  ),
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AdminOrderDetailScreen(orderId: doc.id),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

/// ============================================================================
/// 2. DETAIL PESANAN & LIVE PENGANTARAN ADMIN (ADMIN BERGERAK, PEMBELI DIAM)
/// ============================================================================
class AdminOrderDetailScreen extends StatefulWidget {
  final String orderId;
  const AdminOrderDetailScreen({super.key, required this.orderId});

  @override
  State<AdminOrderDetailScreen> createState() => _AdminOrderDetailScreenState();
}

class _AdminOrderDetailScreenState extends State<AdminOrderDetailScreen> {
  GoogleMapController? _mapController;
  StreamSubscription<Position>? _gpsSubscription;
  bool _isTrackingActive = false;

  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void dispose() {
    _gpsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _startDeliveryAndLiveTracking(
    LatLng currentDriver,
    LatLng buyerPos,
  ) async {
    await FirebaseFirestore.instance
        .collection('orders')
        .doc(widget.orderId)
        .update({
      'status': 'Sedang Diantar',
      'driverLat': currentDriver.latitude,
      'driverLng': currentDriver.longitude,
    });

    setState(() => _isTrackingActive = true);

    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse) {
        _gpsSubscription?.cancel();
        _gpsSubscription = Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 3, // Update setiap berpindah 3 meter
          ),
        ).listen((Position pos) {
          FirebaseFirestore.instance
              .collection('orders')
              .doc(widget.orderId)
              .update({
            'driverLat': pos.latitude,
            'driverLng': pos.longitude,
          });
          _mapController?.animateCamera(
            CameraUpdate.newLatLng(LatLng(pos.latitude, pos.longitude)),
          );
        });
      }
    } catch (_) {
      // Tetap berjalan menggunakan koordinat manual/simulasi jika GPS tidak tersedia
    }
  }

  // Simulasi pergerakan kurir menuju pembeli (berguna saat demo di dalam kelas/laptop)
  Future<void> _simulateMoveCloser(LatLng driverPos, LatLng buyerPos) async {
    final nextLat =
        driverPos.latitude + (buyerPos.latitude - driverPos.latitude) * 0.25;
    final nextLng =
        driverPos.longitude + (buyerPos.longitude - driverPos.longitude) * 0.25;

    await FirebaseFirestore.instance
        .collection('orders')
        .doc(widget.orderId)
        .update({
      'status': 'Sedang Diantar',
      'driverLat': nextLat,
      'driverLng': nextLng,
    });

    _mapController?.animateCamera(
      CameraUpdate.newLatLng(LatLng(nextLat, nextLng)),
    );
  }

  Future<void> _completeOrder() async {
    _gpsSubscription?.cancel();
    await FirebaseFirestore.instance
        .collection('orders')
        .doc(widget.orderId)
        .update({'status': 'Selesai'});
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pesanan ditandai Selesai!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail & Pengantaran Pesanan'),
        backgroundColor: const Color(0xFF1A237E),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .doc(widget.orderId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!.data() as Map<String, dynamic>;
          final buyerName = data['buyerName'] ?? 'Pembeli';
          final status = data['status'] ?? 'Menunggu Pengantaran';
          final items = (data['items'] as List<dynamic>? ?? []);

          final buyerLatLng = LatLng(
            (data['buyerLat'] ?? 5.1801).toDouble(),
            (data['buyerLng'] ?? 97.1507).toDouble(),
          );
          final driverLatLng = LatLng(
            (data['driverLat'] ?? 5.1200).toDouble(),
            (data['driverLng'] ?? 97.1583).toDouble(),
          );

          final liveMeters = Geolocator.distanceBetween(
            driverLatLng.latitude,
            driverLatLng.longitude,
            buyerLatLng.latitude,
            buyerLatLng.longitude,
          );
          final liveKm = (liveMeters / 1000).toStringAsFixed(2);

          final markers = {
            Marker(
              markerId: const MarkerId('posisi_admin_pengantar'),
              position: driverLatLng,
              infoWindow: const InfoWindow(
                title: 'Posisi Anda (Admin / Pengantar)',
                snippet: 'Bergerak menuju lokasi pembeli',
              ),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueOrange,
              ),
            ),
            Marker(
              markerId: const MarkerId('posisi_pembeli_tetap'),
              position: buyerLatLng,
              infoWindow: InfoWindow(
                title: 'Lokasi Pembeli ($buyerName)',
                snippet: 'Titik Tujuan (Tetap)',
              ),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueAzure,
              ),
            ),
          };

          final polylines = {
            Polyline(
              polylineId: const PolylineId('rute_live_pengantaran'),
              points: [driverLatLng, buyerLatLng],
              color: const Color(0xFF1A237E),
              width: 5,
            ),
          };

          return SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  color: Colors.indigo.shade50,
                  child: ListTile(
                    title: Text(
                      'Pemesan: $buyerName',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Metode: ${data['paymentMethod']}\nStatus: $status',
                    ),
                    trailing: Text(
                      _currency.format(data['totalPaid'] ?? 0),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Color(0xFF1A237E),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Daftar Pesanan Buku',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                ...items.map((item) => Card(
                      child: ListTile(
                        dense: true,
                        leading:
                            const Icon(Icons.book, color: Color(0xFF1A237E)),
                        title: Text(item['title'] ?? ''),
                        subtitle: Text('Jumlah: ${item['qty']} buku'),
                        trailing: Text(
                          _currency.format(
                            (item['price'] ?? 0) * (item['qty'] ?? 1),
                          ),
                        ),
                      ),
                    )),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Maps Jarak Pengantar & Pembeli',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Sisa: $liveKm km',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                      ),
                    ),
                  ],
                ),
                const Text(
                  'Pin Oranye = Admin (Bergerak) | Pin Biru = Pembeli (Diam)',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 270,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: driverLatLng,
                        zoom: 13.0,
                      ),
                      onMapCreated: (c) => _mapController = c,
                      markers: markers,
                      polylines: polylines,
                      myLocationEnabled: true,
                      zoomControlsEnabled: true,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (status != 'Selesai') ...[
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1A237E),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => _startDeliveryAndLiveTracking(
                        driverLatLng,
                        buyerLatLng,
                      ),
                      icon: const Icon(Icons.delivery_dining),
                      label: Text(
                        status == 'Sedang Diantar' || _isTrackingActive
                            ? 'Sedang Mengantar (Live GPS Aktif)'
                            : 'Antar Pesanan',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                  if (status == 'Sedang Diantar') ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _simulateMoveCloser(
                              driverLatLng,
                              buyerLatLng,
                            ),
                            icon: const Icon(Icons.navigation),
                            label: const Text('Simulasi Maju'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade700,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _completeOrder,
                            icon: const Icon(Icons.check_circle),
                            label: const Text('Pesanan Tiba'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ] else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Center(
                      child: Text(
                        'Pesanan ini sudah selesai diantar.',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// ============================================================================
/// 3. HALAMAN STATUS & LIVE TRACKING PESANAN (KHUSUS PEMBELI)
/// ============================================================================
class BuyerOrderDetailScreen extends StatefulWidget {
  final String orderId;
  const BuyerOrderDetailScreen({super.key, required this.orderId});

  @override
  State<BuyerOrderDetailScreen> createState() => _BuyerOrderDetailScreenState();
}

class _BuyerOrderDetailScreenState extends State<BuyerOrderDetailScreen> {
  GoogleMapController? _mapController;

  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Status & Lacak Pesanan'),
        backgroundColor: const Color(0xFF1A237E),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .doc(widget.orderId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!.data() as Map<String, dynamic>;
          final status = data['status'] ?? 'Menunggu Pengantaran';
          final items = (data['items'] as List<dynamic>? ?? []);

          final buyerLatLng = LatLng(
            (data['buyerLat'] ?? 5.1801).toDouble(),
            (data['buyerLng'] ?? 97.1507).toDouble(),
          );
          final driverLatLng = LatLng(
            (data['driverLat'] ?? 5.1200).toDouble(),
            (data['driverLng'] ?? 97.1583).toDouble(),
          );

          final liveMeters = Geolocator.distanceBetween(
            driverLatLng.latitude,
            driverLatLng.longitude,
            buyerLatLng.latitude,
            buyerLatLng.longitude,
          );
          final liveKm = (liveMeters / 1000).toStringAsFixed(2);

          final isDelivering = status == 'Sedang Diantar';

          final markers = {
            Marker(
              markerId: const MarkerId('kurir_admin_live'),
              position: driverLatLng,
              infoWindow: InfoWindow(
                title: 'Pengantar Five Book Store',
                snippet: isDelivering
                    ? 'Sedang bergerak menuju lokasi Anda'
                    : 'Menunggu keberangkatan dari toko',
              ),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueOrange,
              ),
            ),
            Marker(
              markerId: const MarkerId('lokasi_pembeli_saya'),
              position: buyerLatLng,
              infoWindow: const InfoWindow(
                title: 'Lokasi Tujuan Anda',
                snippet: 'Titik Pengantaran',
              ),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueAzure,
              ),
            ),
          };

          final polylines = {
            Polyline(
              polylineId: const PolylineId('rute_menuju_pembeli'),
              points: [driverLatLng, buyerLatLng],
              color: const Color(0xFF1A237E),
              width: 5,
            ),
          };

          return SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  color: isDelivering
                      ? Colors.blue.shade50
                      : (status == 'Selesai'
                          ? Colors.green.shade50
                          : Colors.orange.shade50),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          isDelivering
                              ? Icons.delivery_dining
                              : (status == 'Selesai'
                                  ? Icons.check_circle
                                  : Icons.hourglass_top),
                          size: 42,
                          color: const Color(0xFF1A237E),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isDelivering
                                    ? 'Pesanan Sedang Diantar!'
                                    : (status == 'Selesai'
                                        ? 'Pesanan Telah Tiba'
                                        : 'Pesanan Belum Diantar'),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isDelivering
                                    ? 'Admin toko sedang dalam perjalanan menuju titik Anda (Sisa jarak: $liveKm km).'
                                    : (status == 'Selesai'
                                        ? 'Terima kasih sudah berbelanja di Five Book Store.'
                                        : 'Pembayaran lunas. Menunggu Admin toko menekan tombol Antar Pesanan.'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Peta Pengantaran Real-Time',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const Text(
                  'Pin Oranye = Pengantar Toko | Pin Biru = Lokasi Anda',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 270,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: isDelivering ? driverLatLng : buyerLatLng,
                        zoom: 13.0,
                      ),
                      onMapCreated: (c) => _mapController = c,
                      markers: markers,
                      polylines: polylines,
                      zoomControlsEnabled: true,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Rincian Buku yang Dibeli',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                ...items.map((item) => Card(
                      child: ListTile(
                        dense: true,
                        title: Text(item['title'] ?? ''),
                        subtitle: Text('Qty: ${item['qty']}'),
                        trailing: Text(
                          _currency.format(
                            (item['price'] ?? 0) * (item['qty'] ?? 1),
                          ),
                        ),
                      ),
                    )),
              ],
            ),
          );
        },
      ),
    );
  }
}
