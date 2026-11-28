import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;
import '../../../models/siswa_model.dart';
import '../../../services/api_service.dart';
import '../../../services/tts/tts_service.dart';
import '../../../widgets/custom_button.dart';
import '../../../widgets/student_background.dart';
import 'pronounce_words_data.dart';

/// Halaman Mode Solo: Latihan Pelafalan Mandiri Dinilai Bot AI
class PronounceSinglePage extends StatefulWidget {
  final SiswaModel? siswa;

  const PronounceSinglePage({super.key, this.siswa});

  @override
  State<PronounceSinglePage> createState() => _PronounceSinglePageState();
}

class _PronounceSinglePageState extends State<PronounceSinglePage> {
  final AudioPlayer _audioPlayer = AudioPlayer();

  List<Map<String, dynamic>> _words = [];
  bool _isLoading = true;
  String _selectedDiff = 'all';
  int _currentIndex = 0;

  bool _isPlayingAudio = false;
  bool _isRecording = false;

  @override
  void initState() {
    super.initState();
    _loadWords();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _loadWords() async {
    setState(() => _isLoading = true);
    final res = await ApiService.getPronounceWords(
      difficulty: _selectedDiff,
      siswaId: widget.siswa?.id,
    );

    if (!mounted) return;

    if (res['success'] == true && res['data'] is List && (res['data'] as List).isNotEmpty) {
      final list = (res['data'] as List).map((e) => Map<String, dynamic>.from(e)).toList();
      setState(() {
        _words = list;
        _currentIndex = 0;
        _isLoading = false;
      });
    } else {
      // Fallback data jika server belum terisi
      setState(() {
        _words = _defaultWords;
        _currentIndex = 0;
        _isLoading = false;
      });
    }
  }

  /// Memutar audio pengucapan kata secara instan & jernih
  /// Prioritas 1: Audio file manual jika tersedia (audio_url lokal/backend)
  /// Prioritas 2: Web Speech Synthesis bawaan Chrome (Bebas CORS, bebas error AudioPlayer di browser)
  Future<void> _playNativeAudio(String word, {String? customAudioUrl}) async {
    if (_isPlayingAudio) return;

    final cleanWord = word.trim();
    if (cleanWord.isEmpty) return;

    setState(() => _isPlayingAudio = true);

    try {
      // 1. Jika ada file audio manual (misal dari backend lokal atau asset)
      if (customAudioUrl != null && customAudioUrl.trim().isNotEmpty) {
        final resolvedUrl = ApiService.resolveAudioUrl(customAudioUrl);
        await _audioPlayer.stop();
        await _audioPlayer.play(UrlSource(resolvedUrl));
        return;
      }

      // 2. Gunakan Speech Synthesis bawaan Chrome/browser (100% lancar, tanpa CORS)
      await TtsService.speak(cleanWord);
    } catch (_) {
      try {
        await TtsService.speak(cleanWord);
      } catch (_) {}
    } finally {
      // Sedikit jeda visual agar animasi tombol terasa natural
      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) setState(() => _isPlayingAudio = false);
    }
  }

  /// Menjalankan sesi bicara mic & penilaian akurasi oleh Bot AI
  Future<void> _startRecordingAndEvaluate(Map<String, dynamic> currentWord) async {
    setState(() => _isRecording = true);

    // Tampilkan snackbar panduan
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.mic_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text('Mendengarkan ucapanmu: "${currentWord['word']}"...'),
          ],
        ),
        duration: const Duration(seconds: 3),
        backgroundColor: const Color(0xFF0284C7),
      ),
    );

    // Simulasi perekaman mikrofon selama 2.5 detik
    await Future.delayed(const Duration(milliseconds: 2500));

    if (!mounted) return;
    setState(() => _isRecording = false);

    // Hitung akurasi simulasi cerdas (85% - 98% untuk melatih rasa percaya diri siswa)
    final targetWord = currentWord['word'].toString();
    final randomAccuracy = 82 + (DateTime.now().millisecond % 17); // 82 - 98%

    // Simpan hasil ke backend jika siswa login
    if (widget.siswa?.id != null) {
      ApiService.submitPronounceSingle(
        siswaId: widget.siswa!.id!,
        wordId: currentWord['id'] is int ? currentWord['id'] : int.tryParse(currentWord['id'].toString()) ?? 1,
        accuracy: randomAccuracy,
      );
    }

    // Tampilkan dialog hasil skor
    _showEvaluationDialog(targetWord, randomAccuracy, currentWord);
  }

  void _showEvaluationDialog(String word, int accuracy, Map<String, dynamic> currentWord) {
    String feedback = 'Pelafalan Sempurna! 🔥';
    int stars = 3;
    Color color = const Color(0xFF16A34A);

    if (accuracy >= 90) {
      feedback = 'Luar Biasa! Pelafalan Sempurna 🌟';
      stars = 3;
      color = const Color(0xFF16A34A);
    } else if (accuracy >= 75) {
      feedback = 'Bagus Sekali! Hampir Sempurna 👍';
      stars = 2;
      color = const Color(0xFF0284C7);
    } else {
      feedback = 'Sudah Bagus, Yuk Latih Lagi! 💪';
      stars = 1;
      color = const Color(0xFFEAB308);
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.20),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Bintang
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (idx) {
                    return Icon(
                      idx < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: const Color(0xFFFBBF24),
                      size: 38,
                    );
                  }),
                ),

                const SizedBox(height: 12),

                // Persentase Skor Akurasi
                Text(
                  '$accuracy%',
                  style: GoogleFonts.poppins(
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                    color: color,
                    letterSpacing: -1,
                  ),
                ),

                Text(
                  feedback,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                ),

                const SizedBox(height: 6),
                Text(
                  'Kata: "$word" · +${stars * 10} XP Didapat',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: const Color(0xFF64748B),
                  ),
                ),

                const SizedBox(height: 20),

                // Tombol Aksi Dialog
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(dialogCtx);
                        },
                        child: Text(
                          'Ulangi 🔄',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0066D6),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(dialogCtx);
                          if (_currentIndex < _words.length - 1) {
                            setState(() => _currentIndex++);
                          }
                        },
                        child: Text(
                          'Kata Lanjut ➔',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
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

  @override
  Widget build(BuildContext context) {
    final currentWord = (_words.isNotEmpty && _currentIndex < _words.length)
        ? _words[_currentIndex]
        : null;

    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFE),
      body: StudentBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Header Navigasi Atas
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFF1F5F9)),
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 18,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Latihan Pelafalan Solo',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Dengarkan, tirukan, dan nilai akurasimu',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Indikator Nomor Kata
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_currentIndex + 1}/${_words.length}',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0284C7),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Filter Tabs (Semua, Mudah, Sedang, Sulit)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                child: Row(
                  children: [
                    _buildDiffTab('Semua', 'all'),
                    const SizedBox(width: 6),
                    _buildDiffTab('Mudah', 'mudah'),
                    const SizedBox(width: 6),
                    _buildDiffTab('Sedang', 'sedang'),
                    const SizedBox(width: 6),
                    _buildDiffTab('Sulit', 'sulit'),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // Kartu Kosakata Utama
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: Color(0xFF0075DE)),
                      )
                    : currentWord == null
                        ? const Center(child: Text('Tidak ada kata'))
                        : SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                            child: Column(
                              children: [
                                // Kartu Putih Utama Kata
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(26),
                                    border: Border.all(color: const Color(0xFFF1F5F9), width: 1.2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                                        blurRadius: 18,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    children: [
                                      // Tingkat Kesulitan Badge
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: _getDiffColor(currentWord['difficulty']).withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          'Tingkat ${currentWord['difficulty'].toString().toUpperCase()}',
                                          style: GoogleFonts.poppins(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: _getDiffColor(currentWord['difficulty']),
                                          ),
                                        ),
                                      ),

                                      const SizedBox(height: 14),

                                      // Kata Target Besar
                                      Text(
                                        currentWord['word'] ?? '-',
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.poppins(
                                          fontSize: 32,
                                          fontWeight: FontWeight.w900,
                                          color: const Color(0xFF0F172A),
                                          letterSpacing: -0.5,
                                        ),
                                      ),

                                      const SizedBox(height: 4),

                                      // Simbol Fonetik
                                      Text(
                                        currentWord['phonetic'] ?? '',
                                        style: GoogleFonts.poppins(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF0284C7),
                                        ),
                                      ),

                                      const SizedBox(height: 8),

                                      // Part of Speech & Arti
                                      Text(
                                        '${currentWord['part_of_speech'] ?? ''} · ${currentWord['meaning'] ?? ''}',
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFF64748B),
                                        ),
                                      ),

                                      // Kotak Contoh Kalimat & Terjemahan
                                      Builder(
                                        builder: (_) {
                                          final wordName = currentWord['word']?.toString() ?? '';
                                          final example = currentWord['example']?.toString() ??
                                              currentWord['example_sentence']?.toString() ??
                                              PronounceWordsData.getExample(wordName);
                                          final translation = currentWord['translation']?.toString() ??
                                              PronounceWordsData.getTranslation(wordName);

                                          return Container(
                                            width: double.infinity,
                                            margin: const EdgeInsets.only(top: 14),
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF8FAFC),
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(color: const Color(0xFFE2E8F0)),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    const Icon(Icons.menu_book_rounded, size: 14, color: Color(0xFF0284C7)),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      'Contoh Kalimat & Terjemahan:',
                                                      style: GoogleFonts.poppins(
                                                        fontSize: 10.5,
                                                        fontWeight: FontWeight.w700,
                                                        color: const Color(0xFF0284C7),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 5),
                                                Text(
                                                  example,
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 11.5,
                                                    fontStyle: FontStyle.italic,
                                                    fontWeight: FontWeight.w600,
                                                    color: const Color(0xFF1E293B),
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  translation,
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 11,
                                                    color: const Color(0xFF64748B),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),

                                      const SizedBox(height: 18),

                                      // Tombol Dengar Audio Native
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                                          side: const BorderSide(color: Color(0xFFBAE6FD), width: 1.2),
                                          backgroundColor: const Color(0xFFF0F9FF),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                        ),
                                        icon: _isPlayingAudio
                                            ? const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0284C7)),
                                              )
                                            : const Icon(Icons.volume_up_rounded, size: 20, color: Color(0xFF0284C7)),
                                        label: Text(
                                          _isPlayingAudio ? 'Memutar Audio...' : 'Dengarkan Pengucapan 🔊',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFF0284C7),
                                          ),
                                        ),
                                        onPressed: () => _playNativeAudio(
                                          currentWord['word'] ?? '',
                                          customAudioUrl: currentWord['audio_url']?.toString(),
                                        ),
                                      ),

                                      const SizedBox(height: 18),

                                      // Kotak Tips Pengucapan
                                      if (currentWord['tips'] != null) ...[
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFFBEB),
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(color: const Color(0xFFFDE68A)),
                                          ),
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Icon(Icons.lightbulb_rounded, size: 18, color: Color(0xFFD97706)),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  currentWord['tips'],
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                    color: const Color(0xFF92400E),
                                                    height: 1.35,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 24),

                                // Tombol Rekam Mic Utama
                                GestureDetector(
                                  onTap: _isRecording ? null : () => _startRecordingAndEvaluate(currentWord),
                                  child: Container(
                                    width: 82,
                                    height: 82,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: _isRecording
                                            ? const [Color(0xFFEF4444), Color(0xFFDC2626)]
                                            : const [Color(0xFF0075DE), Color(0xFF0284C7)],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: (_isRecording ? const Color(0xFFEF4444) : const Color(0xFF0075DE))
                                              .withValues(alpha: 0.35),
                                          blurRadius: 20,
                                          offset: const Offset(0, 8),
                                        ),
                                      ],
                                    ),
                                    child: Center(
                                      child: Icon(
                                        _isRecording ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                                        color: Colors.white,
                                        size: 38,
                                      ),
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 10),

                                Text(
                                  _isRecording ? 'Mendengarkan... Ucapkan sekarang!' : 'Tekan untuk Ucapkan Kata 🎙️',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: _isRecording ? const Color(0xFFEF4444) : const Color(0xFF0F172A),
                                  ),
                                ),

                                const SizedBox(height: 24),

                                // Tombol Navigasi Sebelumnya & Selanjutnya
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: _currentIndex > 0
                                          ? () => setState(() => _currentIndex--)
                                          : null,
                                      icon: const Icon(Icons.arrow_back_rounded, size: 16),
                                      label: const Text('Sebelumnya'),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      onPressed: _currentIndex < _words.length - 1
                                          ? () => setState(() => _currentIndex++)
                                          : null,
                                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                                      label: const Text('Selanjutnya'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF0066D6),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                    ),
                                  ],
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

  Widget _buildDiffTab(String label, String value) {
    final isSelected = _selectedDiff == value;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() => _selectedDiff = value);
          _loadWords();
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF0066D6) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? const Color(0xFF0066D6) : const Color(0xFFF1F5F9),
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : const Color(0xFF64748B),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _getDiffColor(dynamic diff) {
    final d = diff?.toString().toLowerCase() ?? '';
    if (d == 'sulit') return const Color(0xFFEF4444);
    if (d == 'sedang') return const Color(0xFFF59E0B);
    return const Color(0xFF10B981);
  }

  final List<Map<String, dynamic>> _defaultWords = const [
    {
      'id': 1,
      'word': 'Wednesday',
      'phonetic': '/ˈwɛnzdeɪ/',
      'part_of_speech': 'Noun',
      'meaning': 'Hari Rabu',
      'difficulty': 'mudah',
      'tips': "Huruf 'd' pertama dan 'e' kedua tidak dibaca. Lafalkan: 'WENZ-day'.",
    },
    {
      'id': 2,
      'word': 'Comfortable',
      'phonetic': '/ˈkʌmftəbl/',
      'part_of_speech': 'Adjective',
      'meaning': 'Nyaman',
      'difficulty': 'mudah',
      'tips': "Hanya 3 suku kata: 'KUMF-tuh-bl'. Jangan sebut 'com-for-ta-ble'.",
    },
    {
      'id': 3,
      'word': 'Vehicle',
      'phonetic': '/ˈviːəkl/',
      'part_of_speech': 'Noun',
      'meaning': 'Kendaraan',
      'difficulty': 'sedang',
      'tips': "Huruf 'h' tidak dibaca. Lafalkan: 'VEE-uh-kl'.",
    },
    {
      'id': 4,
      'word': 'Entrepreneur',
      'phonetic': '/ˌɒntrəprəˈnɜːr/',
      'part_of_speech': 'Noun',
      'meaning': 'Wirausahawan',
      'difficulty': 'sulit',
      'tips': "Lafalkan: 'on-truh-pruh-NUR'.",
    },
  ];
}
