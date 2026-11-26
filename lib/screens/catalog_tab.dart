import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/book_model.dart';

class CatalogTab extends StatefulWidget {
  final String userRole;
  final Function(Book) onAddToCart;
  final Function(Book) onAskStore;

  const CatalogTab({
    super.key,
    required this.userRole,
    required this.onAddToCart,
    required this.onAskStore,
  });

  @override
  State<CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends State<CatalogTab> {
  String _searchQuery = '';
  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // Palet warna gradasi sampul buku agar tampilan katalog lebih hidup
  static const List<List<Color>> _bookCoverGradients = [
    [Color(0xFF1E3A8A), Color(0xFF3B82F6)], // Biru Royal
    [Color(0xFF0F766E), Color(0xFF14B8A6)], // Tosca Emerald
    [Color(0xFFB45309), Color(0xFFF59E0B)], // Oranye Amber
    [Color(0xFF6D28D9), Color(0xFFA855F7)], // Ungu Violet
    [Color(0xFFBE123C), Color(0xFFF43F5E)], // Merah Crimson
  ];

  List<Color> _getCoverColors(String title) {
    final hash = title.codeUnits.fold<int>(0, (prev, el) => prev + el);
    return _bookCoverGradients[hash % _bookCoverGradients.length];
  }

  /// 1. CREATE: Dialog Tambah Buku Baru
  void _showAddBookDialog() {
    final titleCtrl = TextEditingController();
    final authorCtrl = TextEditingController();
    final pubCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final stockCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Buku Baru (Admin)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Judul Buku'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: authorCtrl,
                decoration: const InputDecoration(labelText: 'Penulis'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pubCtrl,
                decoration: const InputDecoration(labelText: 'Penerbit'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Harga (Rp)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: stockCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Stok'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1A237E),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              await FirebaseFirestore.instance.collection('books').add({
                'title': titleCtrl.text.trim(),
                'author': authorCtrl.text.trim(),
                'publisher': pubCtrl.text.trim(),
                'price': int.tryParse(priceCtrl.text.trim()) ?? 50000,
                'stock': int.tryParse(stockCtrl.text.trim()) ?? 10,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Buku baru berhasil ditambahkan'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  /// 2. READ: Dialog Detail Lengkap Buku
  void _showBookDetailDialog(Book book) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.menu_book, color: Color(0xFF1A237E)),
            SizedBox(width: 8),
            Expanded(child: Text('Detail Data Buku')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow('ID Dokumen', book.id),
            const Divider(),
            _detailRow('Judul Buku', book.title),
            const SizedBox(height: 8),
            _detailRow('Penulis', book.author),
            const SizedBox(height: 8),
            _detailRow('Penerbit', book.publisher),
            const SizedBox(height: 8),
            _detailRow('Harga Satuan', _currency.format(book.price)),
            const SizedBox(height: 8),
            _detailRow(
              'Stok Tersedia',
              '${book.stock} buku (${book.stock > 0 ? "Tersedia" : "Habis"})',
            ),
          ],
        ),
        actions: [
          if (widget.userRole == 'Admin Toko')
            TextButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _showEditBookDialog(book);
              },
              icon: const Icon(Icons.edit, size: 18),
              label: const Text('Edit'),
            ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1A237E),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  /// 3. UPDATE: Dialog Edit Data & Stok Buku
  void _showEditBookDialog(Book book) {
    final titleCtrl = TextEditingController(text: book.title);
    final authorCtrl = TextEditingController(text: book.author);
    final pubCtrl = TextEditingController(text: book.publisher);
    final priceCtrl = TextEditingController(text: book.price.toString());
    final stockCtrl = TextEditingController(text: book.stock.toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Data Buku'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Judul Buku'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: authorCtrl,
                decoration: const InputDecoration(labelText: 'Penulis'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pubCtrl,
                decoration: const InputDecoration(labelText: 'Penerbit'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Harga (Rp)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: stockCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Stok'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade800,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              await FirebaseFirestore.instance
                  .collection('books')
                  .doc(book.id)
                  .update({
                'title': titleCtrl.text.trim(),
                'author': authorCtrl.text.trim(),
                'publisher': pubCtrl.text.trim(),
                'price': int.tryParse(priceCtrl.text.trim()) ?? book.price,
                'stock': int.tryParse(stockCtrl.text.trim()) ?? book.stock,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Perubahan buku berhasil disimpan'),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            },
            child: const Text('Simpan Perubahan'),
          ),
        ],
      ),
    );
  }

  /// 4. DELETE: Dialog Konfirmasi Hapus Buku
  void _showDeleteBookDialog(Book book) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Buku?'),
        content: Text(
          'Apakah Anda yakin ingin menghapus buku "${book.title}" dari katalog database?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('books')
                  .doc(book.id)
                  .delete();
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Buku "${book.title}" telah dihapus'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.userRole == 'Admin Toko';

    return Scaffold(
      backgroundColor: const Color(0xFFF1F4FB),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              backgroundColor: Colors.amber.shade700,
              foregroundColor: Colors.white,
              elevation: 4,
              onPressed: _showAddBookDialog,
              icon: const Icon(Icons.add_circle_outline),
              label: const Text(
                'Tambah Buku',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            )
          : null,
      body: Column(
        children: [
          // Header banner pencarian berwarna
          Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
            decoration: BoxDecoration(
              color: const Color(0xFF1A237E).withValues(alpha: 0.06),
              border: Border(
                bottom: BorderSide(color: Colors.indigo.shade100),
              ),
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Cari judul buku atau penerbit...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: Color(0xFF1A237E),
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.indigo.shade100),
                ),
              ),
              onChanged: (val) =>
                  setState(() => _searchQuery = val.toLowerCase()),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream:
                  FirebaseFirestore.instance.collection('books').snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final books = snapshot.data!.docs
                    .map((doc) => Book.fromFirestore(doc))
                    .where((b) =>
                        b.title.toLowerCase().contains(_searchQuery) ||
                        b.publisher.toLowerCase().contains(_searchQuery))
                    .toList();

                if (books.isEmpty) {
                  return const Center(child: Text('Buku tidak ditemukan.'));
                }

                return ListView.builder(
                  padding: EdgeInsets.fromLTRB(12, 12, 12, isAdmin ? 84 : 16),
                  itemCount: books.length,
                  itemBuilder: (context, index) {
                    final book = books[index];
                    final coverColors = _getCoverColors(book.title);

                    final Color stockBg;
                    final Color stockText;
                    if (book.stock <= 0) {
                      stockBg = Colors.red.shade100;
                      stockText = Colors.red.shade900;
                    } else if (book.stock <= 4) {
                      stockBg = Colors.amber.shade100;
                      stockText = Colors.amber.shade900;
                    } else {
                      stockBg = Colors.teal.shade50;
                      stockText = Colors.teal.shade800;
                    }

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 2.5,
                      shadowColor: coverColors[0].withValues(alpha: 0.18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: coverColors[0].withValues(alpha: 0.15),
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _showBookDetailDialog(book),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Sampul buku dengan gradasi warna
                                  Container(
                                    width: 58,
                                    height: 78,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: coverColors,
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: [
                                        BoxShadow(
                                          color: coverColors[0]
                                              .withValues(alpha: 0.3),
                                          blurRadius: 6,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: Stack(
                                      children: [
                                        Positioned(
                                          left: 6,
                                          top: 0,
                                          bottom: 0,
                                          child: Container(
                                            width: 2,
                                            color: Colors.white
                                                .withValues(alpha: 0.35),
                                          ),
                                        ),
                                        const Center(
                                          child: Icon(
                                            Icons.auto_stories_rounded,
                                            size: 30,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          book.title,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF111827),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.person_outline,
                                              size: 14,
                                              color: coverColors[0],
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                book.author,
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.grey.shade700,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.apartment_rounded,
                                              size: 14,
                                              color: coverColors[0],
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                book.publisher,
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.grey.shade700,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF1A237E)
                                                    .withValues(alpha: 0.08),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                _currency.format(book.price),
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF1A237E),
                                                ),
                                              ),
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: stockBg,
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                border: Border.all(
                                                  color: stockText.withValues(
                                                      alpha: 0.3),
                                                ),
                                              ),
                                              child: Text(
                                                'Stok: ${book.stock}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: stockText,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Divider(
                                height: 20,
                                color: Colors.grey.shade200,
                              ),
                              if (isAdmin)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            const Color(0xFF1A237E),
                                        side: const BorderSide(
                                          color: Color(0xFF1A237E),
                                        ),
                                      ),
                                      onPressed: () =>
                                          _showBookDetailDialog(book),
                                      icon: const Icon(
                                        Icons.visibility_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Detail'),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.orange.shade800,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () =>
                                          _showEditBookDialog(book),
                                      icon: const Icon(Icons.edit, size: 18),
                                      label: const Text('Edit'),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red.shade700,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () =>
                                          _showDeleteBookDialog(book),
                                      icon: const Icon(Icons.delete, size: 18),
                                      label: const Text('Hapus'),
                                    ),
                                  ],
                                )
                              else
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            const Color(0xFF00796B),
                                        side: const BorderSide(
                                          color: Color(0xFF00796B),
                                        ),
                                        backgroundColor: Colors.teal.shade50
                                            .withValues(alpha: 0.4),
                                      ),
                                      onPressed: () => widget.onAskStore(book),
                                      icon: const Icon(Icons.chat, size: 18),
                                      label: const Text('Tanya Toko'),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF1A237E),
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: book.stock > 0
                                          ? () => widget.onAddToCart(book)
                                          : null,
                                      icon: const Icon(
                                        Icons.add_shopping_cart,
                                        size: 18,
                                      ),
                                      label: const Text('Beli'),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
