import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import '../models/book_model.dart';
import 'order_tracking_screens.dart';

class CheckoutTab extends StatefulWidget {
  final Map<String, Map<String, dynamic>> cart;
  final String buyerName;
  final Function(String, int) onUpdateQty;
  final VoidCallback onClearCart;

  const CheckoutTab({
    super.key,
    required this.cart,
    required this.buyerName,
    required this.onUpdateQty,
    required this.onClearCart,
  });

  @override
  State<CheckoutTab> createState() => _CheckoutTabState();
}

class _CheckoutTabState extends State<CheckoutTab> {
  GoogleMapController? _mapController;

  // Koordinat Toko Five Book Store (Area PNL Buketrata)
  static const LatLng _storeLocation = LatLng(5.1200, 97.1583);

  // Koordinat sementara saat memilih di peta vs koordinat yang sudah dicocokkan
  LatLng _draftLocation = const LatLng(5.1801, 97.1507);
  LatLng _confirmedBuyerLocation = const LatLng(5.1801, 97.1507);
  bool _isLocationMatched = false;

  double _distanceKm = 6.74;
  bool _isLocating = false;
  bool _isProcessing = false;
  String _paymentMethod = 'Transfer Bank (BSI / BRI)';

  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    _recalculateDistance(_confirmedBuyerLocation);
  }

  void _recalculateDistance(LatLng target) {
    final meters = Geolocator.distanceBetween(
      _storeLocation.latitude,
      _storeLocation.longitude,
      target.latitude,
      target.longitude,
    );
    setState(() {
      _distanceKm = double.parse((meters / 1000).toStringAsFixed(2));
    });
  }

  void _onSelectMapPoint(LatLng point) {
    setState(() {
      _draftLocation = point;
      _isLocationMatched = false;
    });
  }

  void _confirmMatchedLocation() {
    setState(() {
      _confirmedBuyerLocation = _draftLocation;
      _isLocationMatched = true;
    });
    _recalculateDistance(_confirmedBuyerLocation);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Lokasi pengiriman dicocokkan (${_confirmedBuyerLocation.latitude.toStringAsFixed(4)}, ${_confirmedBuyerLocation.longitude.toStringAsFixed(4)}) • Jarak $_distanceKm km',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _getCurrentGpsLocation() async {
    setState(() => _isLocating = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Izin GPS ditolak, silakan ketuk titik di peta.'),
            ),
          );
        }
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      final updatedLatLng = LatLng(position.latitude, position.longitude);
      setState(() {
        _draftLocation = updatedLatLng;
        _confirmedBuyerLocation = updatedLatLng;
        _isLocationMatched = true;
      });
      _recalculateDistance(updatedLatLng);

      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(updatedLatLng, 14.0),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil GPS: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Set<Marker> get _mapMarkers => {
        Marker(
          markerId: const MarkerId('toko_five_book_store'),
          position: _storeLocation,
          infoWindow: const InfoWindow(
            title: 'Five Book Store (Toko)',
            snippet: 'Titik Pengiriman Awal',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ),
        Marker(
          markerId: const MarkerId('lokasi_pemesan'),
          position: _draftLocation,
          draggable: true,
          onDragEnd: _onSelectMapPoint,
          infoWindow: InfoWindow(
            title: 'Titik Tujuan (${widget.buyerName})',
            snippet: _isLocationMatched
                ? 'Lokasi Sudah Dicocokkan'
                : 'Klik tombol Cocokkan Lokasi Ini',
          ),
          icon:
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        ),
      };

  Set<Polyline> get _mapPolylines => {
        Polyline(
          polylineId: const PolylineId('rute_pengiriman'),
          points: [_storeLocation, _draftLocation],
          color: const Color(0xFF1A237E),
          width: 5,
        ),
      };

  int get _subtotalBooks {
    int total = 0;
    for (var item in widget.cart.values) {
      final book = item['book'] as Book;
      final qty = item['qty'] as int;
      total += book.price * qty;
    }
    return total;
  }

  int get _shippingCost {
    final cost = (_distanceKm * 3000).round();
    return cost < 5000 ? 5000 : cost;
  }

  Future<void> _processPayment() async {
    if (widget.cart.isEmpty) return;

    if (!_isLocationMatched) {
      _confirmMatchedLocation();
    }

    setState(() => _isProcessing = true);

    try {
      final db = FirebaseFirestore.instance;
      final batch = db.batch();
      final buyerUid = FirebaseAuth.instance.currentUser?.uid ?? '';

      final itemsList = [];
      for (var entry in widget.cart.entries) {
        final book = entry.value['book'] as Book;
        final qty = entry.value['qty'] as int;
        final bookRef = db.collection('books').doc(book.id);
        batch.update(bookRef, {'stock': FieldValue.increment(-qty)});

        itemsList.add({
          'title': book.title,
          'qty': qty,
          'price': book.price,
        });
      }

      final orderRef = db.collection('orders').doc();
      batch.set(orderRef, {
        'buyerId': buyerUid,
        'buyerName': widget.buyerName,
        'items': itemsList,
        'subtotal': _subtotalBooks,
        'distanceKm': _distanceKm,
        'shippingCost': _shippingCost,
        'totalPaid': _subtotalBooks + _shippingCost,
        'paymentMethod': _paymentMethod,
        'buyerLat': _confirmedBuyerLocation.latitude,
        'buyerLng': _confirmedBuyerLocation.longitude,
        'driverLat': _storeLocation.latitude,
        'driverLng': _storeLocation.longitude,
        'status': 'Menunggu Pengantaran',
        'createdAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
      widget.onClearCart();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Pembayaran berhasil! Membuka status pesanan Anda...'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BuyerOrderDetailScreen(orderId: orderRef.id),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memproses pembayaran: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Widget _buildMyOrdersSection() {
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pesanan Saya (Klik untuk Cek Pengantaran)',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('orders')
              .where('buyerId', isEqualTo: currentUid)
              .snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final docs = snapshot.data!.docs.toList();
            docs.sort((a, b) {
              final tA =
                  (a.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
              final tB =
                  (b.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
              if (tA == null || tB == null) return 0;
              return tB.compareTo(tA);
            });

            if (docs.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Belum ada riwayat pesanan yang dibayar.'),
                ),
              );
            }

            return Column(
              children: docs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final status = data['status'] ?? 'Menunggu Pengantaran';
                final items = (data['items'] as List<dynamic>? ?? []);
                final firstTitle =
                    items.isNotEmpty ? items[0]['title'] : 'Pesanan Buku';
                final extraCount =
                    items.length > 1 ? ' (+${items.length - 1} lainnya)' : '';

                Color statusColor = Colors.orange.shade800;
                if (status == 'Sedang Diantar') {
                  statusColor = Colors.blue.shade700;
                }
                if (status == 'Selesai') statusColor = Colors.green.shade700;

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.indigo.shade50,
                      child: const Icon(
                        Icons.local_shipping,
                        color: Color(0xFF1A237E),
                      ),
                    ),
                    title: Text(
                      '$firstTitle$extraCount',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Total: ${_currency.format(data['totalPaid'] ?? 0)} • Jarak: ${data['distanceKm']} km\nStatus: $status',
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              BuyerOrderDetailScreen(orderId: doc.id),
                        ),
                      );
                    },
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.cart.isNotEmpty) ...[
            const Text(
              'Daftar Pesanan Buku',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...widget.cart.entries.map((entry) {
              final book = entry.value['book'] as Book;
              final qty = entry.value['qty'] as int;
              return Card(
                child: ListTile(
                  title: Text(book.title),
                  subtitle: Text('${_currency.format(book.price)} x $qty'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => widget.onUpdateQty(book.id, -1),
                      ),
                      Text(
                        '$qty',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () => widget.onUpdateQty(book.id, 1),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Atur Titik Tujuan Pengiriman',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton.icon(
                  onPressed: _isLocating ? null : _getCurrentGpsLocation,
                  icon: const Icon(Icons.my_location),
                  label: Text(_isLocating ? 'Mencari...' : 'GPS Saya'),
                ),
              ],
            ),
            const Text(
              'Ketuk titik di peta atau geser pin biru ke lokasi tujuan Anda, lalu tekan "Cocokkan Lokasi Ini".',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 240,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _draftLocation,
                    zoom: 12.5,
                  ),
                  onMapCreated: (controller) => _mapController = controller,
                  onTap: _onSelectMapPoint,
                  markers: _mapMarkers,
                  polylines: _mapPolylines,
                  myLocationEnabled: true,
                  myLocationButtonEnabled: true,
                  zoomControlsEnabled: true,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isLocationMatched
                      ? Colors.teal.shade700
                      : const Color(0xFF1A237E),
                  foregroundColor: Colors.white,
                ),
                onPressed: _confirmMatchedLocation,
                icon: Icon(
                  _isLocationMatched ? Icons.check_circle : Icons.pin_drop,
                ),
                label: Text(
                  _isLocationMatched
                      ? 'Lokasi Sudah Dicocokkan ($_distanceKm km)'
                      : 'Cocokkan Lokasi Ini',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              color: Colors.indigo.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Jarak Toko ke Pemesan:'),
                        Text(
                          '$_distanceKm km',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Ongkos Kirim (Rp 3.000/km):'),
                        Text(
                          _currency.format(_shippingCost),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Metode Pembayaran',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _paymentMethod,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(
                  value: 'Transfer Bank (BSI / BRI)',
                  child: Text('Transfer Bank (BSI / BRI)'),
                ),
                DropdownMenuItem(
                  value: 'E-Wallet (DANA / GoPay / QRIS)',
                  child: Text('E-Wallet (DANA / GoPay / QRIS)'),
                ),
                DropdownMenuItem(
                  value: 'COD (Bayar di Tempat)',
                  child: Text('COD (Bayar di Tempat)'),
                ),
              ],
              onChanged: (val) => setState(() => _paymentMethod = val!),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Subtotal Buku'),
                        Text(_currency.format(_subtotalBooks)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Ongkos Kirim'),
                        Text(_currency.format(_shippingCost)),
                      ],
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Pembayaran',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _currency.format(_subtotalBooks + _shippingCost),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A237E),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                ),
                onPressed: _isProcessing ? null : _processPayment,
                icon: const Icon(Icons.payment),
                label: _isProcessing
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'Konfirmasi & Bayar Sekarang',
                        style: TextStyle(fontSize: 16),
                      ),
              ),
            ),
            const Divider(height: 36, thickness: 1.5),
          ],
          _buildMyOrdersSection(),
        ],
      ),
    );
  }
}
