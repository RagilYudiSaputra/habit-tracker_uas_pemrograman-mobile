// Import package utama Flutter untuk membangun antarmuka pengguna
import 'package:flutter/material.dart';

// Import Supabase untuk proses autentikasi (registrasi user)
// Supabase dipakai sebagai backend untuk membuat akun baru
import 'package:supabase_flutter/supabase_flutter.dart';

/// Widget halaman Register (Stateful karena ada perubahan state)
/// Stateful dipakai karena ada state dinamis: loading, error message, dan input field
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _RegisterPageState createState() => _RegisterPageState();
}

/// State dari halaman Register
/// Berisi variabel state, controller input, serta fungsi registrasi ke Supabase
class _RegisterPageState extends State<RegisterPage> {
  // Controller untuk input email
  // Fungsinya mengambil dan mengontrol teks yang diketik user pada field email
  final _emailController = TextEditingController();

  // Controller untuk input password
  // Fungsinya mengambil dan mengontrol teks yang diketik user pada field password
  final _passwordController = TextEditingController();

  // Penanda proses registrasi sedang berlangsung
  // Jika true -> tampilkan loading indicator, jika false -> tampilkan tombol register
  bool _isLoading = false;

  // Menyimpan pesan error jika registrasi gagal
  // Jika tidak null -> akan ditampilkan ke user di bawah tombol
  String? _errorMessage;

  /// Fungsi untuk melakukan registrasi pengguna menggunakan Supabase
  /// Di-trigger ketika user menekan tombol "Register"
  Future<void> _register() async {
    // Aktifkan loading dan reset pesan error
    // setState() dipakai agar UI otomatis ikut berubah
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Proses registrasi user dengan email dan password
      // trim() dipakai untuk menghapus spasi yang tidak sengaja ikut terinput
      final response = await Supabase.instance.client.auth.signUp(
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );

      // Jika terjadi error saat registrasi
      // Error bisa karena email sudah terdaftar, password kurang kuat, dll
      if (response.error != null) {
        setState(() {
          _errorMessage = response.error?.message;
        });
      } else {
        // Jika registrasi berhasil, arahkan ke halaman login
        // pushReplacementNamed -> halaman register diganti, supaya user tidak balik lagi ke register dengan tombol back
        // ignore: use_build_context_synchronously
        Navigator.pushReplacementNamed(context, '/login');
      }
    } catch (e) {
      // Menangani error tak terduga
      // Misalnya koneksi internet bermasalah atau error sistem lainnya
      setState(() {
        _errorMessage = 'An error occurred: $e';
      });
    } finally {
      // Menonaktifkan indikator loading
      // finally selalu berjalan, baik sukses maupun gagal
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Warna dasar halaman
      // Ini menjadi base color, namun di bawahnya ada Container dengan gradient
      backgroundColor: Colors.deepPurple,

      body: Container(
        width: double.infinity,

        // Background gradient halaman register
        // Tujuannya membuat tampilan lebih menarik dibanding warna polos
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
          // SingleChildScrollView mencegah overflow ketika keyboard muncul
          // Jadi tampilan tetap bisa discroll di layar kecil
          child: SingleChildScrollView(
            child: Container(
              // Margin dan padding card register
              margin: EdgeInsets.symmetric(horizontal: 25),
              padding: EdgeInsets.all(25),

              // Styling card register
              // Card dibuat semi-transparan agar background gradient tetap terlihat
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
                  // Judul halaman
                  Text(
                    "Create an Account",
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),

                  SizedBox(height: 20),

                  // ===================== EMAIL FIELD =====================
                  // Input untuk email user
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
                  // Input untuk password user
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

                  // ===================== REGISTER BUTTON =====================
                  // Bagian ini memakai kondisi:
                  // - jika _isLoading true -> tampilkan loading indicator
                  // - jika _isLoading false -> tampilkan tombol register
                  _isLoading
                      // Jika loading, tampilkan indikator proses
                      ? CircularProgressIndicator(color: Colors.white)
                      // Jika tidak loading, tampilkan tombol register
                      : ElevatedButton(
                          onPressed: _register, // Memanggil fungsi registrasi Supabase
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.yellowAccent,
                            foregroundColor: Colors.black,
                            minimumSize: Size(double.infinity, 50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            "Register",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                        ),

                  SizedBox(height: 15),

                  // ===================== ERROR MESSAGE =====================
                  // Pesan error hanya muncul jika _errorMessage tidak null
                  if (_errorMessage != null)
                    Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontSize: 14,
                      ),
                      textAlign: TextAlign.center,
                    ),

                  // ===================== LINK KE LOGIN =====================
                  // Tombol untuk kembali ke halaman login
                  // pushReplacementNamed -> supaya user tidak balik lagi ke register dari tombol back
                  TextButton(
                    onPressed: () => Navigator.pushReplacementNamed(
                        context, '/login'),
                    child: Text(
                      "Already have an account? Login",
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
