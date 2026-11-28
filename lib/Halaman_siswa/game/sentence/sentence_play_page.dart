import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/siswa_model.dart';
import '../../../services/api/sentence_service.dart';
import '../../../services/tts/tts_service.dart';
import '../../../widgets/custom_button.dart';
import '../../../widgets/student_background.dart';
import '../game_coin_manager.dart';
import 'sentence_how_to_play_dialog.dart';
import 'sentence_models.dart';

/// Halaman Permainan Susun Kalimat (Sentence Builder) - Sesi 5 Pertanyaan
/// Waktu sesi 100 detik, 1 soal keluar sekali per akun siswa, reward koin/uang & poin,
/// serta interaksi tap-to-place dan tap-to-remove yang mulus.
class SentencePlayPage extends StatefulWidget {
  final List<SentenceSoalModel> soals;
  final String difficulty;
  final SiswaModel? siswa;

  const SentencePlayPage({
    super.key,
    required this.soals,
    this.difficulty = 'campuran',
    this.siswa,
  });

  @override
  State<SentencePlayPage> createState() => _SentencePlayPageState();
}

class _SentencePlayPageState extends State<SentencePlayPage> {
  int _currentIndex = 0; // 0 sampai 4 (5 Soal)
  int _secondsRemaining = 100; // Timer Sesi 100 Detik
  Timer? _sessionTimer;

  // Status kata per soal
  List<String> _currentWordPool = [];
  final List<String> _currentPlacedWords = [];

  // Status Jawaban Per Soal
  bool _isAnswerChecked = false;
  bool _isCurrentCorrect = false;
  bool _isSpeaking = false;
  bool _isSubmitting = false;

  // Akumulasi Hasil 1 Sesi
  int _correctCount = 0;
  int _accumulatedScore = 0;
  final List<Map<String, dynamic>> _answeredRecords = [];

  @override
  void initState() {
    super.initState();
    _loadCurrentSoalWords();
    _startSessionTimer();
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    super.dispose();
  }

  void _loadCurrentSoalWords() {
    _currentPlacedWords.clear();
    _isAnswerChecked = false;
    _isCurrentCorrect = false;

    if (widget.soals.isNotEmpty && _currentIndex < widget.soals.length) {
      final currentSoal = widget.soals[_currentIndex];
      _currentWordPool = List<String>.from(currentSoal.shuffledWords);
    }
  }

  void _startSessionTimer() {
    _sessionTimer?.cancel();
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        // Waktu Habis!
        _sessionTimer?.cancel();
        _onTimeOut();
      }
    });
  }

  void _onTimeOut() {
    if (_isSubmitting) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('⏱️ Waktu sesi 100 detik telah habis! Menghitung skor akhir...'),
        backgroundColor: const Color(0xFFE11D48),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    _finishGameSession();
  }

  SentenceSoalModel get _currentSoal => widget.soals[_currentIndex];

  /// Ketuk kata di wadah bawah -> Masuk ke susunan kalimat
  void _onTapPoolWord(int index) {
    if (_isAnswerChecked) return;
    if (index >= 0 && index < _currentWordPool.length) {
      setState(() {
        final word = _currentWordPool.removeAt(index);
        _currentPlacedWords.add(word);
      });
    }
  }

  /// Ketuk kata di kalimat atas -> Kembalikan ke wadah bawah
  void _onTapPlacedWord(int index) {
    if (_isAnswerChecked) return;
    if (index >= 0 && index < _currentPlacedWords.length) {
      setState(() {
        final word = _currentPlacedWords.removeAt(index);
        _currentWordPool.add(word);
      });
    }
  }

  /// Kosongkan kata kembali ke pool
  void _resetWords() {
    if (_isAnswerChecked) return;
    setState(() {
      _loadCurrentSoalWords();
    });
  }

  /// Putar audio lafal bule via TTS
  Future<void> _playTtsAudio() async {
    if (_isSpeaking) return;
    setState(() => _isSpeaking = true);

    try {
      await TtsService.speak(_currentSoal.sentence);
    } catch (e) {
      debugPrint('TTS Error: $e');
    } finally {
      if (mounted) {
        setState(() => _isSpeaking = false);
      }
    }
  }

  /// Periksa Jawaban Soal Saat Ini
  void _checkCurrentAnswer() {
    if (_currentPlacedWords.isEmpty || _isAnswerChecked) return;

    final studentSentence = _currentPlacedWords.join(' ').trim().toLowerCase().replaceAll(RegExp(r'[^\w\s]'), '');
    final correctSentence = _currentSoal.sentence.trim().toLowerCase().replaceAll(RegExp(r'[^\w\s]'), '');

    final isCorrect = studentSentence == correctSentence;

    setState(() {
      _isAnswerChecked = true;
      _isCurrentCorrect = isCorrect;

      if (isCorrect) {
        _correctCount++;
        _accumulatedScore += 20; // 20 Poin per soal
      }

      _answeredRecords.add({
        'soal_id': _currentSoal.id,
        'is_correct': isCorrect,
        'score': isCorrect ? 20 : 0,
      });
    });
  }

  /// Pindah ke Soal Berikutnya atau Selesai
  void _goToNextQuestion() {
    if (_currentIndex < widget.soals.length - 1) {
      setState(() {
        _currentIndex++;
        _loadCurrentSoalWords();
      });
    } else {
      // Semua 5 Soal Telah Dijawab
      _sessionTimer?.cancel();
      _finishGameSession();
    }
  }

  /// Selesaikan Sesi Permainan & Kirim ke Backend
  Future<void> _finishGameSession() async {
    setState(() => _isSubmitting = true);

    // Hitung Bonus Sisa Waktu (1 detik sisa = +1 poin)
    final timeBonus = _secondsRemaining;
    final finalScore = _accumulatedScore + timeBonus;

    // Hitung Hadiah Koin (Uang):
    // 5 benar: 40 Koin
    // 3-4 benar: 25 Koin
    // 1-2 benar: 10 Koin
    // 0 benar: 5 Koin
    int coinsEarned = 5;
    int stars = 0;
    if (_correctCount == 5) {
      coinsEarned = 40;
      stars = 3;
    } else if (_correctCount >= 3) {
      coinsEarned = 25;
      stars = 2;
    } else if (_correctCount >= 1) {
      coinsEarned = 10;
      stars = 1;
    }

    final siswaId = widget.siswa?.id;
    if (siswaId != null) {
      try {
        await SentenceService.submitSession(
          siswaId: siswaId,
          score: finalScore,
          coinsEarned: coinsEarned,
          correctCount: _correctCount,
          secondsUsed: 100 - _secondsRemaining,
          answeredSoals: _answeredRecords,
          difficulty: widget.difficulty,
        );
      } catch (e) {
        debugPrint('Error submit session result: $e');
      }
    }

    // Tambah Koin ke GameCoinManager lokal
    GameCoinManager.addCoins(coinsEarned);

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    _showSessionResultDialog(
      stars: stars,
      correctCount: _correctCount,
      totalScore: finalScore,
      coinsEarned: coinsEarned,
      timeBonus: timeBonus,
    );
  }

  /// Dialog Hasil Sesi Permainan (Victory Modal)
  void _showSessionResultDialog({
    required int stars,
    required int correctCount,
    required int totalScore,
    required int coinsEarned,
    required int timeBonus,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Icon Trophy / Star
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF7C3AED).withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(stars >= 2 ? '🏆' : '👏', style: const TextStyle(fontSize: 34)),
                  ),
                ),
                const SizedBox(height: 14),

                Text(
                  stars == 3 ? 'Sempurna!' : (stars == 2 ? 'Hebat Sekali!' : 'Bagus!'),
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Kamu berhasil menjawab $correctCount dari 5 soal dengan benar!',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 16),

                // Bintang
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (idx) {
                    final earned = idx < stars;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        earned ? Icons.star_rounded : Icons.star_outline_rounded,
                        size: 36,
                        color: earned ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 16),

                // Rincian Skor & Koin
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatColumn('🎯', 'Benar', '$correctCount / 5'),
                      Container(height: 30, width: 1, color: const Color(0xFFE2E8F0)),
                      _buildStatColumn('🏆', 'Skor', '$totalScore pts'),
                      Container(height: 30, width: 1, color: const Color(0xFFE2E8F0)),
                      _buildStatColumn('🪙', 'Uang/Koin', '+$coinsEarned'),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Info Bonus Waktu
                if (timeBonus > 0)
                  Text(
                    '⚡ Termasuk bonus sisa waktu: +$timeBonus pts',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF10B981),
                    ),
                  ),
                const SizedBox(height: 20),

                // Tombol Aksi
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.pop(context); // Kembali ke Beranda Susun Kalimat
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        child: Text(
                          'Menu Utama',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: CustomButton(
                        text: 'Main 5 Soal Baru 🚀',
                        gradientColors: const [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                        onTap: () {
                          Navigator.pop(ctx);
                          Navigator.pop(context); // Kembali ke menu dan siswa bisa klik Main lagi
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatColumn(String emoji, String label, String value) {
    return Column(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 18)),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 10,
            color: const Color(0xFF64748B),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_currentIndex + 1) / widget.soals.length;

    return WillPopScope(
      onWillPop: () async {
        final exit = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Keluar dari Permainan?',
              style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            content: Text(
              'Sesi permainan 5 soal ini sedang berlangsung. Progres sesi saat ini akan terhenti.',
              style: GoogleFonts.poppins(fontSize: 12.5, color: const Color(0xFF475569)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('Lanjut Main', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE11D48)),
                child: Text('Keluar', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        );
        return exit ?? false;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF7FAFE),
        body: StudentBackground(
          child: SafeArea(
            child: Column(
              children: [
                // 1. Header Navigasi & Timer
                _buildPlayHeader(context),

                // 2. Linear Progress Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: const Color(0xFFE2E8F0),
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 3. Konten Soal Aktif
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Kartu Soal & Arti
                        _buildChallengeCard(),
                        const SizedBox(height: 16),

                        // Wadah Kalimat Siswa (Drop Zone)
                        _buildDropTargetArea(),
                        const SizedBox(height: 18),

                        // Wadah Keping Kata (Pool)
                        _buildWordPoolArea(),
                        const SizedBox(height: 18),

                        // Banner Feedback Hasil Soal
                        if (_isAnswerChecked) _buildAnswerFeedbackBanner(),

                        const SizedBox(height: 18),

                        // Tombol Aksi (Reset, Periksa, atau Lanjut)
                        _buildActionButtons(),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Header Navigasi, Indikator Soal, dan Timer Sesi 100 Detik
  Widget _buildPlayHeader(BuildContext context) {
    Color timerColor = const Color(0xFF10B981); // Hijau
    if (_secondsRemaining <= 25) {
      timerColor = const Color(0xFFEF4444); // Merah
    } else if (_secondsRemaining <= 50) {
      timerColor = const Color(0xFFF59E0B); // Kuning
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          // Tombol Kembali
          InkWell(
            onTap: () => Navigator.maybePop(context),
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

          // Chip Soal X / 5
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.25),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              'Soal ${_currentIndex + 1} / ${widget.soals.length}',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const Spacer(),

          // Chip Timer Sesi 100 Detik
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: timerColor, width: 1.4),
            ),
            child: Row(
              children: [
                Icon(Icons.timer_outlined, size: 15, color: timerColor),
                const SizedBox(width: 5),
                Text(
                  '${_secondsRemaining}s',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: timerColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Tombol Bantuan Petunjuk (?)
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

  /// Kartu Tantangan Soal (Arti Bahasa Indonesia & Audio Hint)
  Widget _buildChallengeCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Baris Badge Kategori & Kesulitan
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (_currentSoal.tensesCategory != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEDE9FE),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _currentSoal.tensesCategory!,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF7C3AED),
                    ),
                  ),
                )
              else
                const SizedBox.shrink(),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _currentSoal.difficulty.toUpperCase(),
                  style: GoogleFonts.poppins(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Text(
            'Susun kata menjadi kalimat bahasa Inggris yang benar:',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),

          // Teks Arti Indonesia
          Text(
            _currentSoal.meaning,
            style: GoogleFonts.poppins(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),

          // Tombol Bantuan Audio Bule (TTS)
          InkWell(
            onTap: _playTtsAudio,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: _isSpeaking ? const Color(0xFFEDE9FE) : const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _isSpeaking ? const Color(0xFF8B5CF6) : const Color(0xFF86EFAC),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isSpeaking ? Icons.volume_up_rounded : Icons.volume_down_rounded,
                    size: 18,
                    color: _isSpeaking ? const Color(0xFF7C3AED) : const Color(0xFF16A34A),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _isSpeaking ? 'Memutar Audio...' : 'Dengarkan Lafal Bule 🔊',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _isSpeaking ? const Color(0xFF7C3AED) : const Color(0xFF16A34A),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Tips jika ada
          if (_currentSoal.grammarTips != null && _currentSoal.grammarTips!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb_outline_rounded, size: 14, color: Color(0xFFF59E0B)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Tips: ${_currentSoal.grammarTips}',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Area Wadah Kalimat Siswa (Drop Zone)
  Widget _buildDropTargetArea() {
    return Container(
      constraints: const BoxConstraints(minHeight: 110),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _currentPlacedWords.isNotEmpty ? const Color(0xFF8B5CF6) : const Color(0xFFCBD5E1),
          width: 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C3AED).withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Susunan Kalimatmu:',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF475569),
                ),
              ),
              if (_currentPlacedWords.isNotEmpty)
                Text(
                  '${_currentPlacedWords.length} / ${_currentPlacedWords.length + _currentWordPool.length} kata',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF7C3AED),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          if (_currentPlacedWords.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Column(
                  children: [
                    const Icon(Icons.touch_app_rounded, color: Color(0xFF94A3B8), size: 26),
                    const SizedBox(height: 6),
                    Text(
                      'Ketuk kata di bawah untuk menyusun kalimat',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 10,
              children: List.generate(_currentPlacedWords.length, (idx) {
                final word = _currentPlacedWords[idx];
                return _buildPlacedWordChip(word, idx);
              }),
            ),
        ],
      ),
    );
  }

  Widget _buildPlacedWordChip(String word, int index) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _onTapPlacedWord(index),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.25),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                word,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              if (!_isAnswerChecked) ...[
                const SizedBox(width: 6),
                const Icon(Icons.close_rounded, size: 14, color: Colors.white70),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Wadah Keping Kata Acak (Pool)
  Widget _buildWordPoolArea() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F3FF),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFDDD6FE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🧩', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 6),
              Text(
                'Pilihan Keping Kata:',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF5B21B6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_currentWordPool.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'Semua kata telah dimasukkan ke kalimat! 👏',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF7C3AED),
                  ),
                ),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 10,
              children: List.generate(_currentWordPool.length, (idx) {
                final word = _currentWordPool[idx];
                return _buildPoolWordChip(word, idx);
              }),
            ),
        ],
      ),
    );
  }

  Widget _buildPoolWordChip(String word, int index) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _onTapPoolWord(index),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFC4B5FD), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.08),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            word,
            style: GoogleFonts.poppins(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
        ),
      ),
    );
  }

  /// Banner Feedback Jawaban Benar / Salah
  Widget _buildAnswerFeedbackBanner() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _isCurrentCorrect ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isCurrentCorrect ? const Color(0xFF86EFAC) : const Color(0xFFFECACA),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            _isCurrentCorrect ? Icons.check_circle_rounded : Icons.info_outline_rounded,
            color: _isCurrentCorrect ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isCurrentCorrect ? 'Luar Biasa! Jawabanmu Tepat! ✨' : 'Belum Tepat!',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _isCurrentCorrect ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _isCurrentCorrect
                    ? '+20 Poin berhasil kamu raih!'
                    : 'Kalimat yang benar: "${_currentSoal.sentence}"',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: _isCurrentCorrect ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Tombol Aksi (Reset & Periksa / Lanjut)
  Widget _buildActionButtons() {
    final canCheck = _currentPlacedWords.isNotEmpty && !_isAnswerChecked;
    final isLastQuestion = _currentIndex >= widget.soals.length - 1;

    return Row(
      children: [
        if (!_isAnswerChecked)
          // Tombol Reset
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: OutlinedButton(
              onPressed: _currentPlacedWords.isEmpty ? null : _resetWords,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                side: BorderSide(
                  color: _currentPlacedWords.isEmpty ? const Color(0xFFE2E8F0) : const Color(0xFFCBD5E1),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.refresh_rounded,
                    size: 18,
                    color: _currentPlacedWords.isEmpty ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Reset',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _currentPlacedWords.isEmpty ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Tombol Periksa atau Lanjut
        Expanded(
          child: _isAnswerChecked
              ? CustomButton(
                  text: isLastQuestion ? 'Lihat Hasil Akhir 🏆' : 'Soal Selanjutnya ➡️',
                  icon: isLastQuestion ? Icons.emoji_events_rounded : Icons.arrow_forward_rounded,
                  gradientColors: isLastQuestion
                      ? const [Color(0xFFF59E0B), Color(0xFFD97706)]
                      : const [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                  onTap: _goToNextQuestion,
                )
              : CustomButton(
                  text: 'Periksa Jawaban ✨',
                  icon: Icons.check_circle_rounded,
                  gradientColors: canCheck
                      ? const [Color(0xFF8B5CF6), Color(0xFF6D28D9)]
                      : const [Color(0xFFCBD5E1), Color(0xFF94A3B8)],
                  onTap: canCheck ? _checkCurrentAnswer : null,
                ),
        ),
      ],
    );
  }
}
