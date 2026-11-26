import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/book_model.dart';
import 'auth_screen.dart';
import 'catalog_tab.dart';
import 'chat_tab.dart';
import 'checkout_tab.dart';
import 'order_tracking_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final Map<String, Map<String, dynamic>> _cart = {};
  String? _prefilledChatMessage;
  Book? _selectedChatBook;
  String _userName = 'Pengguna';
  String _userRole = 'Pembeli';

  @override
  void initState() {
    super.initState();
    Book.seedInitialBooks();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final doc =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists && mounted) {
      setState(() {
        _userName = doc.data()?['name'] ?? 'Pengguna';
        _userRole = doc.data()?['role'] ?? 'Pembeli';
      });
    }
  }

  void _addToCart(Book book) {
    if (book.stock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stok buku ini sedang habis!')),
      );
      return;
    }
    setState(() {
      if (_cart.containsKey(book.id)) {
        final currentQty = _cart[book.id]!['qty'] as int;
        if (currentQty < book.stock) {
          _cart[book.id]!['qty'] = currentQty + 1;
        }
      } else {
        _cart[book.id] = {'book': book, 'qty': 1};
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF00796B),
        content: Text('"${book.title}" ditambahkan ke keranjang'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _askStoreAboutBook(Book book) {
    setState(() {
      _selectedChatBook = book;
      _prefilledChatMessage =
          'Halo Admin Five Book Store, saya ingin menanyakan detail buku "${book.title}". Apakah masih tersedia?';
      _currentIndex = 1;
    });
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const AuthScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _userRole == 'Admin Toko';

    final pages = [
      CatalogTab(
        userRole: _userRole,
        onAddToCart: _addToCart,
        onAskStore: _askStoreAboutBook,
      ),
      ChatTab(
        userName: _userName,
        userRole: _userRole,
        selectedBook: _selectedChatBook,
        onClearSelectedBook: () => setState(() => _selectedChatBook = null),
        initialDraft: _prefilledChatMessage,
        onDraftConsumed: () => _prefilledChatMessage = null,
      ),
      if (isAdmin)
        const AdminOrdersTab()
      else
        CheckoutTab(
          cart: _cart,
          buyerName: _userName,
          onUpdateQty: (bookId, delta) {
            setState(() {
              final item = _cart[bookId];
              if (item == null) return;
              final newQty = (item['qty'] as int) + delta;
              if (newQty <= 0) {
                _cart.remove(bookId);
              } else if (newQty <= (item['book'] as Book).stock) {
                item['qty'] = newQty;
              }
            });
          },
          onClearCart: () => setState(() => _cart.clear()),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        elevation: 2,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color(0xFF1A237E),
                Color(0xFF283593),
                Color(0xFF00695C),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.auto_stories_rounded,
                color: Colors.amberAccent,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Five Book Store',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        _userName,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: isAdmin
                              ? Colors.amber.shade600
                              : Colors.tealAccent.shade700,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _userRole,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isAdmin ? Colors.black87 : Colors.white,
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
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout_rounded),
            onPressed: _logout,
          ),
        ],
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        elevation: 8,
        indicatorColor: const Color(0xFF1A237E).withValues(alpha: 0.14),
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront, color: Color(0xFF1A237E)),
            label: 'Katalog Buku',
          ),
          const NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble, color: Color(0xFF00796B)),
            label: 'Chat Toko',
          ),
          if (isAdmin)
            const NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long, color: Color(0xFFE65100)),
              label: 'Pesanan Masuk',
            )
          else
            NavigationDestination(
              icon: Badge(
                backgroundColor: Colors.deepOrange,
                isLabelVisible: _cart.isNotEmpty,
                label: Text('${_cart.length}'),
                child: const Icon(Icons.shopping_cart_outlined),
              ),
              selectedIcon: Badge(
                backgroundColor: Colors.deepOrange,
                isLabelVisible: _cart.isNotEmpty,
                label: Text('${_cart.length}'),
                child:
                    const Icon(Icons.shopping_cart, color: Color(0xFF1A237E)),
              ),
              label: 'Bayar & Pesanan',
            ),
        ],
      ),
    );
  }
}
