import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/siswa_model.dart';
import '../../../services/api/sentence_service.dart';
import '../../../widgets/custom_button.dart';
import '../../../widgets/student_background.dart';
import '../game_coin_manager.dart';
import 'sentence_how_to_play_dialog.dart';
import 'sentence_models.dart';
import 'sentence_play_page.dart';

/// Halaman Beranda Game Susun Kalimat (Sentence Builder)
/// Mode Santai 5 Soal per Sesi dengan Pemilihan Tingkat Kesulitan (Mudah, Sedang, Sulit, Campuran),
/// 1 soal hanya muncul 1 kali per akun siswa, reward koin/uang dan poin, serta petunjuk bermain (?).
class SentenceHomePage extends StatefulWidget {
  final SiswaModel? siswa;

  const SentenceHomePage({super.key, this.siswa});

  @override
  State<SentenceHomePage> createState() => _SentenceHomePageState();
}

class _SentenceHomePageState extends State<SentenceHomePage> {
  bool _isLoading = true;
  SentenceSessionStatsModel? _stats;
  String _selectedDifficulty = 'campuran'; // 'mudah', 'sedang', 'sulit', 'campuran'

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _isLoading = true);
    final siswaId = widget.siswa?.id;

    try {
      if (siswaId != null) {
        final res = await SentenceService.getStats(siswaId: siswaId);
        if (res['success'] == true && res['data'] != null) {
          _stats = SentenceSessionStatsModel.fromJson(res['data']);
          if (_stats != null) {
            GameCoinManager.setCoins(_stats!.koin);
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading sentence stats: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  int get _userKoin => _stats?.koin ?? GameCoinManager.coins.value;
  int get _totalScore => _stats?.totalScore ?? 0;
  int get _totalAnswered => _stats?.totalAnswered ?? 0;

  /// Mulai Sesi Bermain 5 Soal
  Future<void> _startSession() async {
    final siswaId = widget.siswa?.id;

    // Tampilkan Loading Dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
        ),
      ),
    );

    try {
      final res = await SentenceService.getSessionSoals(
        siswaId: siswaId,
        difficulty: _selectedDifficulty,
        limit: 5,
      );

      if (!mounted) return;
      Navigator.pop(context); // Tutup loading

      if (res['success'] == true && res['data'] is List && (res['data'] as List).isNotEmpty) {
        final List<SentenceSoalModel> soals = (res['data'] as List)
            .map((item) => SentenceSoalModel.fromJson(item))
            .toList();

        final allCompleted = res['all_completed'] == true;

        if (allCompleted) {
          // Bank soal baru habis untuk tingkat kesulitan ini
          _showAllCompletedDialog(soals);
        } else {
          _navigateToPlay(soals);
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Belum ada soal tersedia untuk kategori ini. Guru akan segera menambahkan!'),
            backgroundColor: const Color(0xFF334155),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Tutup loading jika masih terbuka
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat soal: $e'),
            backgroundColor: const Color(0xFFE11D48),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  void _showAllCompletedDialog(List<SentenceSoalModel> fallbackSoals) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            const Text('🏆', style: TextStyle(fontSize: 26)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Semua Soal Telah Selesai!',
                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Text(
          'Hebat! Kamu telah menyelesaikan semua soal unik di kategori ini. Kamu tetap bisa mengulang bermain atau me-reset riwayat soal.',
          style: GoogleFonts.poppins(fontSize: 12.5, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              if (widget.siswa?.id != null) {
                await SentenceService.resetHistory(siswaId: widget.siswa!.id!);
                _loadStats();
              }
              _navigateToPlay(fallbackSoals);
            },
            child: Text(
              'Reset Riwayat & Main',
              style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF7C3AED)),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _navigateToPlay(fallbackSoals);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AED),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              'Tetap Mainkan',
              style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToPlay(List<SentenceSoalModel> soals) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (c) => SentencePlayPage(
          soals: soals,
          difficulty: _selectedDifficulty,
          siswa: widget.siswa,
        ),
      ),
    ).then((_) => _loadStats());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFE),
      body: StudentBackground(
        child: SafeArea(
          child: Column(
            children: [
              // 1. Header Navigasi Atas (Bebas Overflow)
              _buildHeader(context),

              // 2. Konten Utama
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
                        ),
                      )
                    : RefreshIndicator(
                        color: const Color(0xFF7C3AED),
                        onRefresh: _loadStats,
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Hero Stat Banner (Perbaikan Overflow Gambar 2)
                              _buildHeroBanner(),
                              const SizedBox(height: 22),

                              // Pilihan Tingkat Kesulitan
                              Text(
                                'Pilih Tingkat Kesulitan',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Pilih tantangan yang kamu sukai untuk 5 soal sesi ini',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Kartu Pilihan Difficulty
                              _buildDifficultyOptions(),
                              const SizedBox(height: 20),

                              // Info Aturan & Hadiah Sesi
                              _buildSessionRulesCard(),
                              const SizedBox(height: 24),

                              // Tombol Mulai Bermain (5 Soal)
                              CustomButton(
                                text: 'Mulai Bermain (5 Soal) 🚀',
                                icon: Icons.play_arrow_rounded,
                                gradientColors: const [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                                onTap: _startSession,
                              ),
                              const SizedBox(height: 28),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Header Navigasi dengan Tombol Icon Tanda Tanya (?) Cara Bermain (Bebas Overflow)
  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          // Tombol Kembali
          InkWell(
            onTap: () => Navigator.pop(context),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF1F5F9)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 18,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Judul Halaman (Expanded agar aman dari overflow)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Susun Kalimat',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  'Asah tata bahasa Inggris & susun 5 kalimat seru',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Tombol Petunjuk (?) Sesuai Permintaan User
          GestureDetector(
            onTap: () => showSentenceHowToPlay(context),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFDDD6FE)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Center(
                child: Icon(
                  Icons.help_outline_rounded,
                  color: Color(0xFF7C3AED),
                  size: 21,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Banner Hero Rapi & Bebas Render Overflow (Solusi Gambar 2)
  Widget _buildHeroBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF7C3AED), Color(0xFF5B21B6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C3AED).withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Baris Banner dengan Expanded agar tidak overflow
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text('🧩', style: TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sentence Builder',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Tantangan 5 Soal Sekali Main',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              // Tombol Bantuan Mini
              GestureDetector(
                onTap: () => showSentenceHowToPlay(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.help_outline_rounded, color: Colors.white, size: 13),
                      const SizedBox(width: 4),
                      Text(
                        'Aturan',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 14),

          // 3 Baris Statistik Progres (Menggunakan Expanded seimbang)
          Row(
            children: [
              _buildBannerStatItem(
                icon: '🪙',
                label: 'Uang/Koin',
                value: '$_userKoin',
              ),
              const SizedBox(width: 8),
              _buildBannerStatItem(
                icon: '🏆',
                label: 'Total Poin',
                value: '$_totalScore',
              ),
              const SizedBox(width: 8),
              _buildBannerStatItem(
                icon: '🎯',
                label: 'Soal Selesai',
                value: '$_totalAnswered',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBannerStatItem({
    required String icon,
    required String label,
    required String value,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(icon, style: const TextStyle(fontSize: 12)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 9.5,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Pilihan Tingkat Kesulitan (Mudah, Sedang, Sulit, Campuran)
  Widget _buildDifficultyOptions() {
    final options = [
      {
        'key': 'campuran',
        'title': 'Campuran (Acak)',
        'desc': 'Kombinasi semua tingkat kesulitan untuk variasi seru',
        'emoji': '🌈',
        'color': const Color(0xFF7C3AED),
      },
      {
        'key': 'mudah',
        'title': 'Mudah (Easy)',
        'desc': '3–4 Kata: Kalimat sederhana & kata dasar S+V+O',
        'emoji': '🟢',
        'color': const Color(0xFF10B981),
      },
      {
        'key': 'sedang',
        'title': 'Sedang (Medium)',
        'desc': '5–6 Kata: Tenses lampau & sedang berlangsung',
        'emoji': '🟡',
        'color': const Color(0xFFF59E0B),
      },
      {
        'key': 'sulit',
        'title': 'Sulit (Hard)',
        'desc': '7+ Kata: Klausa penghubung & kalimat majemuk',
        'emoji': '🔴',
        'color': const Color(0xFFEF4444),
      },
    ];

    return Column(
      children: options.map((opt) {
        final key = opt['key'] as String;
        final isSelected = _selectedDifficulty == key;
        final color = opt['color'] as Color;

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => setState(() => _selectedDifficulty = key),
              borderRadius: BorderRadius.circular(18),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.white : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSelected ? color : const Color(0xFFE2E8F0),
                    width: isSelected ? 2.0 : 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.15),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          opt['emoji'] as String,
                          style: const TextStyle(fontSize: 18),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            opt['title'] as String,
                            style: GoogleFonts.poppins(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            opt['desc'] as String,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isSelected)
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check_rounded, color: Colors.white, size: 14),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  /// Kartu Aturan & Hadiah Sesi Permainan
  Widget _buildSessionRulesCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F3FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDDD6FE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('💡', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Text(
                'Aturan Sesi Permainan',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF5B21B6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildRuleItem('📝', '5 Soal per sesi: Tiap soal hanya keluar 1x di akunmu (tidak berulang).'),
          const SizedBox(height: 6),
          _buildRuleItem('⏱️', 'Waktu 100 Detik: Cukup santai untuk berpikir, sisa waktu jadi bonus skor!'),
          const SizedBox(height: 6),
          _buildRuleItem('🪙', 'Hadiah Koin & Poin: Tambah uang koin dan poin langsung ke akunmu.'),
        ],
      ),
    );
  }

  Widget _buildRuleItem(String emoji, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 13)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              height: 1.4,
              color: const Color(0xFF475569),
            ),
          ),
        ),
      ],
    );
  }
}
