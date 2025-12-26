import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'habbit.dart'; // Halaman Rekam Habit (analisis habit)
import 'timer_page.dart'; // Halaman Timer
import 'category_page.dart'; // Halaman Kategori
import 'login_page.dart'; // Halaman login (redirect setelah logout)

/// ================================
/// HOME PAGE (HALAMAN UTAMA)
/// ================================
/// Fungsi utama halaman ini:
/// 1) Menampilkan kalender horizontal (pilih tanggal)
/// 2) Menampilkan daftar habit yang aktif pada tanggal tersebut
/// 3) Memberi fitur centang done (habit_records)
/// 4) Memberi drawer menu navigasi (Habits, Kategori, Timer, Logout)
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  /// Tanggal hari ini (referensi utama)
  final DateTime _today = DateTime.now();

  /// Tanggal yang sedang dipilih pada kalender
  late DateTime _selectedDate;

  /// List tanggal dalam bulan yang sedang aktif (untuk kalender horizontal)
  late List<DateTime> _daysInMonth;

  /// Client Supabase untuk akses DB & Auth
  final _supabaseClient = Supabase.instance.client;

  /// Menyimpan data habits dari tabel 'habits'
  List<Map<String, dynamic>> _habits = [];

  /// Menyimpan data categories dari tabel 'categories'
  List<Map<String, dynamic>> _categories = [];

  /// Map status done untuk tanggal yang dipilih
  /// key = habit_id
  /// value = true kalau done di tanggal itu
  Map<int, bool> _habitDoneOnSelectedDate = {};

  /// Controller untuk search bar
  late TextEditingController _searchController;

  /// Nilai pencarian
  String _searchQuery = '';

  /// Controller untuk scroll kalender horizontal agar bisa auto-center ke Today
  final ScrollController _dayScrollController = ScrollController();

  /// Lebar item kalender (dipakai untuk perhitungan center)
  static const double _dayItemWidth = 68;

  // ===================== THEME HELPERS =====================
  static const _gradA = Color(0xFF5B2EFF);
  static const _gradB = Color(0xFF8E5CFF);
  static const _primary = Color(0xFF5B2EFF);

  /// Style tombol utama (dipakai di bottom sheet)
  ButtonStyle get _primaryButtonStyle => ElevatedButton.styleFrom(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: 0,
      );

  @override
  void initState() {
    super.initState();

    /// Default: pilih tanggal hari ini saat halaman dibuka
    _selectedDate = _today;

    /// Generate daftar tanggal dalam bulan saat ini untuk kalender
    _daysInMonth = _generateDaysForMonth(_today.year, _today.month);

    /// Inisialisasi search controller
    _searchController = TextEditingController();

    /// Ambil data kategori, habits, dan status done untuk tanggal terpilih
    _fetchCategories();
    _fetchHabits();
    _fetchDoneStatusForSelectedDate();

    /// Setelah UI pertama kali muncul, geser kalender agar Today berada di tengah
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _centerTodayOnCalendar();
    });
  }

  @override
  void dispose() {
    /// Bersihkan controller untuk mencegah memory leak
    _searchController.dispose();
    _dayScrollController.dispose();
    super.dispose();
  }

  // ------------------ USER INFO & LOGOUT ------------------

  /// Mengambil email user yang sedang login dari Supabase Auth
  /// Jika null, tampilkan fallback "Pengguna Habit"
  String get _currentUserEmail {
    final email = _supabaseClient.auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      return 'Pengguna Habit';
    }
    return email;
  }

  /// Ambil "nama tampilan" dari email (sebelum @)
  /// Dipakai untuk inisial avatar di drawer
  String get _displayNameFromEmail {
    final email = _supabaseClient.auth.currentUser?.email ?? '';
    if (!email.contains('@')) return 'Habit Tracker';
    return email.split('@').first;
  }

  /// Logout dari Supabase dan redirect ke LoginPage (hapus semua page sebelumnya)
  Future<void> _signOut() async {
    await _supabaseClient.auth.signOut();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  // ------------------ FETCH DATA ------------------

  /// Ambil data kategori (id, name, icon) dari tabel 'categories'
  Future<void> _fetchCategories() async {
    final response = await _supabaseClient
        .from('categories')
        .select('id, name, icon')
        .execute();

    if (response.error == null) {
      setState(() {
        _categories = List<Map<String, dynamic>>.from(
          response.data as List<dynamic>,
        );
      });
    } else {
      // ignore: avoid_print
      print('Error fetching categories: ${response.error?.message}');
    }
  }

  /// Ambil data habit dari tabel 'habits'
  Future<void> _fetchHabits() async {
    final response = await _supabaseClient
        .from('habits')
        .select('id, name, category_id, start_date, end_date')
        .order('start_date', ascending: true)
        .execute();

    if (response.error == null) {
      setState(() {
        _habits = List<Map<String, dynamic>>.from(
          response.data as List<dynamic>,
        );
      });
    } else {
      // ignore: avoid_print
      print('Error fetching habits: ${response.error?.message}');
    }
  }

  /// Ambil status done untuk tanggal yang sedang dipilih (_selectedDate)
  /// Data diambil dari tabel 'habit_records'
  Future<void> _fetchDoneStatusForSelectedDate() async {
    final dateStr = _dateKey(_selectedDate);

    final response = await _supabaseClient
        .from('habit_records')
        .select('habit_id, done')
        .eq('record_date', dateStr)
        .execute();

    if (response.error != null) {
      // ignore: avoid_print
      print(
          'Error fetching habit_records for $_selectedDate: ${response.error?.message}');
      return;
    }

    final raw = response.data;

    /// Jika data kosong / bukan list, reset status done
    if (raw == null || raw is! List) {
      setState(() {
        _habitDoneOnSelectedDate = {};
      });
      return;
    }

    final List data = raw;

    /// Ubah data list menjadi Map<habitId, done>
    final Map<int, bool> map = {};

    for (final row in data) {
      final r = row as Map<String, dynamic>;
      final habitId = r['habit_id'];
      final done = r['done'] == true;

      if (habitId is int) {
        map[habitId] = done;
      }
    }

    setState(() {
      _habitDoneOnSelectedDate = map;
    });
  }

  // ------------------ CRUD HABIT ------------------

  /// Menambahkan habit baru ke tabel 'habits'
  Future<void> _addHabit(
    String name,
    String category,
    DateTime startDate,
    DateTime endDate,
  ) async {
    /// Cari category_id berdasarkan nama kategori yang dipilih
    final categoryId = _categories.firstWhere(
      (cat) => cat['name'] == category,
      orElse: () => {'id': null},
    )['id'];

    if (categoryId == null) {
      // ignore: avoid_print
      print('Error: Category not found');
      return;
    }

    /// Insert habit ke database
    final response = await _supabaseClient.from('habits').insert({
      'name': name,
      'category_id': categoryId,
      'start_date': startDate.toIso8601String(),
      'end_date': endDate.toIso8601String(),
    }).execute();

    if (response.error != null) {
      // ignore: avoid_print
      print('Error adding habit: ${response.error?.message}');
      return;
    }

    /// Menangani kemungkinan response.data list / map
    Map<String, dynamic>? newHabit;
    final data = response.data;

    if (data is List && data.isNotEmpty) {
      newHabit = Map<String, dynamic>.from(data.first as Map);
    } else if (data is Map<String, dynamic>) {
      newHabit = Map<String, dynamic>.from(data);
    }

    /// Update UI
    if (newHabit != null) {
      setState(() {
        _habits.add(newHabit!);
      });
    } else {
      await _fetchHabits();
    }
  }

  /// Update habit berdasarkan habitId
  Future<void> _updateHabit(Map<String, dynamic> updates, int habitId) async {
    final response = await _supabaseClient
        .from('habits')
        .update(updates)
        .eq('id', habitId)
        .execute();

    if (response.error != null) {
      // ignore: avoid_print
      print('Error updating habit: ${response.error?.message}');
    }
  }

  /// Hapus habit berdasarkan habitId
  Future<void> _deleteHabit(int habitId) async {
    final response = await _supabaseClient
        .from('habits')
        .delete()
        .eq('id', habitId)
        .execute();

    if (response.error != null) {
      // ignore: avoid_print
      print('Error deleting habit: ${response.error?.message}');
    } else {
      setState(() {
        _habits.removeWhere((h) => h['id'] == habitId);
        _habitDoneOnSelectedDate.remove(habitId);
      });
    }
  }

  // ------------------ HABIT RECORDS ------------------

  /// Format tanggal jadi "YYYY-MM-DD"
  /// Dipakai untuk field record_date di habit_records
  String _dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Menyimpan status done ke tabel habit_records
  /// - Jika isDone = true => upsert (insert/update)
  /// - Jika isDone = false => delete record
  Future<void> _saveHabitRecordForSelectedDate(int habitId, bool isDone) async {
    final recordDateStr = _dateKey(_selectedDate);

    try {
      if (isDone) {
        final response = await _supabaseClient.from('habit_records').upsert({
          'habit_id': habitId,
          'record_date': recordDateStr,
          'done': true,
        }).execute();

        if (response.error != null) {
          // ignore: avoid_print
          print('Error upsert habit_records: ${response.error?.message}');
        }
      } else {
        final response = await _supabaseClient
            .from('habit_records')
            .delete()
            .eq('habit_id', habitId)
            .eq('record_date', recordDateStr)
            .execute();

        if (response.error != null) {
          // ignore: avoid_print
          print('Error delete habit_records: ${response.error?.message}');
        }
      }
    } catch (e) {
      // ignore: avoid_print
      print('Exception saveHabitRecordForSelectedDate: $e');
    }
  }

  // ------------------ UTIL DATE & FORMAT ------------------

  /// Membuat list tanggal untuk satu bulan (1..lastDay)
  List<DateTime> _generateDaysForMonth(int year, int month) {
    final lastDay = DateTime(year, month + 1, 0);
    return List.generate(
      lastDay.day,
      (index) => DateTime(year, month, index + 1),
    );
  }

  /// Cek apakah tanggal sama (hari/bulan/tahun sama)
  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Format tanggal jadi teks bahasa Indonesia untuk header
  String _formatToday(DateTime date) {
    const hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
    const bulan = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember'
    ];

    final namaHari = hari[date.weekday - 1];
    final namaBulan = bulan[date.month - 1];
    return '$namaHari, ${date.day} $namaBulan ${date.year}';
  }

  // ------------------ CATEGORY STYLE ------------------

  /// Mengubah string iconName dari database menjadi IconData Flutter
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
        return Icons.help_outline;
    }
  }

  // ------------------ FILTER HABIT + SORT ------------------

  /// Menampilkan habit yang:
  /// 1) aktif pada tanggal _selectedDate (di rentang start_date - end_date)
  /// 2) sesuai pencarian (_searchQuery) jika ada
  /// 3) urutan: yang belum done muncul duluan, lalu done di bawah
  List<Map<String, dynamic>> get _filteredHabits {
    final byDate = _habits.where((habit) {
      final startRaw = habit['start_date'];
      final endRaw = habit['end_date'];
      if (startRaw == null || endRaw == null) return false;

      final startDate = DateTime.parse(startRaw.toString());
      final endDate = DateTime.parse(endRaw.toString());

      final isAfterOrEqualStart = !_selectedDate.isBefore(
        DateTime(startDate.year, startDate.month, startDate.day),
      );
      final isBeforeOrEqualEnd = !_selectedDate.isAfter(
        DateTime(endDate.year, endDate.month, endDate.day),
      );

      return isAfterOrEqualStart && isBeforeOrEqualEnd;
    }).toList();

    /// Filter pencarian berdasarkan nama habit atau nama kategori
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      byDate.retainWhere((habit) {
        final name = habit['name']?.toString().toLowerCase() ?? '';
        final category = _categories.firstWhere(
          (cat) => cat['id'] == habit['category_id'],
          orElse: () => {'name': ''},
        );
        final categoryName = category['name']?.toString().toLowerCase() ?? '';
        return name.contains(query) || categoryName.contains(query);
      });
    }

    /// Sorting: yang belum done tampil di atas
    byDate.sort((a, b) {
      final aId = a['id'] as int;
      final bId = b['id'] as int;

      final aDone = _habitDoneOnSelectedDate[aId] == true;
      final bDone = _habitDoneOnSelectedDate[bId] == true;

      if (aDone != bDone) return aDone ? 1 : -1;

      final aStart = DateTime.parse(a['start_date'].toString());
      final bStart = DateTime.parse(b['start_date'].toString());
      return bStart.compareTo(aStart);
    });

    return byDate;
  }

  // ------------------ KALENDER: POSISI TODAY DI TENGAH ------------------

  /// Menggeser kalender horizontal agar hari ini terlihat di tengah layar
  void _centerTodayOnCalendar() {
    final todayIndex = _daysInMonth.indexWhere((d) => _isSameDay(d, _today));
    if (todayIndex == -1) return;

    final screenWidth = MediaQuery.of(context).size.width;
    final visibleItems = screenWidth / _dayItemWidth;

    final targetIndex = todayIndex - (visibleItems ~/ 2);
    final clampedIndex = targetIndex.clamp(0, _daysInMonth.length - 1);

    final offset = clampedIndex * _dayItemWidth;

    _dayScrollController.animateTo(
      offset,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
  }

  // ------------------ SHEET UI HELPERS ------------------

  /// Header top untuk bottom sheet (gradient + judul)
  Widget _sheetHeader(String title, String subtitle) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_gradA, _gradB],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// InputDecoration konsisten untuk textfield / dropdown
  InputDecoration _inputDeco({required String hint, IconData? icon}) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon, color: _primary),
      filled: true,
      fillColor: const Color(0xFFF3F4F6),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );
  }

  // ------------------ SHEET: ADD HABIT ------------------

  /// Bottom sheet untuk tambah habit baru
  void _openAddHabitSheet() {
    final nameController = TextEditingController();
    String? selectedCategory;
    DateTime? selectedStartDate = _today;
    DateTime? selectedEndDate = _today;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF5F6FA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 14,
            right: 14,
            top: 12,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 14,
          ),
          child: SingleChildScrollView(
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                _sheetHeader(
                  'Tambah Habit Baru',
                  'Buat target kecil dulu. Nanti jadi besar 🙂',
                ),
                const SizedBox(height: 12),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Nama Habit',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      TextField(
                        controller: nameController,
                        decoration: _inputDeco(
                          hint: 'Contoh: Jogging Pagi',
                          icon: Icons.edit_note_rounded,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text('Kategori',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: selectedCategory,
                        isExpanded: true,
                        menuMaxHeight: 280,
                        items: _categories.map((cat) {
                          return DropdownMenuItem<String>(
                            value: cat['name'] as String,
                            child: Text(cat['name'] as String),
                          );
                        }).toList(),
                        onChanged: (val) =>
                            setState(() => selectedCategory = val),
                        decoration: _inputDeco(
                          hint: 'Pilih kategori',
                          icon: Icons.category_rounded,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text('Tanggal Mulai',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      _DatePickerTile(
                        value: selectedStartDate,
                        labelWhenNull: 'Pilih tanggal mulai',
                        onPick: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selectedStartDate ?? _today,
                            firstDate: DateTime(_today.year - 1),
                            lastDate: DateTime(_today.year + 2),
                          );
                          if (picked != null) {
                            setState(() => selectedStartDate = picked);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      const Text('Tanggal Selesai',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      _DatePickerTile(
                        value: selectedEndDate,
                        labelWhenNull: 'Pilih tanggal selesai',
                        onPick: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selectedEndDate ?? _today,
                            firstDate: DateTime(_today.year - 1),
                            lastDate: DateTime(_today.year + 2),
                          );
                          if (picked != null) {
                            setState(() => selectedEndDate = picked);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.grey.shade700,
                                side: BorderSide(color: Colors.grey.shade300),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                              ),
                              child: const Text('Batal'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: _primaryButtonStyle,
                              icon: const Icon(Icons.save_rounded, size: 18),
                              label: const Text('Simpan'),
                              onPressed: () {
                                final name = nameController.text.trim();
                                if (name.isEmpty ||
                                    selectedCategory == null ||
                                    selectedStartDate == null ||
                                    selectedEndDate == null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                          'Nama, kategori, tanggal mulai, dan tanggal selesai wajib diisi.'),
                                    ),
                                  );
                                  return;
                                }

                                _addHabit(name, selectedCategory!,
                                    selectedStartDate!, selectedEndDate!);
                                Navigator.pop(context);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =============================
  // CATATAN:
  // Bagian selanjutnya adalah:
  // - Sheet actions (edit/hapus)
  // - Sheet edit habit
  // - build UI utama (header, kalender, list habit)
  // - drawer UI
  // - widget kecil (_Card, _DatePickerTile, dst)
  // =============================

  // ------------------ SHEET: EDIT / DELETE ACTION ------------------

  void _openHabitActionsSheet(Map<String, dynamic> habit) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFF5F6FA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 5,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              _sheetHeader(
                habit['name']?.toString() ?? 'Habit',
                'Kelola habit ini: edit atau hapus.',
              ),
              const SizedBox(height: 12),
              _Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const _ActionIcon(
                        icon: Icons.edit_rounded,
                        bg: Color(0xFFEDE9FE),
                        fg: Color(0xFF5B2EFF),
                      ),
                      title: const Text('Edit Habit',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: const Text('Ubah nama, kategori, atau tanggal.'),
                      trailing: const Icon(Icons.chevron_right_rounded,
                          color: Colors.grey),
                      onTap: () {
                        Navigator.pop(ctx);
                        _openEditHabitSheet(habit);
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const _ActionIcon(
                        icon: Icons.delete_rounded,
                        bg: Color(0xFFFEE2E2),
                        fg: Color(0xFFDC2626),
                      ),
                      title: const Text('Hapus Habit',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: const Text('Habit akan terhapus permanen.'),
                      trailing: const Icon(Icons.chevron_right_rounded,
                          color: Colors.grey),
                      onTap: () async {
                        Navigator.pop(ctx);
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (dCtx) {
                            return AlertDialog(
                              title: const Text('Hapus Habit'),
                              content: Text(
                                  'Yakin ingin menghapus habit "${habit['name']}"?'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dCtx, false),
                                  child: const Text('Batal'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(dCtx, true),
                                  child: const Text('Hapus',
                                      style: TextStyle(color: Colors.red)),
                                ),
                              ],
                            );
                          },
                        );

                        if (confirm == true) {
                          await _deleteHabit(habit['id'] as int);
                        }
                      },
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

  // ------------------ SHEET: EDIT HABIT ------------------

  void _openEditHabitSheet(Map<String, dynamic> habit) {
    final nameController = TextEditingController(text: habit['name'] ?? '');

    final currentCategory = _categories.firstWhere(
      (cat) => cat['id'] == habit['category_id'],
      orElse: () => {'name': null},
    );
    String? selectedCategory = currentCategory['name'];

    DateTime? selectedStartDate =
        DateTime.tryParse(habit['start_date'].toString());
    DateTime? selectedEndDate =
        DateTime.tryParse(habit['end_date'].toString());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF5F6FA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 14,
            right: 14,
            top: 12,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 14,
          ),
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return SingleChildScrollView(
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    _sheetHeader(
                      'Edit Habit',
                      'Ubah detail habit kamu lalu simpan perubahan.',
                    ),
                    const SizedBox(height: 12),
                    _Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Nama Habit',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          TextField(
                            controller: nameController,
                            decoration: _inputDeco(
                              hint: 'Nama habit',
                              icon: Icons.edit_note_rounded,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text('Kategori',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            value: selectedCategory,
                            isExpanded: true,
                            menuMaxHeight: 280,
                            items: _categories.map((cat) {
                              return DropdownMenuItem<String>(
                                value: cat['name'] as String,
                                child: Text(cat['name'] as String),
                              );
                            }).toList(),
                            onChanged: (val) =>
                                setModalState(() => selectedCategory = val),
                            decoration: _inputDeco(
                              hint: 'Pilih kategori',
                              icon: Icons.category_rounded,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text('Tanggal Mulai',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          _DatePickerTile(
                            value: selectedStartDate,
                            labelWhenNull: 'Pilih tanggal mulai',
                            onPick: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: selectedStartDate ?? _today,
                                firstDate: DateTime(_today.year - 1),
                                lastDate: DateTime(_today.year + 2),
                              );
                              if (picked != null) {
                                setModalState(() => selectedStartDate = picked);
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                          const Text('Tanggal Selesai',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          _DatePickerTile(
                            value: selectedEndDate,
                            labelWhenNull: 'Pilih tanggal selesai',
                            onPick: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: selectedEndDate ?? _today,
                                firstDate: DateTime(_today.year - 1),
                                lastDate: DateTime(_today.year + 2),
                              );
                              if (picked != null) {
                                setModalState(() => selectedEndDate = picked);
                              }
                            },
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => Navigator.pop(context),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.grey.shade700,
                                    side: BorderSide(
                                        color: Colors.grey.shade300),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                  ),
                                  child: const Text('Batal'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: _primaryButtonStyle,
                                  icon:
                                      const Icon(Icons.save_rounded, size: 18),
                                  label: const Text('Simpan'),
                                  onPressed: () async {
                                    final newName = nameController.text.trim();
                                    if (newName.isEmpty ||
                                        selectedCategory == null ||
                                        selectedStartDate == null ||
                                        selectedEndDate == null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              'Nama, kategori, tanggal mulai, dan tanggal selesai wajib diisi.'),
                                        ),
                                      );
                                      return;
                                    }

                                    final categoryId = _categories.firstWhere(
                                      (cat) => cat['name'] == selectedCategory,
                                      orElse: () => {'id': null},
                                    )['id'];

                                    if (categoryId == null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                            content:
                                                Text('Kategori tidak ditemukan.')),
                                      );
                                      return;
                                    }

                                    await _updateHabit({
                                      'name': newName,
                                      'category_id': categoryId,
                                      'start_date':
                                          selectedStartDate!.toIso8601String(),
                                      'end_date':
                                          selectedEndDate!.toIso8601String(),
                                    }, habit['id'] as int);

                                    await _fetchHabits();
                                    if (!mounted) return;
                                    Navigator.pop(context);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  // ------------------ UI BUILD ------------------

  @override
  Widget build(BuildContext context) {
    /// Habit yang tampil (sudah difilter date + search + sort)
    final visibleHabits = _filteredHabits;

    /// Total habit yang tampil
    final totalHabits = visibleHabits.length;

    /// Total habit yang done pada tanggal selected
    final doneCount = visibleHabits
        .where((h) => _habitDoneOnSelectedDate[h['id'] as int] == true)
        .length;

    return Scaffold(
      /// Drawer menu samping
      drawer: _buildBetterDrawer(
        doneCount: doneCount,
        totalHabits: totalHabits,
      ),
      backgroundColor: Colors.grey.shade100,
      body: SafeArea(
        child: Column(
          children: [
            // ===================== HEADER (GRADIENT UNGU) =====================
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [_gradA, _gradB],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius:
                    BorderRadius.vertical(bottom: Radius.circular(24)),
              ),
              padding: const EdgeInsets.only(
                  left: 16, right: 16, top: 12, bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Baris atas: tombol menu + judul + chip progress
                  Row(
                    children: [
                      Builder(
                        builder: (ctx) => IconButton(
                          icon: const Icon(Icons.menu, color: Colors.white),
                          onPressed: () => Scaffold.of(ctx).openDrawer(),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Habit Tracker',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _isSameDay(_today, _selectedDate)
                                  ? 'Hari ini • ${_formatToday(_today)}'
                                  : _formatToday(_selectedDate),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.90),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Chip kecil: done/total
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.task_alt,
                                size: 16, color: Colors.white),
                            const SizedBox(width: 6),
                            Text(
                              '$doneCount/$totalHabits',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // ===================== SEARCH BAR =====================
                  TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() => _searchQuery = value.trim().toLowerCase());
                    },
                    style: const TextStyle(color: Colors.black87),
                    decoration: InputDecoration(
                      hintText: 'Cari habit atau kategori...',
                      hintStyle:
                          TextStyle(color: Colors.grey.shade600, fontSize: 13),
                      prefixIcon: const Icon(Icons.search,
                          size: 20, color: _primary),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ===================== KALENDER HORIZONTAL =====================
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.06),
                      blurRadius: 6,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(
                    horizontal: 8.0, vertical: 8.0),
                child: SizedBox(
                  height: 72,
                  child: ListView.builder(
                    controller: _dayScrollController,
                    scrollDirection: Axis.horizontal,
                    itemCount: _daysInMonth.length,
                    itemBuilder: (context, index) {
                      final date = _daysInMonth[index];
                      final isSelected = _isSameDay(date, _selectedDate);
                      final isToday = _isSameDay(date, _today);

                      return GestureDetector(
                        onTap: () {
                          // Saat tanggal dipilih, update state dan ambil done status
                          setState(() => _selectedDate = date);
                          _fetchDoneStatusForSelectedDate();
                        },
                        child: Container(
                          width: 58,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          padding: const EdgeInsets.symmetric(
                              vertical: 6, horizontal: 6),
                          decoration: BoxDecoration(
                            color: isSelected ? _primary : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: isToday
                                ? Border.all(
                                    color:
                                        isSelected ? Colors.white : _primary,
                                    width: 1.3,
                                  )
                                : Border.all(color: Colors.grey.shade200),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _dayShortName(date.weekday),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isSelected ? Colors.white : _primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                date.day.toString(),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: isSelected
                                      ? Colors.white
                                      : Colors.deepPurple.shade900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // ===================== JUDUL SECTION HABIT =====================
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Daftar Habit',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Colors.deepPurple.shade900,
                    ),
                  ),
                  Text(
                    totalHabits > 0 ? '$totalHabits aktif' : 'Belum ada habit',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),

            // ===================== LIST HABIT =====================
            Expanded(
              child: visibleHabits.isEmpty
                  ? Center(
                      child: Text(
                        _searchQuery.isEmpty
                            ? 'Tidak ada habit pada tanggal ini.\nCoba pilih tanggal lain atau tambah habit baru.'
                            : 'Tidak ada habit yang cocok dengan pencarianmu.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade500),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 80),
                      itemCount: visibleHabits.length,
                      itemBuilder: (context, index) {
                        final habit = visibleHabits[index];
                        final habitId = habit['id'] as int;

                        final category = _categories.firstWhere(
                          (cat) => cat['id'] == habit['category_id'],
                          orElse: () =>
                              {'name': 'Unknown', 'icon': 'help_outline'},
                        );

                        final isDone =
                            _habitDoneOnSelectedDate[habitId] == true;

                        return Card(
                          margin: const EdgeInsets.symmetric(
                              vertical: 6, horizontal: 4),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                          child: Container(
                            decoration: BoxDecoration(
                              color: isDone
                                  ? const Color(0xFF16A34A)
                                      .withValues(alpha: 0.06)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDone
                                    ? const Color(0xFF16A34A)
                                        .withValues(alpha: 0.45)
                                    : Colors.grey.shade200,
                              ),
                            ),
                            child: ListTile(
                              // Tap card -> buka sheet actions (edit/hapus)
                              onTap: () => _openHabitActionsSheet(habit),

                              // Icon kategori
                              leading: CircleAvatar(
                                radius: 22,
                                backgroundColor:
                                    _primary.withValues(alpha: 0.12),
                                child: Icon(
                                  _getCategoryIcon(
                                      category['icon']?.toString()),
                                  color: _primary,
                                ),
                              ),

                              // Nama habit
                              title: Text(
                                habit['name'] as String,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                  decoration: isDone
                                      ? TextDecoration.lineThrough
                                      : TextDecoration.none,
                                ),
                              ),

                              // Nama kategori
                              subtitle: Text(
                                category['name'] as String,
                                style: TextStyle(
                                    color: Colors.grey.shade600, fontSize: 12),
                              ),

                              // Tombol centang done
                              trailing: IconButton(
                                icon: Icon(
                                  isDone
                                      ? Icons.check_circle_rounded
                                      : Icons
                                          .radio_button_unchecked_rounded,
                                  color: isDone
                                      ? const Color(0xFF16A34A)
                                      : Colors.grey,
                                ),
                                onPressed: () async {
                                  final newValue = !isDone;

                                  // Update UI dulu biar terasa responsif
                                  setState(() {
                                    _habitDoneOnSelectedDate[habitId] =
                                        newValue;
                                  });

                                  // Simpan ke database
                                  await _saveHabitRecordForSelectedDate(
                                      habitId, newValue);

                                  // Refresh status dari database
                                  await _fetchDoneStatusForSelectedDate();
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),

      // ===================== FLOATING BUTTON (TAMBAH HABIT) =====================
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddHabitSheet,
        backgroundColor: _primary,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  // ------------------ BETTER DRAWER ------------------

  /// Drawer menu samping untuk navigasi & logout
  Drawer _buildBetterDrawer({required int doneCount, required int totalHabits}) {
    final percent = totalHabits == 0
        ? 0.0
        : (doneCount / totalHabits).clamp(0.0, 1.0);

    return Drawer(
      child: Container(
        color: const Color(0xFFF5F6FA),
        child: SafeArea(
          child: Column(
            children: [
              // TOP HEADER GRADIENT
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_gradA, _gradB],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(22),
                    bottomRight: Radius.circular(22),
                  ),
                ),
                child: Row(
                  children: [
                    // Avatar inisial
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: Colors.white,
                        child: Text(
                          _displayNameFromEmail.isNotEmpty
                              ? _displayNameFromEmail
                                  .substring(0, 1)
                                  .toUpperCase()
                              : 'H',
                          style: const TextStyle(
                            color: _primary,
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Info email + progress
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Halo 👋',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _currentUserEmail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: percent,
                              minHeight: 8,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.18),
                              valueColor:
                                  const AlwaysStoppedAnimation<Color>(
                                      Colors.white),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            totalHabits == 0
                                ? 'Belum ada habit hari ini'
                                : '$doneCount dari $totalHabits selesai',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // MENU CARD
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _Card(
                  child: Column(
                    children: [
                      _DrawerTile(
                        icon: Icons.today_rounded,
                        iconBg: const Color(0xFFEDE9FE),
                        iconFg: _primary,
                        title: 'Today',
                        subtitle: 'Centang habit untuk hari ini',
                        onTap: () {
                          setState(() => _selectedDate = _today);
                          Navigator.pop(context);
                          _centerTodayOnCalendar();
                          _fetchDoneStatusForSelectedDate();
                        },
                      ),
                      const Divider(height: 1),
                      _DrawerTile(
                        icon: Icons.fact_check_rounded,
                        iconBg: const Color(0xFFEDE9FE),
                        iconFg: _primary,
                        title: 'Habits',
                        subtitle: 'Lihat daftar habit + analisis',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const HabitPage(),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                      _DrawerTile(
                        icon: Icons.category_rounded,
                        iconBg: const Color(0xFFEDE9FE),
                        iconFg: _primary,
                        title: 'Kategori',
                        subtitle: 'Atur kategori dan ikon',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CategoryPage(),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                      _DrawerTile(
                        icon: Icons.timer_rounded,
                        iconBg: const Color(0xFFEDE9FE),
                        iconFg: _primary,
                        title: 'Timer Habit',
                        subtitle: 'Sesi fokus biar konsisten',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const TimerPage(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),

              const Spacer(),

              // LOGOUT BUTTON
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey.shade800,
                      side: BorderSide(color: Colors.grey.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      backgroundColor: Colors.white,
                    ),
                    label: const Text(
                      'Logout',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                    onPressed: () async {
                      Navigator.pop(context);
                      await _signOut();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------ DAY SHORT NAME ------------------

  /// Konversi weekday (1..7) menjadi singkatan hari
  String _dayShortName(int weekday) {
    switch (weekday) {
      case 1:
        return 'Sen';
      case 2:
        return 'Sel';
      case 3:
        return 'Rab';
      case 4:
        return 'Kam';
      case 5:
        return 'Jum';
      case 6:
        return 'Sab';
      case 7:
        return 'Min';
      default:
        return '';
    }
  }
}

// ===================== SMALL UI WIDGETS =====================

/// Card wrapper supaya semua panel UI konsisten (radius, shadow, border)
class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Tile untuk date picker (tanggal mulai / tanggal selesai)
class _DatePickerTile extends StatelessWidget {
  final DateTime? value;
  final String labelWhenNull;
  final VoidCallback onPick;

  const _DatePickerTile({
    required this.value,
    required this.labelWhenNull,
    required this.onPick,
  });

  /// Format tanggal dd/mm/yyyy
  String _fmt(DateTime d) {
    String dd(int x) => x.toString().padLeft(2, '0');
    return '${dd(d.day)}/${dd(d.month)}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final text = value == null ? labelWhenNull : _fmt(value!);

    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.transparent),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_rounded,
                size: 18, color: Color(0xFF5B2EFF)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: value == null ? Colors.grey.shade700 : Colors.black87,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade500),
          ],
        ),
      ),
    );
  }
}

/// Tile menu drawer
class _DrawerTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _DrawerTile({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        radius: 20,
        backgroundColor: iconBg,
        child: Icon(icon, color: iconFg),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
    );
  }
}

/// Icon bundar kecil untuk sheet actions (edit / hapus)
class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final Color bg;
  final Color fg;

  const _ActionIcon({
    required this.icon,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 20,
      backgroundColor: bg,
      child: Icon(icon, color: fg),
    );
  }
}
