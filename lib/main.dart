// Import package utama Flutter untuk membangun UI
import 'package:flutter/material.dart';

// Import package Supabase untuk autentikasi & database
import 'package:supabase_flutter/supabase_flutter.dart';

// Import halaman-halaman yang digunakan dalam routing
import 'login_page.dart';
import 'register_page.dart';
import 'home_page.dart';

/// Fungsi utama aplikasi (entry point)
void main() async {
  // Memastikan binding Flutter sudah siap
  // Wajib dipanggil sebelum menjalankan kode async di main()
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi Supabase
  // url     : alamat project Supabase
  // anonKey : public API key untuk akses client
  await Supabase.initialize(
    url: 'https://fmxvleasoozoljjspgyc.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImZteHZsZWFzb296b2xqanNwZ3ljIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjQxNDAzMTIsImV4cCI6MjA3OTcxNjMxMn0.mGk9KN73QI6SK9lmyn1Pmg0Cw2RhDTTT5iho6FzzcWc',
  );

  // Menjalankan aplikasi Flutter
  runApp(const MyApp());
}

/// Widget utama aplikasi
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Menghilangkan banner "Debug" di pojok kanan atas
      debugShowCheckedModeBanner: false,

      // Judul aplikasi (berguna untuk task manager)
      title: 'Habit Tracker',

      // Konfigurasi tema aplikasi
      theme: ThemeData(
        // Warna utama aplikasi
        primarySwatch: Colors.deepPurple,
      ),

      // Route awal ketika aplikasi pertama kali dibuka
      initialRoute: '/login',

      // Daftar routing halaman aplikasi
      routes: {
        // Halaman login
        '/login': (context) => LoginPage(),

        // Halaman registrasi
        '/register': (context) => RegisterPage(),

        // Halaman utama setelah login
        '/home': (context) => HomePage(),
      },
    );
  }
}
