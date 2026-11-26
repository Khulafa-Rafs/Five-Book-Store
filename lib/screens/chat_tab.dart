import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../models/book_model.dart';

class ChatTab extends StatefulWidget {
  final String userName;
  final String userRole;
  final Book? selectedBook;
  final VoidCallback? onClearSelectedBook;
  final String? initialDraft;
  final VoidCallback onDraftConsumed;

  const ChatTab({
    super.key,
    required this.userName,
    required this.userRole,
    this.selectedBook,
    this.onClearSelectedBook,
    this.initialDraft,
    required this.onDraftConsumed,
  });

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  final _msgController = TextEditingController();
  String? _adminPickedBookId;

  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    if (widget.initialDraft != null) {
      _msgController.text = widget.initialDraft!;
      widget.onDraftConsumed();
    }
  }

  @override
  void didUpdateWidget(covariant ChatTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialDraft != null) {
      _msgController.text = widget.initialDraft!;
      widget.onDraftConsumed();
    }
  }

  Future<void> _sendMessage([String? quickText, Book? contextBook]) async {
    final text = (quickText ?? _msgController.text).trim();
    if (text.isEmpty) return;

    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final activeBook = contextBook ?? widget.selectedBook;
    _msgController.clear();

    await FirebaseFirestore.instance.collection('chats').add({
      'senderId': uid,
      'senderName': widget.userName,
      'senderRole': widget.userRole,
      'message': text,
      'bookId': activeBook?.id,
      'bookTitle': activeBook?.title,
      'bookPublisher': activeBook?.publisher,
      'bookPrice': activeBook?.price,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  /// Bar atas untuk PEMBELI: Tanya Cepat spesifik ke buku yang sedang diklik
  Widget _buildBuyerQuickQuestionsBar() {
    final book = widget.selectedBook;
    final hasBook = book != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: Colors.indigo.shade50,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const Text(
              'Tanya Cepat: ',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            ActionChip(
              label: Text(hasBook ? 'Cek Stok Buku Ini' : 'Cek Stok Buku'),
              onPressed: () => _sendMessage(
                hasBook
                    ? 'Halo Admin, apakah stok buku "${book.title}" masih tersedia?'
                    : 'Halo Admin, apakah stok buku yang saya cari masih tersedia?',
                book,
              ),
            ),
            const SizedBox(width: 6),
            ActionChip(
              label: const Text('Tanya Penerbit'),
              onPressed: () => _sendMessage(
                hasBook
                    ? 'Halo Admin, buku "${book.title}" terbitan penerbit mana dan siapa penulisnya?'
                    : 'Buku ini terbitan penerbit mana dan cetakan tahun berapa?',
                book,
              ),
            ),
            const SizedBox(width: 6),
            ActionChip(
              label: const Text('Tanya Harga'),
              onPressed: () => _sendMessage(
                hasBook
                    ? 'Halo Admin, berapa harga satuan dan harga grosir untuk buku "${book.title}"?'
                    : 'Berapa harga buku ini dan apakah ada diskon jika beli lebih dari 2?',
                book,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Bar atas untuk ADMIN TOKO: Jawaban Cepat otomatis dari stok, penerbit & harga buku
  Widget _buildAdminQuickRepliesBar(String? latestChatBookId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('books').snapshots(),
      builder: (context, bookSnap) {
        if (!bookSnap.hasData || bookSnap.data!.docs.isEmpty) {
          return const SizedBox.shrink();
        }

        final books =
            bookSnap.data!.docs.map((doc) => Book.fromFirestore(doc)).toList();

        final targetId = _adminPickedBookId ?? latestChatBookId;
        final targetBook = books.firstWhere(
          (b) => b.id == targetId,
          orElse: () => books.first,
        );

        final stockMsg = targetBook.stock > 0
            ? 'Halo, stok buku "${targetBook.title}" saat ini tersedia ${targetBook.stock} buku. Silakan langsung dipesan!'
            : 'Maaf, stok buku "${targetBook.title}" saat ini sedang habis.';

        final publisherMsg =
            'Buku "${targetBook.title}" diterbitkan oleh ${targetBook.publisher} (Penulis: ${targetBook.author}).';

        final priceMsg =
            'Harga buku "${targetBook.title}" adalah ${_currency.format(targetBook.price)}.';

        final fullDetailMsg =
            'Detail buku "${targetBook.title}": Penerbit ${targetBook.publisher}, Penulis ${targetBook.author}, Harga ${_currency.format(targetBook.price)}, Stok saat ini ${targetBook.stock} buku.';

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: Colors.teal.shade50,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Jawaban Cepat:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A237E),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.teal.shade200),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: targetBook.id,
                          isExpanded: true,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black87,
                            fontWeight: FontWeight.w600,
                          ),
                          items: books
                              .map(
                                (b) => DropdownMenuItem<String>(
                                  value: b.id,
                                  child: Text(
                                    b.title,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            setState(() => _adminPickedBookId = val);
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.inventory_2, size: 16),
                      label: Text('Stok: ${targetBook.stock}'),
                      onPressed: () => _sendMessage(stockMsg, targetBook),
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar: const Icon(Icons.business, size: 16),
                      label: Text('Penerbit: ${targetBook.publisher}'),
                      onPressed: () => _sendMessage(publisherMsg, targetBook),
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar: const Icon(Icons.sell, size: 16),
                      label:
                          Text('Harga: ${_currency.format(targetBook.price)}'),
                      onPressed: () => _sendMessage(priceMsg, targetBook),
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar: const Icon(Icons.info_outline, size: 16),
                      label: const Text('Kirim Info Lengkap'),
                      onPressed: () => _sendMessage(fullDetailMsg, targetBook),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Kartu lampiran buku yang muncul di dalam gelembung chat
  Widget _buildAttachedBookCard(
    Map<String, dynamic> data,
    bool isMe,
  ) {
    final title = data['bookTitle'] as String?;
    if (title == null || title.isEmpty) return const SizedBox.shrink();

    final publisher = data['bookPublisher'] as String? ?? '-';
    final price = data['bookPrice'] as int? ?? 0;

    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color:
            isMe ? Colors.white.withValues(alpha: 0.14) : Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isMe ? Colors.white24 : Colors.indigo.shade100,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isMe ? Colors.white24 : const Color(0xFF1A237E),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.menu_book, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isMe ? Colors.white : const Color(0xFF1A237E),
                  ),
                ),
                Text(
                  'Penerbit: $publisher • ${_currency.format(price)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: isMe ? Colors.white70 : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.userRole == 'Admin Toko';
    final selectedBook = widget.selectedBook;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .orderBy('timestamp', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];

        String? latestChatBookId;
        for (var doc in docs) {
          final d = doc.data() as Map<String, dynamic>;
          if (d['bookId'] != null && (d['bookId'] as String).isNotEmpty) {
            latestChatBookId = d['bookId'] as String;
            break;
          }
        }

        return Column(
          children: [
            if (isAdmin)
              _buildAdminQuickRepliesBar(latestChatBookId)
            else
              _buildBuyerQuickQuestionsBar(),
            Expanded(
              child: !snapshot.hasData
                  ? const Center(child: CircularProgressIndicator())
                  : docs.isEmpty
                      ? const Center(
                          child: Text(
                            'Belum ada pesan. Mulai chat dengan pihak toko!',
                          ),
                        )
                      : ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.all(12),
                          itemCount: docs.length,
                          itemBuilder: (context, index) {
                            final data =
                                docs[index].data() as Map<String, dynamic>;
                            final currentUid =
                                FirebaseAuth.instance.currentUser?.uid;

                            final isMe = (currentUid != null &&
                                    currentUid.isNotEmpty &&
                                    data['senderId'] == currentUid) ||
                                (data['senderName'] == widget.userName &&
                                    data['senderRole'] == widget.userRole);

                            final isStore = data['senderRole'] == 'Admin Toko';
                            final ts = data['timestamp'] as Timestamp?;
                            final timeStr = ts != null
                                ? DateFormat('HH:mm').format(ts.toDate())
                                : '...';

                            return Align(
                              alignment: isMe
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(context).size.width * 0.78,
                                ),
                                decoration: BoxDecoration(
                                  color: isMe
                                      ? const Color(0xFF1A237E)
                                      : (isStore
                                          ? Colors.teal.shade50
                                          : Colors.grey.shade200),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(14),
                                    topRight: const Radius.circular(14),
                                    bottomLeft: Radius.circular(isMe ? 14 : 2),
                                    bottomRight: Radius.circular(isMe ? 2 : 14),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${data['senderName']} • ${data['senderRole']}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: isMe
                                            ? Colors.white70
                                            : const Color(0xFF1A237E),
                                      ),
                                    ),
                                    // Tampilan kartu buku di dalam bubble chat
                                    if (!isStore)
                                      _buildAttachedBookCard(data, isMe),
                                    const SizedBox(height: 2),
                                    Text(
                                      data['message'] ?? '',
                                      style: TextStyle(
                                        color: isMe
                                            ? Colors.white
                                            : Colors.black87,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Align(
                                      alignment: Alignment.bottomRight,
                                      child: Text(
                                        timeStr,
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isMe
                                              ? Colors.white60
                                              : Colors.black45,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
            // Preview kartu buku tepat di atas kolom input Pembeli
            if (!isAdmin && selectedBook != null)
              Container(
                margin: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.indigo.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.indigo.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.book, color: Color(0xFF1A237E)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selectedBook.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Color(0xFF1A237E),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Penerbit: ${selectedBook.publisher} • ${_currency.format(selectedBook.price)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.onClearSelectedBook != null)
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: widget.onClearSelectedBook,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: InputDecoration(
                        hintText: 'Tulis pesan...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 16),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: const Color(0xFF1A237E),
                    child: IconButton(
                      icon: const Icon(Icons.send, color: Colors.white),
                      onPressed: () => _sendMessage(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
