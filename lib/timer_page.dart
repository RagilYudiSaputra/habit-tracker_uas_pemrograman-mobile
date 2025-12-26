import 'dart:async'; // Untuk menggunakan Timer (counting per detik)
import 'package:flutter/material.dart'; // UI Flutter
import 'package:supabase_flutter/supabase_flutter.dart'; // Koneksi Supabase (ambil data & simpan record)

class TimerPage extends StatefulWidget {
  const TimerPage({super.key});

  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> {
  // Instance Supabase client (dipakai untuk query database)
  final _supabaseClient = Supabase.instance.client;

  // Flag loading saat mengambil daftar habit aktif hari ini
  bool _loadingHabits = true;

  // List habit yang aktif untuk hari ini (hasil filter dari start_date & end_date)
  List<Map<String, dynamic>> _todayHabits = [];

  // Habit yang sedang dipilih user pada dropdown
  Map<String, dynamic>? _selectedHabit;

  // Durasi waktu yang sudah berjalan pada timer
  Duration _elapsed = Duration.zero;

  // Object timer yang akan berjalan tiap 1 detik
  Timer? _timer;

  // Status apakah timer sedang berjalan atau tidak
  bool _isRunning = false;

  @override
  void initState() {
    super.initState();
    // Saat halaman dibuka, langsung ambil habit aktif untuk hari ini
    _fetchTodayHabits();
  }

  @override
  void dispose() {
    // Pastikan timer dihentikan ketika halaman ditutup untuk mencegah memory leak
    _timer?.cancel();
    super.dispose();
  }

  // ------------------ FETCH HABIT HARI INI ------------------
  // Fungsi untuk mengambil habit dari tabel 'habits'
  // Lalu memfilter hanya habit yang aktif pada tanggal hari ini

  Future<void> _fetchTodayHabits() async {
    // Aktifkan indikator loading
    setState(() => _loadingHabits = true);

    // Ambil tanggal hari ini (full date-time)
    final today = DateTime.now();

    // Ubah menjadi date-only (jam 00:00) agar perbandingan tanggal lebih aman
    final todayDateOnly = DateTime(today.year, today.month, today.day);

    try {
      // Ambil data habit dari Supabase
      // Hanya kolom yang dibutuhkan untuk timer: id, name, start_date, end_date
      // Diurutkan berdasarkan start_date
      final response = await _supabaseClient
          .from('habits')
          .select('id, name, start_date, end_date')
          .order('start_date', ascending: true)
          .execute();

      // Jika query Supabase error
      if (response.error != null) {
        // ignore: avoid_print
        print('Error fetching habits for timer: ${response.error?.message}');
        setState(() => _loadingHabits = false);
        return;
      }

      // Convert data hasil query menjadi List<Map<String, dynamic>>
      final List<Map<String, dynamic>> allHabits =
          List<Map<String, dynamic>>.from(response.data ?? []);

      // Filter habit: hanya yang start_date <= today <= end_date
      final filtered = allHabits.where((habit) {
        final startRaw = habit['start_date'];
        final endRaw = habit['end_date'];

        // Jika start_date atau end_date kosong, habit tidak dihitung aktif
        if (startRaw == null || endRaw == null) return false;

        // Parsing tanggal dari string Supabase ke DateTime
        final startDate = DateTime.parse(startRaw.toString());
        final endDate = DateTime.parse(endRaw.toString());

        // Ubah ke date-only (jam 00:00) untuk perbandingan tanggal saja
        final startOnly =
            DateTime(startDate.year, startDate.month, startDate.day);
        final endOnly = DateTime(endDate.year, endDate.month, endDate.day);

        // today >= start_date
        final isAfterOrEqualStart = !todayDateOnly.isBefore(startOnly);

        // today <= end_date
        final isBeforeOrEqualEnd = !todayDateOnly.isAfter(endOnly);

        // Habit aktif hanya jika memenuhi kedua kondisi di atas
        return isAfterOrEqualStart && isBeforeOrEqualEnd;
      }).toList();

      // Simpan hasil filter ke state + set habit default (habit pertama jika ada)
      setState(() {
        _todayHabits = filtered;
        _selectedHabit = _todayHabits.isNotEmpty ? _todayHabits.first : null;
        _loadingHabits = false;
      });
    } catch (e) {
      // Menangani error tak terduga (misal masalah parsing / koneksi)
      // ignore: avoid_print
      print('Exception fetching habits for timer: $e');
      setState(() => _loadingHabits = false);
    }
  }

  // ------------------ TIMER LOGIC ------------------
  // Bagian inti untuk start, pause, reset timer, serta format tampilan durasi

  void _startTimer() {
    // Jika sudah running, jangan buat timer baru (mencegah dobel timer)
    if (_isRunning) return;

    // Timer.periodic berjalan setiap 1 detik
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      // Setiap detik, _elapsed ditambah 1 detik
      setState(() {
        _elapsed += const Duration(seconds: 1);
      });
    });

    // Tandai status timer sedang berjalan
    setState(() => _isRunning = true);
  }

  void _pauseTimer() {
    // Stop timer (tidak mengubah _elapsed, hanya berhenti menghitung)
    _timer?.cancel();
    setState(() => _isRunning = false);
  }

  void _resetTimer() {
    // Stop timer lalu reset nilai durasi ke 0
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _elapsed = Duration.zero;
    });
  }

  // Mengubah Duration menjadi format tampilan:
  // - Jika ada jam: HH:MM:SS
  // - Jika tidak ada jam: MM:SS
  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  // Membuat key tanggal format "YYYY-MM-DD"
  // Dipakai untuk menyimpan record per hari pada tabel habit_records
  String _dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  // Simpan ke habit_records dan tandai done = true untuk hari ini
  // Fungsinya: setelah timer selesai, user bisa menandai habit sudah dilakukan hari ini
  Future<void> _saveAndMarkDone() async {
    // Validasi: harus pilih habit dulu
    if (_selectedHabit == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih habit terlebih dahulu.')),
      );
      return;
    }

    // Validasi: timer harus berjalan minimal 1 detik
    if (_elapsed.inSeconds == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timer belum berjalan. Jalankan dulu sebelum disimpan.'),
        ),
      );
      return;
    }

    // Ambil habit_id dari habit yang dipilih
    final habitId = _selectedHabit!['id'] as int;

    // Ambil tanggal hari ini untuk record_date
    final today = DateTime.now();
    final recordDateStr = _dateKey(today);

    try {
      // Upsert ke tabel habit_records:
      // - Jika record hari ini sudah ada, akan di-update
      // - Jika belum ada, akan dibuat baru
      final response = await _supabaseClient.from('habit_records').upsert({
        'habit_id': habitId,
        'record_date': recordDateStr,
        'done': true,
      }).execute();

      // Jika gagal simpan ke Supabase
      if (response.error != null) {
        // ignore: avoid_print
        print('Error upsert habit_records from timer: ${response.error?.message}');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menyimpan ke database.')),
        );
        return;
      }

      // Jika berhasil, tampilkan notifikasi sukses
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Berhasil! "${_selectedHabit!['name']}" ditandai selesai hari ini.',
          ),
        ),
      );

      // Setelah sukses, timer dihentikan dan di-reset
      _pauseTimer();
      _resetTimer();
    } catch (e) {
      // Error tak terduga saat simpan
      // ignore: avoid_print
      print('Exception saveAndMarkDone: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Terjadi kesalahan saat menyimpan.')),
      );
    }
  }

  // ------------------ UI ------------------
  // Bagian tampilan halaman Timer:
  // - Header
  // - Card pilih habit (dropdown)
  // - Lingkaran timer + tombol Start/Pause/Reset
  // - Tombol Simpan & Tandai Selesai

  @override
  Widget build(BuildContext context) {
    // Nama habit yang ditampilkan pada bagian timer (fallback jika belum ada pilihan)
    final habitName =
        (_selectedHabit?['name'] ?? 'Belum ada habit dipilih').toString();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: SafeArea(
        // RefreshIndicator memungkinkan user pull-to-refresh untuk reload habit hari ini
        child: RefreshIndicator(
          onRefresh: _fetchTodayHabits,
          color: Colors.deepPurple,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Header bagian atas (judul + subtitle + tombol back)
              SliverToBoxAdapter(
                child: _HeaderTimer(
                  title: 'Timer Habit',
                  subtitle: 'Fokus sebentar. Konsisten itu menang pelan-pelan 🔥',
                  onBack: () =>
                      Navigator.canPop(context) ? Navigator.pop(context) : null,
                ),
              ),

              // Jika masih loading data habit -> tampilkan loading full halaman
              if (_loadingHabits)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      children: [
                        // CARD PILIH HABIT (Dropdown habit aktif hari ini)
                        _Card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Pilih Habit Hari Ini',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 8),

                              // Jika tidak ada habit aktif hari ini, tampilkan pesan
                              if (_todayHabits.isEmpty)
                                Text(
                                  'Tidak ada habit aktif untuk hari ini.\nAtur tanggal habit di halaman utama ya.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                )
                              else
                                // Dropdown untuk memilih habit aktif
                                DropdownButtonFormField<Map<String, dynamic>>(
                                  value: _selectedHabit,
                                  items: _todayHabits.map((habit) {
                                    return DropdownMenuItem<Map<String, dynamic>>(
                                      value: habit,
                                      child: Text(
                                        (habit['name'] ?? '').toString(),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    // Saat user memilih habit lain, update state
                                    setState(() => _selectedHabit = val);
                                  },
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: const Color(0xFFF3F4F6),
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 12,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // TIMER CIRCLE (tampilan waktu + motivasi + tombol kontrol)
                        _Card(
                          child: Column(
                            children: [
                              // Nama habit yang sedang dipilih
                              Text(
                                habitName,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              const SizedBox(height: 8),

                              // Teks motivasi berubah sesuai status timer
                              Text(
                                _isRunning
                                    ? 'Gaskeun! 1 menit fokus lebih baik dari 1 jam rencana 😄'
                                    : 'Tekan Start, lalu fokus tanpa distraksi.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Lingkaran luar (gradient + shadow) untuk efek visual
                              Container(
                                width: 190,
                                height: 190,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF5B2EFF), Color(0xFF8E5CFF)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.14),
                                      blurRadius: 14,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  // Lingkaran dalam (background putih untuk teks timer)
                                  child: Container(
                                    width: 154,
                                    height: 154,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.06),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Center(
                                      // Teks durasi timer yang sudah berjalan
                                      child: Text(
                                        _formatDuration(_elapsed),
                                        style: const TextStyle(
                                          fontSize: 34,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.deepPurple,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 16),

                              // BUTTONS (Start/Pause dan Reset)
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      // Jika belum pilih habit, tombol dinonaktifkan
                                      // Jika sudah pilih habit:
                                      // - jika running -> tombol Pause
                                      // - jika tidak -> tombol Start
                                      onPressed: _selectedHabit == null
                                          ? null
                                          : (_isRunning ? _pauseTimer : _startTimer),
                                      icon: Icon(
                                        _isRunning
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                      ),
                                      label: Text(_isRunning ? 'Pause' : 'Start'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF16A34A), // ✅ HIJAU
                                        foregroundColor: Colors.white,
                                        padding:
                                            const EdgeInsets.symmetric(vertical: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        elevation: 0,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      // Reset hanya bisa jika timer sudah berjalan (elapsed > 0)
                                      onPressed:
                                          _elapsed.inSeconds == 0 ? null : _resetTimer,
                                      icon: const Icon(Icons.refresh_rounded),
                                      label: const Text('Reset'),
                                      style: OutlinedButton.styleFrom(
                                        padding:
                                            const EdgeInsets.symmetric(vertical: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        side: BorderSide(color: Colors.grey.shade300),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 12),

                        // SAVE BUTTON (simpan record dan tandai habit selesai hari ini)
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _saveAndMarkDone,
                            icon: const Icon(Icons.check_circle_rounded),
                            label: const Text('Simpan & Tandai Selesai'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF5B2EFF), // ✅ UNGU
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              elevation: 0,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===================== WIDGETS =====================
// Bagian bawah ini adalah widget pendukung untuk UI:
// - _HeaderTimer: header cantik dengan gradient, back button, judul, dan subtitle
// - _Card: wrapper card agar layout konsisten (padding, border, shadow)

class _HeaderTimer extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback? onBack;

  const _HeaderTimer({
    required this.title,
    required this.subtitle,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF5B2EFF), Color(0xFF8E5CFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          // Tombol kembali ke halaman sebelumnya
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            tooltip: 'Kembali',
          ),
          const SizedBox(width: 4),
          // Icon timer sebagai identitas halaman
          const Icon(Icons.timer_rounded, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Judul halaman timer
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                // Subtitle (motivasi)
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontSize: 12,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;

  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        // Warna putih sebagai card container
        color: Colors.white,

        // Radius untuk tampilan modern
        borderRadius: BorderRadius.circular(18),

        // Border tipis untuk pembatas
        border: Border.all(color: Colors.grey.shade200),

        // Shadow untuk efek elevasi
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      // Isi card dikirim dari luar melalui parameter child
      child: child,
    );
  }
}
