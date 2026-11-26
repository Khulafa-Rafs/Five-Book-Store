import 'package:cloud_firestore/cloud_firestore.dart';

class Book {
  final String id;
  final String title;
  final String author;
  final String publisher;
  final int price;
  final int stock;

  Book({
    required this.id,
    required this.title,
    required this.author,
    required this.publisher,
    required this.price,
    required this.stock,
  });

  factory Book.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Book(
      id: doc.id,
      title: data['title'] ?? '',
      author: data['author'] ?? '',
      publisher: data['publisher'] ?? '',
      price: (data['price'] ?? 0) as int,
      stock: (data['stock'] ?? 0) as int,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'author': author,
      'publisher': publisher,
      'price': price,
      'stock': stock,
    };
  }

  static Future<void> seedInitialBooks() async {
    final collection = FirebaseFirestore.instance.collection('books');
    final snapshot = await collection.limit(1).get();
    if (snapshot.docs.isNotEmpty) return;

    final sampleBooks = [
      {
        'title': 'Pemrograman Flutter & Dart Modern',
        'author': 'Budi Raharjo',
        'publisher': 'Informatika Bandung',
        'price': 115000,
        'stock': 12,
      },
      {
        'title': 'Jaringan Komputer & Administrasi Server',
        'author': 'Onno W. Purbo',
        'publisher': 'Andi Publisher',
        'price': 98000,
        'stock': 8,
      },
      {
        'title': 'Keamanan Siber & Analisis Jaringan',
        'author': 'Rinaldi Munir',
        'publisher': 'Erlangga',
        'price': 135000,
        'stock': 5,
      },
      {
        'title': 'Cloud Computing & Arsitektur Firebase',
        'author': 'Eko Kurniawan',
        'publisher': 'Elex Media Komputindo',
        'price': 89000,
        'stock': 15,
      },
      {
        'title': 'Sistem Tertanam & Internet of Things',
        'author': 'Abdul Kadir',
        'publisher': 'Andi Publisher',
        'price': 105000,
        'stock': 10,
      },
    ];

    for (var book in sampleBooks) {
      await collection.add(book);
    }
  }
}
