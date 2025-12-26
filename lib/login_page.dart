// Import package utama Flutter untuk membangun UI
import 'package:flutter/material.dart';

// Import Supabase untuk autentikasi user
// Digunakan untuk proses login menggunakan email dan password
import 'package:supabase_flutter/supabase_flutter.dart';

/// Widget halaman Login
/// Menggunakan StatefulWidget karena terdapat perubahan state
/// seperti loading dan pesan error
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _LoginPageState createState() => _LoginPageState();
}

/// State dari LoginPage
/// Berisi controller input, state loading, error, dan fungsi login
class _LoginPageState extends State<LoginPage> {
  // Controller untuk input email
  // Digunakan untuk mengambil nilai email yang diketik user
  final _emailController = TextEditingController();

  // Controller untuk input password
  // Digunakan untuk mengambil nilai password yang diketik user
  final _passwordController = TextEditingController();

  // Variabel penanda apakah proses login sedang berlangsung
  // true  -> tampilkan loading
  // false -> tampilkan tombol login
  bool _isLoading = false;

  // Menyimpan pesan error jika login gagal
  // Jika tidak null, pesan akan ditampilkan ke layar
  String? _errorMessage;

  /// Fungsi login menggunakan Supabase Auth
  /// Dipanggil ketika user menekan tombol "Login"
  Future<void> _login() async {
    // Aktifkan loading dan reset pesan error
    // setState digunakan agar UI ikut diperbarui
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Proses login menggunakan email dan password
      // trim() digunakan untuk menghapus spasi yang tidak sengaja terinput
      final response = await Supabase.instance.client.auth.signIn(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // Jika terjadi error saat login
      // Contoh: email tidak terdaftar atau password salah
      if (response.error != null) {
        setState(() {
          _errorMessage = response.error?.message;
        });
      } else {
        // Jika login berhasil, arahkan user ke halaman home
        // pushReplacementNamed digunakan agar user tidak bisa kembali ke login
        // ignore: use_build_context_synchronously
        Navigator.pushReplacementNamed(context, '/home');
      }
    } catch (e) {
      // Menangani error yang tidak terduga
      // Misalnya masalah koneksi internet atau error sistem
      setState(() {
        _errorMessage = 'An error occurred: $e';
      });
    } finally {
      // Menonaktifkan indikator loading
      // Bagian ini selalu dijalankan baik sukses maupun gagal
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Warna dasar halaman
      backgroundColor: Colors.deepPurple,

      body: Container(
        width: double.infinity,

        // Background gradient halaman login
        // Digunakan agar tampilan lebih menarik
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.deepPurple.shade800,
              Colors.deepPurple.shade400,
              Colors.purpleAccent,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),

        child: Center(
          // SingleChildScrollView mencegah overflow saat keyboard muncul
          child: SingleChildScrollView(
            child: Container(
              // Margin dan padding card login
              margin: EdgeInsets.symmetric(horizontal: 25),
              padding: EdgeInsets.all(25),

              // Styling card login
              // Card dibuat semi transparan agar background tetap terlihat
              decoration: BoxDecoration(
                // ignore: deprecated_member_use
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
                // ignore: deprecated_member_use
                border: Border.all(color: Colors.white.withOpacity(0.3)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 15,
                  ),
                ],
              ),

              child: Column(
                children: [
                  // Judul halaman login
                  Text(
                    "Welcome Back",
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),

                  SizedBox(height: 20),

                  // ===================== EMAIL FIELD =====================
                  // Input field untuk email user
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: "Email",
                      labelStyle: TextStyle(color: Colors.white),
                      prefixIcon: Icon(Icons.email, color: Colors.white),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.white),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide:
                            BorderSide(color: Colors.yellowAccent),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),

                  SizedBox(height: 16),

                  // ===================== PASSWORD FIELD =====================
                  // Input field untuk password user
                  TextField(
                    controller: _passwordController,
                    obscureText: true, // Menyembunyikan karakter password
                    style: TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: "Password",
                      labelStyle: TextStyle(color: Colors.white),
                      prefixIcon: Icon(Icons.lock, color: Colors.white),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.white),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide:
                            BorderSide(color: Colors.yellowAccent),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),

                  SizedBox(height: 25),

                  // ===================== LOGIN BUTTON =====================
                  // Jika _isLoading bernilai true, tampilkan loading
                  // Jika false, tampilkan tombol login
                  _isLoading
                      // Spinner indikator proses login
                      ? CircularProgressIndicator(color: Colors.white)
                      // Tombol login
                      : ElevatedButton(
                          onPressed: _login, // Memanggil fungsi login
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.yellowAccent,
                            foregroundColor: Colors.black,
                            minimumSize: Size(double.infinity, 50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            "Login",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                        ),

                  SizedBox(height: 15),

                  // ===================== ERROR MESSAGE =====================
                  // Pesan error hanya ditampilkan jika _errorMessage tidak null
                  if (_errorMessage != null)
                    Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontSize: 14,
                      ),
                      textAlign: TextAlign.center,
                    ),

                  // ===================== LINK KE REGISTER =====================
                  // Navigasi ke halaman register jika user belum punya akun
                  TextButton(
                    onPressed: () => Navigator.pushReplacementNamed(
                        context, '/register'),
                    child: Text(
                      "Don't have an account? Register",
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
