import 'package:flutter/material.dart'; // UI Flutter
import 'package:supabase_flutter/supabase_flutter.dart'; // Supabase untuk CRUD kategori (ambil/tambah/edit/hapus)

class CategoryPage extends StatefulWidget {
  const CategoryPage({super.key});

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  // Instance Supabase client (dipakai untuk query tabel categories)
  final _supabaseClient = Supabase.instance.client;

  // Flag loading saat data kategori sedang diambil dari Supabase
  bool _loading = true;

  // List data kategori dari tabel 'categories'
  List<Map<String, dynamic>> _categories = [];

  // SEARCH
  // Controller untuk input pencarian kategori
  final TextEditingController _searchController = TextEditingController();

  // Query pencarian yang sudah dibersihkan (trim + lowercase)
  String _query = '';

  // daftar icon yang bisa dipilih user
  // Ini menjadi opsi icon saat tambah/edit kategori
  final List<_IconOption> _iconOptions = const [
    _IconOption('fitness_center', Icons.fitness_center, 'Sport / Gym'),
    _IconOption('menu_book', Icons.menu_book, 'Belajar / Baca'),
    _IconOption('self_improvement', Icons.self_improvement, 'Mindfulness'),
    _IconOption('work', Icons.work, 'Kerja / Proyek'),
    _IconOption('local_dining', Icons.local_dining, 'Makan / Diet'),
    _IconOption('bedtime', Icons.bedtime, 'Tidur / Istirahat'),
    _IconOption('sports_esports', Icons.sports_esports, 'Game'),
    _IconOption('music_note', Icons.music_note, 'Musik'),
    _IconOption('pets', Icons.pets, 'Peliharaan'),
    _IconOption('brush', Icons.brush, 'Kreatif / Seni'),
    _IconOption('favorite', Icons.favorite, 'Self-care'),
    _IconOption('directions_run', Icons.directions_run, 'Lari / Cardio'),
  ];

  // =============== THEME (samain kayak Home) ===============
  // Warna-warna utama yang dipakai untuk konsistensi tampilan (gradient + primary)
  static const _gradA = Color(0xFF5B2EFF);
  static const _gradB = Color(0xFF8E5CFF);
  static const _primary = Color(0xFF5B2EFF);

  // Style tombol utama (dipakai di bottom sheet untuk tombol simpan)
  ButtonStyle get _primaryButtonStyle => ElevatedButton.styleFrom(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: 0,
      );

  // Template InputDecoration agar field input konsisten (mirip Home)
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

  // Header khusus untuk bottom sheet (Tambah/Edit)
  // Ada judul + subtitle dengan background gradient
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

  @override
  void initState() {
    super.initState();

    // Saat halaman dibuka, ambil data kategori dari Supabase
    _fetchCategories();

    // Listener untuk search bar:
    // setiap user mengetik, _query diperbarui dan UI akan melakukan filter
    _searchController.addListener(() {
      setState(() {
        _query = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    // Bersihkan controller agar tidak terjadi memory leak
    _searchController.dispose();
    super.dispose();
  }

  // Ambil kategori dari tabel 'categories'
  Future<void> _fetchCategories() async {
    // Set loading true agar UI menampilkan indikator loading
    setState(() => _loading = true);

    // Query Supabase: ambil id, name, icon lalu urutkan berdasarkan name
    final response = await _supabaseClient
        .from('categories')
        .select('id, name, icon')
        .order('name', ascending: true)
        .execute();

    // Jika ada error dari Supabase
    if (response.error != null) {
      // ignore: avoid_print
      print('Error fetch categories: ${response.error?.message}');
      setState(() => _loading = false);
      return;
    }

    // Simpan data ke state agar tampil di UI
    setState(() {
      _categories = List<Map<String, dynamic>>.from(response.data ?? []);
      _loading = false;
    });
  }

  // Tambah kategori baru ke tabel 'categories'
  Future<void> _addCategory(String name, String iconName) async {
    final response = await _supabaseClient
        .from('categories')
        .insert({'name': name, 'icon': iconName})
        .execute();

    // Jika gagal insert
    if (response.error != null) {
      // ignore: avoid_print
      print('Error insert category: ${response.error?.message}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menambahkan kategori')),
      );
      return;
    }

    // Refresh list kategori setelah berhasil menambah
    await _fetchCategories();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kategori berhasil ditambahkan')),
    );
  }

  // Update kategori berdasarkan id (ubah name dan icon)
  Future<void> _updateCategory(int categoryId, String name, String iconName) async {
    final response = await _supabaseClient
        .from('categories')
        .update({'name': name, 'icon': iconName})
        .eq('id', categoryId)
        .execute();

    // Jika gagal update
    if (response.error != null) {
      // ignore: avoid_print
      print('Error update category: ${response.error?.message}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mengubah kategori')),
      );
      return;
    }

    // Refresh list kategori setelah berhasil update
    await _fetchCategories();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kategori berhasil diubah')),
    );
  }

  // Hapus kategori berdasarkan id
  Future<void> _deleteCategory(int categoryId) async {
    final response = await _supabaseClient
        .from('categories')
        .delete()
        .eq('id', categoryId)
        .execute();

    // Jika gagal hapus (misalnya karena category sedang dipakai oleh habit)
    if (response.error != null) {
      // ignore: avoid_print
      print('Error delete category: ${response.error?.message}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak bisa menghapus kategori. Mungkin sedang dipakai di habit.'),
        ),
      );
      return;
    }

    // Refresh list kategori setelah berhasil hapus
    await _fetchCategories();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kategori terhapus')),
    );
  }

  // Mengubah nama icon (string) menjadi IconData untuk ditampilkan pada kartu kategori
  IconData _iconFromName(String? name) {
    final opt = _iconOptions.firstWhere(
      (o) => o.name == name,
      orElse: () => const _IconOption('help_outline', Icons.help_outline, 'Lainnya'),
    );
    return opt.iconData;
  }

  // Mengambil label (teks) berdasarkan nama icon (string)
  // Dipakai untuk ditampilkan dan juga untuk mendukung search
  String _labelFromName(String? name) {
    final opt = _iconOptions.firstWhere(
      (o) => o.name == name,
      orElse: () => const _IconOption('help_outline', Icons.help_outline, 'Lainnya'),
    );
    return opt.label;
  }

  // FILTER SEARCH
  // Menghasilkan list kategori yang sudah difilter berdasarkan _query
  List<Map<String, dynamic>> get _filteredCategories {
    if (_query.isEmpty) return _categories;

    return _categories.where((c) {
      final name = (c['name'] ?? '').toString().toLowerCase();
      final iconName = c['icon']?.toString();
      final iconLabel = _labelFromName(iconName).toLowerCase();

      // Cocokkan query ke nama kategori atau label icon
      return name.contains(_query) || iconLabel.contains(_query);
    }).toList();
  }

  // ===================== BOTTOM SHEET: ADD (STYLE MIRIP HOME) =====================
  // Bottom sheet untuk menambah kategori baru (nama + pilih icon)

  void _openAddCategorySheet() {
    final nameController = TextEditingController();
    String? selectedIconName;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF5F6FA), // ✅ mirip Home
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
            // StatefulBuilder dipakai agar state di dalam bottom sheet bisa berubah
            // (misalnya saat user memilih icon)
            builder: (context, setModalState) {
              return SingleChildScrollView(
                child: Column(
                  children: [
                    // Handle kecil di atas sheet sebagai indikator bisa di-drag
                    Container(
                      width: 48,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),

                    // Header sheet (judul + subtitle)
                    _sheetHeader(
                      'Tambah Kategori',
                      'Buat kategori baru biar habit kamu makin rapi.',
                    ),
                    const SizedBox(height: 12),

                    _Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Nama Kategori', style: TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),

                          // Input nama kategori
                          TextField(
                            controller: nameController,
                            decoration: _inputDeco(
                              hint: 'Misal: Olahraga, Belajar, Me Time',
                              icon: Icons.edit_note_rounded,
                            ),
                          ),
                          const SizedBox(height: 14),

                          const Text('Pilih Icon', style: TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 10),

                          // Grid untuk memilih icon kategori
                          _IconGrid(
                            options: _iconOptions,
                            selectedName: selectedIconName,
                            onSelect: (name) => setModalState(() => selectedIconName = name),
                            primary: _primary,
                          ),

                          const SizedBox(height: 14),

                          // Tombol aksi: batal dan simpan
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.grey.shade700,
                                    side: BorderSide(color: Colors.grey.shade300),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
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
                                  onPressed: () async {
                                    final name = nameController.text.trim();

                                    // Validasi: nama & icon wajib diisi
                                    if (name.isEmpty || selectedIconName == null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Nama kategori & icon wajib diisi.')),
                                      );
                                      return;
                                    }

                                    // Simpan kategori baru ke Supabase
                                    await _addCategory(name, selectedIconName!);

                                    // Tutup sheet jika masih mounted
                                    if (ctx.mounted) Navigator.pop(ctx);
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

  // ===================== BOTTOM SHEET: EDIT (STYLE MIRIP HOME) =====================
  // Bottom sheet untuk edit kategori: prefill nama & icon yang sudah ada

  void _openEditCategorySheet(Map<String, dynamic> cat) {
    final nameController = TextEditingController(text: (cat['name'] ?? '').toString());
    String? selectedIconName = cat['icon']?.toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF5F6FA), // ✅ mirip Home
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
            // StatefulBuilder dipakai agar pilihan icon bisa berubah real-time di sheet
            builder: (context, setModalState) {
              return SingleChildScrollView(
                child: Column(
                  children: [
                    // Handle kecil di atas sheet
                    Container(
                      width: 48,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),

                    // Header sheet edit
                    _sheetHeader(
                      'Edit Kategori',
                      'Ubah nama atau icon kategori ini.',
                    ),
                    const SizedBox(height: 12),

                    _Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Nama Kategori', style: TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),

                          // Input nama kategori (prefill dari data lama)
                          TextField(
                            controller: nameController,
                            decoration: _inputDeco(
                              hint: 'Nama kategori',
                              icon: Icons.edit_note_rounded,
                            ),
                          ),
                          const SizedBox(height: 14),

                          const Text('Pilih Icon', style: TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 10),

                          // Grid pilihan icon
                          _IconGrid(
                            options: _iconOptions,
                            selectedName: selectedIconName,
                            onSelect: (name) => setModalState(() => selectedIconName = name),
                            primary: _primary,
                          ),

                          const SizedBox(height: 14),

                          // Tombol aksi: batal dan simpan edit
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.grey.shade700,
                                    side: BorderSide(color: Colors.grey.shade300),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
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
                                  onPressed: () async {
                                    final name = nameController.text.trim();

                                    // Validasi: nama & icon wajib diisi
                                    if (name.isEmpty || selectedIconName == null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Nama kategori & icon wajib diisi.')),
                                      );
                                      return;
                                    }

                                    // Update kategori ke Supabase berdasarkan id
                                    await _updateCategory(cat['id'] as int, name, selectedIconName!);

                                    // Tutup sheet jika masih mounted
                                    if (ctx.mounted) Navigator.pop(ctx);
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

  // Dialog konfirmasi sebelum menghapus kategori
  Future<void> _confirmDelete(Map<String, dynamic> cat) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Hapus Kategori'),
          content: Text('Yakin ingin menghapus kategori "${cat['name']}"?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Hapus', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    // Jika user mengkonfirmasi hapus, jalankan fungsi delete
    if (confirm == true) {
      await _deleteCategory(cat['id'] as int);
    }
  }

  @override
  Widget build(BuildContext context) {
    // List kategori yang sudah difilter oleh pencarian
    final filtered = _filteredCategories;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),

      // Floating button (+) untuk membuka bottom sheet tambah kategori
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddCategorySheet,
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        // RefreshIndicator agar bisa pull-to-refresh daftar kategori
        child: RefreshIndicator(
          onRefresh: _fetchCategories,
          color: _primary,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Header halaman kategori + search bar
              SliverToBoxAdapter(
                child: _CategoryHeader(
                  total: _categories.length,
                  controller: _searchController,
                  query: _query,
                  onClear: () => _searchController.clear(),
                  onBack: () => Navigator.canPop(context) ? Navigator.pop(context) : null,
                ),
              ),

              // Jika masih loading -> tampilkan spinner full halaman
              if (_loading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )

              // Jika tidak loading tapi hasil filter kosong -> tampilkan empty state
              else if (filtered.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _query.isEmpty ? Icons.category_outlined : Icons.search_off_rounded,
                          size: 56,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _query.isEmpty ? 'Belum ada kategori' : 'Tidak ada hasil',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _query.isEmpty
                              ? 'Tekan tombol + untuk buat kategori baru.'
                              : 'Coba kata kunci lain ya.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                        ),
                        if (_query.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () => _searchController.clear(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.close_rounded),
                            label: const Text('Hapus pencarian'),
                          )
                        ]
                      ],
                    ),
                  ),
                )

              // Jika ada data -> tampilkan list kategori
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
                  sliver: SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final cat = filtered[index];
                      final iconName = cat['icon']?.toString();
                      final title = (cat['name'] ?? '').toString();

                      // Kartu kategori menampilkan icon, nama, label, tombol edit & hapus
                      return _CategoryCard(
                        title: title,
                        iconData: _iconFromName(iconName),
                        label: _labelFromName(iconName),
                        onEdit: () => _openEditCategorySheet(cat),
                        onDelete: () => _confirmDelete(cat),
                        primary: _primary,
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

// ===================== UI WIDGETS =====================
// Widget di bawah ini adalah komponen UI pendukung agar kode lebih rapi:
// - _CategoryHeader: header halaman + search bar
// - _CategoryCard: kartu tiap kategori
// - _ActionPill: tombol kecil edit/hapus di kartu
// - _IconGrid: grid pilihan icon untuk sheet add/edit
// - _Card: wrapper card yang seragam
// - _IconOption: model data opsi icon

class _CategoryHeader extends StatelessWidget {
  final int total;
  final TextEditingController controller;
  final String query;
  final VoidCallback onClear;
  final VoidCallback? onBack;

  const _CategoryHeader({
    required this.total,
    required this.controller,
    required this.query,
    required this.onClear,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Tombol back ke halaman sebelumnya
              IconButton(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                tooltip: 'Kembali',
              ),
              const SizedBox(width: 4),
              // Icon kategori sebagai identitas halaman
              const Icon(Icons.category_rounded, color: Colors.white),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Kategori Habit',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              // Badge jumlah kategori
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$total kategori',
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
          Text(
            'Kelompokkan habit kamu biar lebih teratur.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 12,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 12),

          // SEARCH BAR
          // Input untuk mencari kategori berdasarkan nama atau label icon
          TextField(
            controller: controller,
            style: const TextStyle(color: Colors.black87),
            decoration: InputDecoration(
              hintText: 'Cari kategori...',
              hintStyle: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              prefixIcon: const Icon(Icons.search, color: Color(0xFF5B2EFF)),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
              // Tombol clear hanya muncul ketika query tidak kosong
              suffixIcon: (query.isEmpty)
                  ? null
                  : IconButton(
                      onPressed: onClear,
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

class _CategoryCard extends StatelessWidget {
  final String title;
  final IconData iconData;
  final String label;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final Color primary;

  const _CategoryCard({
    required this.title,
    required this.iconData,
    required this.label,
    required this.onEdit,
    required this.onDelete,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        // Kartu bisa ditap untuk langsung edit
        borderRadius: BorderRadius.circular(18),
        onTap: onEdit,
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
              // Icon kategori (dari iconName Supabase -> IconData)
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(iconData, color: primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                // Teks nama kategori + label (deskripsi icon)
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
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Tombol edit (pill kecil)
              _ActionPill(
                icon: Icons.edit_rounded,
                tooltip: 'Edit',
                bgColor: primary.withValues(alpha: 0.10),
                iconColor: primary,
                onTap: onEdit,
              ),
              const SizedBox(width: 8),
              // Tombol hapus (pill kecil)
              _ActionPill(
                icon: Icons.delete_rounded,
                tooltip: 'Hapus',
                bgColor: const Color(0xFFFFE8E8),
                iconColor: const Color(0xFFDE3B3B),
                onTap: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color bgColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _ActionPill({
    required this.icon,
    required this.tooltip,
    required this.bgColor,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        // Tap untuk menjalankan aksi edit/hapus
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
      ),
    );
  }
}

class _IconGrid extends StatelessWidget {
  final List<_IconOption> options;
  final String? selectedName;
  final ValueChanged<String> onSelect;
  final Color primary;

  const _IconGrid({
    required this.options,
    required this.selectedName,
    required this.onSelect,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    // Grid tampilan icon yang bisa dipilih user saat add/edit kategori
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1.0,
      ),
      itemCount: options.length,
      itemBuilder: (context, index) {
        final opt = options[index];
        final isSelected = selectedName == opt.name;

        return InkWell(
          // Saat dipilih, kirim nama icon ke parent melalui onSelect()
          onTap: () => onSelect(opt.name),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected ? primary : Colors.grey.shade300,
                width: isSelected ? 2 : 1,
              ),
              color: isSelected ? primary.withValues(alpha: 0.08) : Colors.white,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  opt.iconData,
                  size: 28,
                  color: isSelected ? primary : Colors.grey.shade800,
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    opt.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: isSelected ? primary : Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    // Wrapper card agar styling konsisten di beberapa bagian halaman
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

class _IconOption {
  // name = nama icon yang disimpan di database (string)
  final String name;

  // iconData = IconData Flutter untuk ditampilkan di UI
  final IconData iconData;

  // label = teks penjelasan icon (ditampilkan di UI dan dipakai untuk pencarian)
  final String label;

  const _IconOption(this.name, this.iconData, this.label);
}
