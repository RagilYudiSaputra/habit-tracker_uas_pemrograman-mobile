import 'dart:math' as math; // Untuk perhitungan matematis (dipakai untuk menggambar progress ring)

import 'package:flutter/material.dart'; // Komponen UI Flutter
import 'package:supabase_flutter/supabase_flutter.dart'; // Koneksi Supabase untuk ambil data habits, categories, dan habit_records

// ===================== HALAMAN HABIT (LIST + SEARCH + DETAIL) =====================
// Halaman ini menampilkan semua habit yang sudah dibuat user.
// Fitur utama: ambil data dari Supabase, tampilkan list, search (habit/kategori), dan buka halaman detail analisis.
class HabitPage extends StatefulWidget {
  const HabitPage({super.key});

  @override
  State<HabitPage> createState() => _HabitPageState();
}

class _HabitPageState extends State<HabitPage> {
  // Instance Supabase client untuk query database
  final _supabaseClient = Supabase.instance.client;

  // Flag loading untuk dua sumber data: habits dan categories
  bool _loadingHabits = true;
  bool _loadingCategories = true;

  // List data habits dan categories dari Supabase
  List<Map<String, dynamic>> _habits = [];
  List<Map<String, dynamic>> _categories = [];

  // Search controller + query yang dipakai untuk filter list
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();

    // Saat halaman dibuka, ambil categories dan habits sekaligus
    _fetchCategories();
    _fetchHabits();

    // Listener search bar: setiap user mengetik, update query dan UI otomatis filter
    _searchController.addListener(() {
      setState(() {
        _query = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    // Bersihkan controller untuk mencegah memory leak
    _searchController.dispose();
    super.dispose();
  }

  // ------------------ CATEGORY LOGIC ------------------
  // Bagian ini khusus untuk mengambil dan memetakan kategori (nama + icon) berdasarkan category_id dari habit.

  Future<void> _fetchCategories() async {
    // Aktifkan indikator loading kategori
    setState(() => _loadingCategories = true);

    // Query supabase: ambil id, name, icon dari tabel categories
    final response = await _supabaseClient
        .from('categories')
        .select('id, name, icon')
        .order('name', ascending: true)
        .execute();

    // Jika error saat fetch categories
    if (response.error != null) {
      // ignore: avoid_print
      print('Error fetching categories: ${response.error?.message}');
      setState(() => _loadingCategories = false);
      return;
    }

    // Simpan categories ke state
    setState(() {
      _categories = List<Map<String, dynamic>>.from(response.data as List);
      _loadingCategories = false;
    });
  }

  // Cari kategori berdasarkan category_id yang tersimpan di habit
  // Output: Map kategori (id, name, icon) atau null jika tidak ditemukan
  Map<String, dynamic>? _findCategory(int? categoryId) {
    if (categoryId == null) return null;

    final found = _categories.firstWhere(
      (cat) => cat['id'] == categoryId,
      orElse: () => <String, dynamic>{},
    );

    // Jika tidak ketemu, kembalikan null
    if (found.isEmpty) return null;
    return found;
  }

  // Mengubah string iconName dari database menjadi IconData Flutter
  IconData _getCategoryIcon(String? iconName) {
    switch (iconName) {
      case 'fitness_center':
        return Icons.fitness_center;
      case 'menu_book':
        return Icons.menu_book;
      case 'self_improvement':
        return Icons.self_improvement;
      case 'work':
        return Icons.work;
      case 'local_dining':
        return Icons.local_dining;
      case 'bedtime':
        return Icons.bedtime;
      case 'sports_esports':
        return Icons.sports_esports;
      case 'music_note':
        return Icons.music_note;
      case 'pets':
        return Icons.pets;
      case 'brush':
        return Icons.brush;
      case 'favorite':
        return Icons.favorite;
      case 'directions_run':
        return Icons.directions_run;
      default:
        // Default icon jika iconName tidak dikenali
        return Icons.check_circle_outline;
    }
  }

  // ------------------ HABIT LOGIC ------------------
  // Bagian ini untuk mengambil daftar habit dari Supabase dan menyediakan fitur refresh + filter search.

  Future<void> _fetchHabits() async {
    // Aktifkan indikator loading habits
    setState(() => _loadingHabits = true);

    // Query supabase: ambil data habit (id, name, category_id, start_date, end_date)
    // Diurutkan berdasarkan start_date terbaru dulu (descending)
    final response = await _supabaseClient
        .from('habits')
        .select('id, name, category_id, start_date, end_date')
        .order('start_date', ascending: false)
        .execute();

    // Jika error saat fetch habits
    if (response.error != null) {
      // ignore: avoid_print
      print('Error fetching habits: ${response.error?.message}');
      setState(() => _loadingHabits = false);
      return;
    }

    // Simpan habits ke state
    setState(() {
      _habits = List<Map<String, dynamic>>.from(response.data as List);
      _loadingHabits = false;
    });
  }

  // Pull-to-refresh: refresh categories dan habits sekaligus
  Future<void> _refreshAll() async {
    await Future.wait([
      _fetchCategories(),
      _fetchHabits(),
    ]);
  }

  // Format rentang tanggal start - end untuk ditampilkan di card habit
  String _formatRange(DateTime? startDate, DateTime? endDate) {
    if (startDate == null || endDate == null) {
      return 'Rentang tanggal tidak valid';
    }

    String f(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    return '${f(startDate)} - ${f(endDate)}';
  }

  // Filter list habits berdasarkan query search:
  // - cocokkan ke nama habit
  // - atau cocokkan ke nama kategori
  List<Map<String, dynamic>> get _filteredHabits {
    if (_query.isEmpty) return _habits;

    return _habits.where((h) {
      final name = (h['name'] ?? '').toString().toLowerCase();
      final cat = _findCategory(h['category_id'] as int?);
      final catName = (cat?['name'] ?? '').toString().toLowerCase();

      return name.contains(_query) || catName.contains(_query);
    }).toList();
  }

  // ------------------ UI ------------------
  // Bagian ini menampilkan:
  // - Header + search bar
  // - Loading state
  // - Empty state
  // - List habit (tap -> detail page analisis)

  @override
  Widget build(BuildContext context) {
    // loading dianggap selesai jika habits dan categories sudah ter-load
    final isLoading = _loadingHabits || _loadingCategories;

    // list hasil filter (atau full list jika query kosong)
    final list = _filteredHabits;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshAll, // pull-to-refresh
          color: Colors.deepPurple,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Header halaman (judul, deskripsi, search bar, dan tombol back)
              SliverToBoxAdapter(
                child: _Header(
                  title: 'Rekam Habit',
                  subtitle: 'Lihat semua habit yang kamu buat & analisis progresnya.',
                  controller: _searchController,
                  total: _habits.length,

                  // Tombol back: kembali ke halaman sebelumnya (misal Home)
                  onBack: () {
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                      return;
                    }
                    // Jika ini root page, bisa diarahkan ke route home (opsional)
                    // Navigator.pushReplacementNamed(context, '/home');
                  },
                ),
              ),

              // Jika loading, tampilkan spinner
              if (isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )

              // Jika sudah tidak loading tapi list kosong, tampilkan empty state
              else if (list.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyState(
                    query: _query,
                    onClear: () => _searchController.clear(),
                  ),
                )

              // Jika ada data, tampilkan list habit
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
                  sliver: SliverList.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final habit = list[index];

                      // Parse start & end date dari DB (string) menjadi DateTime
                      final startDate =
                          DateTime.tryParse(habit['start_date'].toString());
                      final endDate =
                          DateTime.tryParse(habit['end_date'].toString());

                      // Ambil kategori habit berdasarkan category_id
                      final category =
                          _findCategory(habit['category_id'] as int?);

                      // Nama kategori + icon
                      final categoryName =
                          (category?['name'] ?? 'Tanpa kategori').toString();
                      final iconName = category?['icon']?.toString();
                      final iconData = _getCategoryIcon(iconName);

                      // Nama habit
                      final habitName = (habit['name'] ?? '').toString();

                      // Hero tag dipakai untuk animasi transisi ke detail page
                      final heroTag = 'habit_${habit['id']}';

                      // Card habit: tap -> detail page
                      return _HabitCard(
                        heroTag: heroTag,
                        title: habitName,
                        category: categoryName,
                        range: _formatRange(startDate, endDate),
                        iconData: iconData,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => HabitDetailPage(
                                habit: habit,
                                category: category,
                                heroTag: heroTag,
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
        ),
      ),
    );
  }
}

// ==========================================================
// DETAIL PAGE: Hasil Analisis (READ-ONLY, dari DB)
// ==========================================================
// Halaman detail menampilkan:
// - informasi habit (nama, kategori, rentang)
// - progress keseluruhan (% selesai)
// - grid harian (tiap tanggal done / belum)
class HabitDetailPage extends StatefulWidget {
  final Map<String, dynamic> habit; // Data habit yang dipilih dari list
  final Map<String, dynamic>? category; // Data kategori habit (opsional)
  final String heroTag; // Tag untuk animasi Hero

  const HabitDetailPage({
    super.key,
    required this.habit,
    this.category,
    required this.heroTag,
  });

  @override
  State<HabitDetailPage> createState() => _HabitDetailPageState();
}

class _HabitDetailPageState extends State<HabitDetailPage> {
  // Supabase client untuk ambil data habit_records
  final _supabaseClient = Supabase.instance.client;

  // Tanggal start dan end dari habit
  late DateTime _startDate;
  late DateTime _endDate;

  // List semua tanggal (hari) di antara start - end
  late List<DateTime> _days;

  // Flag loading saat ambil data habit_records
  bool _loading = true;

  /// Map tanggal (YYYY-MM-DD) -> done?
  Map<String, bool> _dayStatus = {};

  @override
  void initState() {
    super.initState();

    // Siapkan list tanggal range habit
    _initDates();

    // Ambil record done dari tabel habit_records
    _fetchRecords();
  }

  // Inisialisasi rentang tanggal dan generate list hari dari start sampai end
  void _initDates() {
    _startDate = DateTime.parse(widget.habit['start_date'].toString());
    _endDate = DateTime.parse(widget.habit['end_date'].toString());

    // Set ke date-only (00:00) untuk konsistensi perbandingan
    _startDate = DateTime(_startDate.year, _startDate.month, _startDate.day);
    _endDate = DateTime(_endDate.year, _endDate.month, _endDate.day);

    // Generate list hari dari start sampai end
    _days = [];
    DateTime current = _startDate;
    while (!current.isAfter(_endDate)) {
      _days.add(current);
      current = current.add(const Duration(days: 1));
    }
  }

  // Format tanggal jadi key "YYYY-MM-DD" agar cocok dengan record_date
  String _formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  // Mapping iconName kategori menjadi IconData (sama seperti di list)
  IconData _getCategoryIcon(String? iconName) {
    switch (iconName) {
      case 'fitness_center':
        return Icons.fitness_center;
      case 'menu_book':
        return Icons.menu_book;
      case 'self_improvement':
        return Icons.self_improvement;
      case 'work':
        return Icons.work;
      case 'local_dining':
        return Icons.local_dining;
      case 'bedtime':
        return Icons.bedtime;
      case 'sports_esports':
        return Icons.sports_esports;
      case 'music_note':
        return Icons.music_note;
      case 'pets':
        return Icons.pets;
      case 'brush':
        return Icons.brush;
      case 'favorite':
        return Icons.favorite;
      case 'directions_run':
        return Icons.directions_run;
      default:
        return Icons.check_circle_outline;
    }
  }

  // Ambil record done dari tabel habit_records berdasarkan habit_id
  Future<void> _fetchRecords() async {
    setState(() => _loading = true);

    final habitId = widget.habit['id'] as int;

    // Query habit_records: ambil record_date dan status done
    final response = await _supabaseClient
        .from('habit_records')
        .select('habit_id, record_date, done')
        .eq('habit_id', habitId)
        .execute();

    // Jika error dari Supabase
    if (response.error != null) {
      // ignore: avoid_print
      print('Error fetching habit_records: ${response.error?.message}');
      setState(() => _loading = false);
      return;
    }

    // Convert data menjadi map tanggal -> done
    final List data = (response.data ?? []) as List;
    final Map<String, bool> map = {};

    for (final item in data) {
      final row = Map<String, dynamic>.from(item as Map);
      final rawDate = row['record_date']?.toString();
      if (rawDate == null) continue;

      DateTime parsed;
      try {
        parsed = DateTime.parse(rawDate);
      } catch (_) {
        continue; // skip jika tanggal tidak valid
      }

      final key = _formatDateKey(parsed);
      map[key] = row['done'] == true;
    }

    // Simpan hasil map ke state
    setState(() {
      _dayStatus = map;
      _loading = false;
    });
  }

  // Hitung jumlah hari yang selesai (done = true)
  int get _completedDays {
    int completed = 0;
    for (final day in _days) {
      if (_dayStatus[_formatDateKey(day)] == true) completed++;
    }
    return completed;
  }

  // Hitung progress = completedDays / totalDays (0..1)
  double get _progress {
    if (_days.isEmpty) return 0;
    return _completedDays / _days.length;
  }

  // Format rentang tanggal untuk ditampilkan di header
  String _formatRange(DateTime start, DateTime end) {
    String f(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    return '${f(start)} - ${f(end)}';
  }

  @override
  Widget build(BuildContext context) {
    // Data habit untuk ditampilkan
    final habitName = (widget.habit['name'] ?? '').toString();
    final categoryName =
        (widget.category?['name'] ?? 'Tanpa kategori').toString();
    final iconName = widget.category?['icon']?.toString();
    final iconData = _getCategoryIcon(iconName);

    // Progress dalam persen (misal 70%)
    final percentText = (_progress * 100).toStringAsFixed(0);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),

      // AppBar halaman detail analisis
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.deepPurple),
        centerTitle: true,
        title: const Text(
          'Hasil Analisis',
          style: TextStyle(
            color: Colors.deepPurple,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),

      // Jika loading records, tampilkan spinner
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _fetchRecords, // pull-to-refresh record analisis
              color: Colors.deepPurple,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                children: [
                  // HERO HEADER: animasi dari card list -> card detail
                  Hero(
                    tag: widget.heroTag,
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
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
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            )
                          ],
                        ),
                        child: Row(
                          children: [
                            // Avatar icon kategori
                            CircleAvatar(
                              radius: 28,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.18),
                              child: CircleAvatar(
                                radius: 23,
                                backgroundColor: Colors.white,
                                child: Icon(iconData,
                                    color: Colors.deepPurple, size: 24),
                              ),
                            ),
                            const SizedBox(width: 14),

                            // Detail teks: nama habit, kategori, dan rentang tanggal
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    habitName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    categoryName,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.90),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _formatRange(_startDate, _endDate),
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.85),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // PROGRESS + STATS: ring progress + info hari selesai + progress bar
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // Ring progress custom (pakai CustomPainter)
                        _ProgressRing(
                          progress: _progress,
                          text: '$percentText%',
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Progress Habit',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 6),

                              // Statistik jumlah hari selesai
                              Text(
                                '$_completedDays dari ${_days.length} hari selesai',
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Progress bar linear
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: _progress,
                                  minHeight: 10,
                                  backgroundColor: Colors.grey.shade200,
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                    Colors.deepPurple,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),

                              // Pesan motivasi berdasarkan progress
                              Text(
                                _progress >= 0.7
                                    ? 'Mantap! tinggal sedikit lagi biar konsisten ✨'
                                    : _progress >= 0.3
                                        ? 'Sudah bagus, lanjutkan pelan-pelan 💪'
                                        : 'Mulai dari kecil dulu, yang penting rutin 🙂',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // DAILY GRID: grid harian done / belum
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Rekam Harian',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${_days.length} hari',
                          style: const TextStyle(
                            color: Colors.deepPurple,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Grid tanggal: menampilkan setiap hari dalam rentang habit
                  GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    itemCount: _days.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 5,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 1,
                    ),
                    itemBuilder: (context, index) {
                      final day = _days[index];
                      final key = _formatDateKey(day);
                      final isDone = _dayStatus[key] == true;

                      // Cell harian: tampilkan tanggal + icon done / belum
                      return _DayCell(
                        day: day.day,
                        done: isDone,
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}

// ==========================================================
// UI WIDGETS
// ==========================================================
// Kumpulan widget kecil agar UI lebih rapi:
// - _Header: header list + search
// - _HabitCard: card untuk tiap habit di list
// - _EmptyState: tampilan saat list kosong
// - _DayCell: cell grid harian (done / belum)
// - _ProgressRing + _RingPainter: ring progress dengan CustomPainter

class _Header extends StatelessWidget {
  final String title;
  final String subtitle;
  final TextEditingController controller;
  final int total;

  // Callback untuk tombol back
  final VoidCallback onBack;

  const _Header({
    required this.title,
    required this.subtitle,
    required this.controller,
    required this.total,
    required this.onBack,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Baris atas: tombol back + icon + title + chip total habit
          Row(
            children: [
              IconButton(
                onPressed: onBack,
                icon:
                    const Icon(Icons.arrow_back_rounded, color: Colors.white),
                tooltip: 'Kembali ke Home',
              ),
              const SizedBox(width: 2),
              const Icon(Icons.fact_check_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$total habit',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Subtitle / deskripsi halaman
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 12,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 12),

          // Search bar: filter habit berdasarkan nama habit atau kategori
          TextField(
            controller: controller,
            style: const TextStyle(color: Colors.black87),
            decoration: InputDecoration(
              hintText: 'Cari habit atau kategori...',
              hintStyle: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              prefixIcon:
                  const Icon(Icons.search, color: Colors.deepPurple),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),

              // Tombol clear muncul ketika input tidak kosong
              suffixIcon: (controller.text.isEmpty)
                  ? null
                  : IconButton(
                      onPressed: controller.clear,
                      icon: const Icon(Icons.close_rounded),
                      color: Colors.grey,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HabitCard extends StatelessWidget {
  final String heroTag;
  final String title;
  final String category;
  final String range;
  final IconData iconData;
  final VoidCallback onTap;

  const _HabitCard({
    required this.heroTag,
    required this.title,
    required this.category,
    required this.range,
    required this.iconData,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Hero untuk animasi transisi ke detail page
    return Hero(
      tag: heroTag,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap, // tap card -> buka detail
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                // Icon kategori habit
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(iconData, color: Colors.deepPurple),
                ),
                const SizedBox(width: 12),

                // Teks detail habit: nama, kategori, rentang tanggal
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          // Chip kategori
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.deepPurple.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              category,
                              style: const TextStyle(
                                color: Colors.deepPurple,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Rentang tanggal habit
                          Expanded(
                            child: Text(
                              range,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),

                // Icon panah sebagai hint ada halaman detail
                const Icon(Icons.chevron_right_rounded, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String query;
  final VoidCallback onClear;

  const _EmptyState({
    required this.query,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final isSearch = query.isNotEmpty;

    // Tampilan ketika tidak ada data atau hasil pencarian kosong
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSearch ? Icons.search_off_rounded : Icons.hourglass_empty_rounded,
              color: Colors.grey.shade400,
              size: 54,
            ),
            const SizedBox(height: 10),
            Text(
              isSearch ? 'Tidak ada hasil' : 'Belum ada habit',
              style: TextStyle(
                color: Colors.grey.shade800,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isSearch ? 'Coba kata kunci lain ya.' : 'Silakan buat habit baru dari halaman utama.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
              ),
            ),
            if (isSearch) ...[
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: onClear, // clear pencarian
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.close_rounded),
                label: const Text('Hapus pencarian'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final int day;
  final bool done;

  const _DayCell({
    required this.day,
    required this.done,
  });

  @override
  Widget build(BuildContext context) {
    // Warna khusus untuk status done (hijau)
    const doneBg = Color(0xFF2ECC71);
    const doneBorder = Color(0xFF27AE60);

    // Jika done -> hijau, jika belum -> putih
    final bg = done ? doneBg.withValues(alpha: 0.92) : Colors.white;
    final border = done ? doneBorder : Colors.grey.shade300;
    final textColor = done ? Colors.white : Colors.black87;
    final iconColor = done ? Colors.white : Colors.grey.shade500;

    // Cell tanggal: menampilkan angka tanggal + icon check (done) atau kosong (not done)
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              day.toString().padLeft(2, '0'),
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 4),
            Icon(
              done ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 18,
              color: iconColor,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressRing extends StatelessWidget {
  final double progress; // Nilai progress 0..1
  final String text; // Teks di tengah ring (contoh: 70%)

  const _ProgressRing({
    required this.progress,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    // Widget ring: CustomPaint untuk lingkaran + teks di tengah
    return SizedBox(
      width: 84,
      height: 84,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Menggambar ring progress
          CustomPaint(
            size: const Size(84, 84),
            painter: _RingPainter(progress: progress),
          ),

          // Teks di tengah ring (persentase)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                  color: Colors.deepPurple,
                ),
              ),
              Text(
                'selesai',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  _RingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    // Titik tengah lingkaran
    final center = Offset(size.width / 2, size.height / 2);

    // Radius ring (dikurangi sedikit agar stroke tidak keluar area)
    final radius = math.min(size.width, size.height) / 2 - 6;

    // Paint untuk lingkaran dasar (background ring)
    final basePaint = Paint()
      ..color = const Color(0xFFE9E7FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    // Paint untuk progress ring (bagian yang terisi)
    final progressPaint = Paint()
      ..color = Colors.deepPurple
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    // Gambar lingkaran dasar (full circle)
    canvas.drawCircle(center, radius, basePaint);

    // Hitung sudut progress (sweep angle)
    final sweep = 2 * math.pi * progress.clamp(0.0, 1.0);

    // Area lingkaran untuk drawArc
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Gambar arc mulai dari atas (-pi/2) searah jarum jam
    canvas.drawArc(rect, -math.pi / 2, sweep, false, progressPaint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    // Repaint jika nilai progress berubah
    return oldDelegate.progress != progress;
  }
}
