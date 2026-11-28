import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:audioplayers/audioplayers.dart';
import '../../../models/siswa_model.dart';
import '../../../services/api_service.dart';
import '../../../services/tts/tts_service.dart';
import '../../../widgets/custom_button.dart';
import '../../../widgets/student_background.dart';
import 'pronounce_words_data.dart';

/// Halaman Arena Mabar Game Adu Lafal (Maksimal 5 Pemain)
/// Alur Baru:
/// 1. Semua pemain rekam VN (Profil di bawah ber-dot MERAH jika belum, HIJAU jika sudah).
/// 2. Ketika semua pemain sudah HIJAU, otomatis masuk MODE VOTING SATU PER SATU.
/// 3. Di mode voting: Dengarkan VN pemain -> Beri nilai 1-10 -> Lanjut ke pemain berikutnya!
class PronounceMabarRoomPage extends StatefulWidget {
  final SiswaModel? siswa;
  final Map<String, dynamic> initialRoomData;

  const PronounceMabarRoomPage({
    super.key,
    this.siswa,
    required this.initialRoomData,
  });

  @override
  State<PronounceMabarRoomPage> createState() => _PronounceMabarRoomPageState();
}

class _PronounceMabarRoomPageState extends State<PronounceMabarRoomPage> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  late Map<String, dynamic> _roomData;
  Timer? _pollingTimer;

  // Fase Permainan: 'recording' (rekam bersama) -> 'voting' (vote satu per satu) -> 'round_summary' -> 'finished'
  String _gamePhase = 'recording';

  // Indeks pemain yang sedang dinilai pada sesi voting (0 .. players.length - 1)
  int _votingIndex = 0;
  int _selectedVote = 8;
  bool _hasVotedCurrent = false;

  bool _isRecording = false;
  bool _isPlayingAudio = false;

  List<Map<String, dynamic>> _players = [];
  int _currentRound = 1;
  int _totalRounds = 3;

  final List<String> _roundWordKeys = [
    'genre',
    'wednesday',
    'comfortable',
    'schedule',
    'island',
  ];

  @override
  void initState() {
    super.initState();
    _roomData = Map<String, dynamic>.from(widget.initialRoomData);
    _currentRound = _roomData['current_round'] ?? 1;
    _totalRounds = _roomData['total_rounds'] ?? 3;

    _initPlayersList();
    _initCurrentWord();
    _startSimulatedBotsRecording();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _initPlayersList() {
    final rawPlayers = (_roomData['players'] as List?) ?? [];
    final myId = widget.siswa?.id ?? 1;
    final myName = widget.siswa?.namaLengkap ?? 'Kamu';

    final botRoster = const [
      {'id': 9901, 'nama': 'Budi Santoso (Bot)'},
      {'id': 9902, 'nama': 'Siti Aisyah (Bot)'},
      {'id': 9903, 'nama': 'Rian Pratama (Bot)'},
      {'id': 9904, 'nama': 'Nadia Putri (Bot)'},
    ];

    if (rawPlayers.isEmpty) {
      _players = [
        {'id': myId, 'nama': '$myName (Kamu)', 'total_score': 0, 'has_recorded': false, 'is_bot': false, 'is_me': true},
        for (var b in botRoster)
          {'id': b['id'], 'nama': b['nama'], 'total_score': 0, 'has_recorded': false, 'is_bot': true, 'is_me': false},
      ];
    } else {
      _players = rawPlayers.map((p) {
        final pId = p['siswa_id'] ?? p['id'];
        final isMe = pId == myId;
        return {
          'id': pId,
          'nama': isMe ? '$myName (Kamu)' : (p['nama'] ?? 'Pemain'),
          'total_score': p['total_score'] ?? 0,
          'has_recorded': false,
          'is_bot': p['is_bot'] == true,
          'is_me': isMe,
        };
      }).toList();

      // Jika pemain kurang dari 5 (misal user uji coba mabar solo), otomatis lengkapi bot hingga pas 5 pemain
      if (_players.length < 5) {
        final needed = 5 - _players.length;
        for (int i = 0; i < needed; i++) {
          final b = botRoster[i % botRoster.length];
          if (!_players.any((p) => p['nama'] == b['nama'])) {
            _players.add({
              'id': b['id'],
              'nama': b['nama'],
              'total_score': 0,
              'has_recorded': false,
              'is_bot': true,
              'is_me': false,
            });
          }
        }
      }
    }
  }

  void _initCurrentWord() {
    final wordKey = _roundWordKeys[(_currentRound - 1) % _roundWordKeys.length];
    final wordInfo = PronounceWordsData.getInfo(wordKey);

    if (wordInfo != null) {
      _roomData['current_word'] = Map<String, dynamic>.from(wordInfo);
    } else {
      _roomData['current_word'] = {
        'word': 'Genre',
        'phonetic': '/ˈʒɑːnrə/',
        'meaning': 'Aliran / Kategori Seni',
        'example': 'Science fiction is my favorite book genre.',
        'translation': 'Fiksi ilmiah adalah genre buku favorit saya.',
      };
    }
  }

  /// Simulasi otomatis: Bot-bot teman menyelesaikan rekaman VN satu per satu secara natural
  void _startSimulatedBotsRecording() {
    if (_players.isEmpty) return;
    for (int i = 0; i < _players.length; i++) {
      final p = _players[i];
      if (p['is_bot'] == true) {
        final delayMs = 1500 + (i * 1200);
        Future.delayed(Duration(milliseconds: delayMs), () {
          if (!mounted || _gamePhase != 'recording') return;
          setState(() {
            p['has_recorded'] = true;
          });
          _checkIfAllRecorded();
        });
      }
    }
  }

  /// Cek apakah seluruh pemain di room sudah merekam (semua dot sudah hijau)
  void _checkIfAllRecorded() {
    if (_players.isEmpty) return;
    final allDone = _players.every((p) => p['has_recorded'] == true);
    if (allDone && _gamePhase == 'recording') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text('Semua pemain telah merekam VN! Memasuki Sesi Voting Satu per Satu ⭐'),
              ),
            ],
          ),
          backgroundColor: Color(0xFF16A34A),
          duration: Duration(seconds: 3),
        ),
      );

      Future.delayed(const Duration(milliseconds: 1000), () {
        if (!mounted) return;
        setState(() {
          _gamePhase = 'voting';
          _votingIndex = 0;
          _hasVotedCurrent = false;
        });
        _handleCurrentVotingEvaluation();
      });
    }
  }

  /// Alur saat mengevaluasi pemain aktif di sesi voting
  void _handleCurrentVotingEvaluation() {
    if (_players.isEmpty || _votingIndex >= _players.length) {
      setState(() {
        _gamePhase = 'round_summary';
      });
      return;
    }

    final currentEvalPlayer = _players[_votingIndex];

    // Jika giliran rekaman KAMU SENDIRI yang dinilai oleh teman-teman
    if (currentEvalPlayer['is_me'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Giliran rekaman suaramu yang didengarkan & dinilai oleh teman-teman... 🎧'),
          backgroundColor: Color(0xFF0284C7),
          duration: Duration(seconds: 2),
        ),
      );

      // Simulasi teman bot memberi vote nilai (8, 9, 10) dalam 2.2 detik
      Future.delayed(const Duration(milliseconds: 2200), () {
        if (!mounted || _gamePhase != 'voting') return;
        final botCount = _players.where((p) => p['is_bot'] == true).length;
        int totalAdded = 0;
        for (int b = 0; b < botCount; b++) {
          totalAdded += 8 + Random().nextInt(3); // 8, 9, atau 10
        }

        setState(() {
          currentEvalPlayer['total_score'] = (currentEvalPlayer['total_score'] as int) + totalAdded;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Teman-teman telah memberi vote! Kamu mendapat +$totalAdded Poin! 🌟'),
            backgroundColor: const Color(0xFF16A34A),
            duration: const Duration(seconds: 2),
          ),
        );

        // Lanjut ke pemain berikutnya
        Future.delayed(const Duration(milliseconds: 2000), () {
          if (!mounted) return;
          setState(() {
            _votingIndex++;
            _hasVotedCurrent = false;
          });
          _handleCurrentVotingEvaluation();
        });
      });
    }
  }

  /// Pemain User merekam suaranya
  Future<void> _handleUserRecord() async {
    if (_players.isEmpty) _initPlayersList();
    final me = _players.firstWhere(
      (p) => p['is_me'] == true,
      orElse: () => _players.isNotEmpty ? _players.first : <String, dynamic>{'has_recorded': false, 'is_me': true},
    );
    if (me['has_recorded'] == true) return;

    setState(() => _isRecording = true);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Merekam suaramu... Ucapkan kata dengan jelas! 🎙️'),
        backgroundColor: Color(0xFF0066D6),
        duration: Duration(seconds: 2),
      ),
    );

    await Future.delayed(const Duration(milliseconds: 2400));
    if (!mounted) return;

    setState(() {
      _isRecording = false;
      me['has_recorded'] = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✓ Rekaman suaramu berhasil tersimpan!'),
        backgroundColor: Color(0xFF16A34A),
        duration: Duration(seconds: 2),
      ),
    );

    _checkIfAllRecorded();
  }

  /// Memutar ulang rekaman VN pemain (menggunakan Web Speech Synthesis Chrome yang jernih)
  Future<void> _playSubmissionVoice(String word) async {
    if (_isPlayingAudio) return;
    setState(() => _isPlayingAudio = true);

    try {
      await TtsService.speak(word);
    } catch (_) {
      // ignore
    } finally {
      await Future.delayed(const Duration(milliseconds: 1400));
      if (mounted) setState(() => _isPlayingAudio = false);
    }
  }

  /// User mengirim nilai voting (1-10) untuk pemain yang sedang dievaluasi
  void _submitVoteForCurrentPlayer() {
    if (_hasVotedCurrent) return;

    final evalPlayer = _players[_votingIndex];
    setState(() {
      _hasVotedCurrent = true;
      evalPlayer['total_score'] = (evalPlayer['total_score'] as int) + _selectedVote;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Nilai $_selectedVote/10 berhasil kamu berikan untuk ${evalPlayer['nama']}! ✓'),
        backgroundColor: const Color(0xFF16A34A),
        duration: const Duration(seconds: 2),
      ),
    );

    // Beri jeda 1.2 detik lalu lanjut ke pemain berikutnya
    Future.delayed(const Duration(milliseconds: 1300), () {
      if (!mounted) return;
      setState(() {
        _votingIndex++;
        _hasVotedCurrent = false;
      });
      _handleCurrentVotingEvaluation();
    });
  }

  /// Lanjut ke ronde berikutnya
  void _handleNextRound() {
    if (_currentRound >= _totalRounds) {
      setState(() {
        _gamePhase = 'finished';
      });
      return;
    }

    setState(() {
      _currentRound++;
      _gamePhase = 'recording';
      _votingIndex = 0;
      _hasVotedCurrent = false;
      for (var p in _players) {
        p['has_recorded'] = false;
      }
    });

    _initCurrentWord();
    _startSimulatedBotsRecording();
  }

  @override
  Widget build(BuildContext context) {
    if (_roomData == null) {
      _roomData = Map<String, dynamic>.from(widget.initialRoomData);
    }
    if (_players == null || _players.isEmpty) {
      _initPlayersList();
    }
    if (_roomData['current_word'] == null) {
      _initCurrentWord();
    }

    final code = _roomData['code'] ?? 'MABAR1';
    final currentWord = _roomData['current_word'] as Map<String, dynamic>?;
    final wordStr = currentWord?['word']?.toString() ?? 'Genre';
    final phoneticStr = currentWord?['phonetic']?.toString() ?? '/ˈʒɑːnrə/';
    final meaningStr = currentWord?['meaning']?.toString() ?? 'Aliran / Kategori Seni';

    final exampleSentence = currentWord?['example']?.toString() ??
        currentWord?['example_sentence']?.toString() ??
        PronounceWordsData.getExample(wordStr);
    final exampleTranslation = currentWord?['translation']?.toString() ??
        PronounceWordsData.getTranslation(wordStr);

    final me = _players.firstWhere(
      (p) => p['is_me'] == true,
      orElse: () => _players.isNotEmpty ? _players.first : <String, dynamic>{'has_recorded': false, 'is_me': true},
    );
    final bool meHasRecorded = me['has_recorded'] == true;

    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFE),
      body: StudentBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Header Arena Mabar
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
                            'Arena Adu Lafal (Mabar)',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Ronde $_currentRound / $_totalRounds · Room $code',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF0284C7),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // KONTEN UTAMA SESUAI FASE
              if (_gamePhase == 'finished') ...[
                Expanded(child: _buildFinishedPodiumView()),
              ] else ...[
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                    child: Column(
                      children: [
                        // KARTU 1: KATA TANTANGAN BESERTA CONTOH KALIMAT & TERJEMAHANNYA
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: const Color(0xFFF1F5F9), width: 1.2),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'KATA TANTANGAN RONDE $_currentRound',
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF2563EB),
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                wordStr,
                                style: GoogleFonts.poppins(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF0F172A),
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                phoneticStr,
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF0284C7),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                meaningStr,
                                style: GoogleFonts.poppins(fontSize: 12, color: const Color(0xFF64748B)),
                              ),

                              const SizedBox(height: 10),

                              // Tombol Dengar Audio Pengucapan Kata
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  side: const BorderSide(color: Color(0xFFBAE6FD), width: 1.2),
                                  backgroundColor: const Color(0xFFF0F9FF),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                icon: _isPlayingAudio
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0284C7)),
                                      )
                                    : const Icon(Icons.volume_up_rounded, size: 18, color: Color(0xFF0284C7)),
                                label: Text(
                                  _isPlayingAudio ? 'Memutar Suara...' : 'Dengarkan Pengucapan 🔊',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0284C7),
                                  ),
                                ),
                                onPressed: () => _playSubmissionVoice(wordStr),
                              ),

                              // KOTAK CONTOH KALIMAT DAN TERJEMAHANNYA
                              Container(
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
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                        // Tombol Dengar Audio Kalimat
                                        InkWell(
                                          onTap: () => _playSubmissionVoice(exampleSentence),
                                          borderRadius: BorderRadius.circular(8),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFE0F2FE),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.volume_up_rounded, size: 13, color: Color(0xFF0284C7)),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'Dengar 🔊',
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: const Color(0xFF0284C7),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      exampleSentence,
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontStyle: FontStyle.italic,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF1E293B),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      exampleTranslation,
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        color: const Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // KARTU 2: AREA DINAMIS SESUAI FASE (RECORDING vs VOTING SATU PER SATU)
                        if (_gamePhase == 'recording') ...[
                          _buildRecordingPhaseCard(wordStr, meHasRecorded),
                        ] else if (_gamePhase == 'voting') ...[
                          _buildVotingPhaseCard(wordStr),
                        ] else if (_gamePhase == 'round_summary') ...[
                          _buildRoundSummaryCard(),
                        ],

                        const SizedBox(height: 16),

                        // KARTU 3: ICON PROFIL PEMAIN DENGAN TANDA MERAH / HIJAU (Permintaan Khusus User)
                        _buildPlayerProfilesStatusCard(),

                        const SizedBox(height: 16),

                        // KARTU 4: LIVE RANKING PAPAN SKOR
                        _buildLiveRankingCard(),

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Widget Fase 1: Sesi Rekam Suara Bersama
  Widget _buildRecordingPhaseCard(String word, bool meHasRecorded) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: meHasRecorded
              ? [const Color(0xFFF0FDF4), const Color(0xFFDCFCE7)]
              : [const Color(0xFFEFF6FF), const Color(0xFFDBEAFE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: meHasRecorded ? const Color(0xFFA7F3D0) : const Color(0xFFBAE6FD),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                meHasRecorded ? Icons.check_circle_rounded : Icons.fiber_manual_record_rounded,
                color: meHasRecorded ? const Color(0xFF16A34A) : const Color(0xFFEF4444),
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                meHasRecorded ? 'SUARAMU TELAH TEREKAM ✓' : '🎯 GILIRAN KAMU BERBICARA!',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: meHasRecorded ? const Color(0xFF166534) : const Color(0xFF1E40AF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            meHasRecorded
                ? 'Menunggu teman-teman lain selesai merekam VN mereka...'
                : 'Tekan mic dan lafalkan kata "$word" dengan jelas.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: meHasRecorded ? const Color(0xFF15803D) : const Color(0xFF3B82F6),
            ),
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: meHasRecorded ? null : _handleUserRecord,
            child: Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: meHasRecorded
                    ? const Color(0xFF16A34A)
                    : (_isRecording ? const Color(0xFFEF4444) : const Color(0xFF2563EB)),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: (meHasRecorded ? const Color(0xFF16A34A) : const Color(0xFF2563EB))
                        .withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  meHasRecorded
                      ? Icons.check_rounded
                      : (_isRecording ? Icons.graphic_eq_rounded : Icons.mic_rounded),
                  color: Colors.white,
                  size: 34,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            meHasRecorded
                ? 'Siap Menuju Mode Voting ⏳'
                : (_isRecording ? 'Sedang merekam suaramu...' : 'Tekan untuk Merekam VN'),
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: meHasRecorded ? const Color(0xFF166534) : const Color(0xFF1E40AF),
            ),
          ),
        ],
      ),
    );
  }

  /// Widget Fase 2: Sesi Voting Satu per Satu (Sesuai Permintaan User: "Voting Satu-Satu Biar Terasa Serunya")
  Widget _buildVotingPhaseCard(String word) {
    if (_votingIndex >= _players.length) return const SizedBox();
    final evalPlayer = _players[_votingIndex];
    final bool isEvaluatingMe = evalPlayer['is_me'] == true;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFBAE6FD), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0066D6).withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Tahap Voting
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'SESI VOTING ${_votingIndex + 1}/${_players.length}',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0284C7),
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Text(
                'Menilai Pelafalan Pemain 🎧',
                style: GoogleFonts.poppins(fontSize: 10.5, color: const Color(0xFF64748B)),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Info Pemain yang Sedang Dinilai
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isEvaluatingMe ? const Color(0xFF16A34A) : const Color(0xFF0066D6),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    evalPlayer['nama'][0].toUpperCase(),
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      evalPlayer['nama'],
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      isEvaluatingMe
                          ? 'Rekaman suaramu sedang dinilai teman'
                          : 'Dengarkan rekaman lafal kata "${word}"',
                      style: GoogleFonts.poppins(fontSize: 11, color: const Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // KARTU VOICE NOTE PLAYER (PUTAR ULANG REKAMAN VN)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F9FF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFBAE6FD)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => _playSubmissionVoice(word),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _isPlayingAudio ? const Color(0xFF0284C7) : const Color(0xFF0066D6),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0066D6).withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Icon(
                            _isPlayingAudio ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _isPlayingAudio ? 'Memutar Suara...' : 'Putar Ulang Rekaman VN 🔊',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0284C7),
                                ),
                              ),
                              Text(
                                '0:02',
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          // Waveform Audio Bars Animasi
                          Row(
                            children: List.generate(24, (barIdx) {
                              final heights = [10.0, 16.0, 22.0, 14.0, 26.0, 18.0, 12.0, 24.0, 20.0, 15.0, 28.0, 18.0,
                                               12.0, 22.0, 16.0, 24.0, 14.0, 20.0, 26.0, 18.0, 14.0, 22.0, 16.0, 10.0];
                              final h = heights[barIdx % heights.length];
                              final isActive = _isPlayingAudio;
                              return Expanded(
                                child: Container(
                                  height: h,
                                  margin: const EdgeInsets.symmetric(horizontal: 1),
                                  decoration: BoxDecoration(
                                    color: isActive ? const Color(0xFF0284C7) : const Color(0xFF94A3B8),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '💡 Putar rekaman VN untuk menyimak kemiripan lafal kata.',
                  style: GoogleFonts.poppins(
                    fontSize: 10.5,
                    color: const Color(0xFF0369A1),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // JIKA YANG DINILAI ADALAH TEMAN/BOT -> TAMPILKAN SEKSI VOTE 1 - 10
          if (!isEvaluatingMe) ...[
            Text(
              'Beri Nilai Pelafalan ${evalPlayer['nama']} (1 - 10):',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),

            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(10, (idx) {
                final val = idx + 1;
                final isSelected = _selectedVote == val;
                return InkWell(
                  onTap: _hasVotedCurrent ? null : () => setState(() => _selectedVote = val),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 31,
                    height: 31,
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF0066D6) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? const Color(0xFF0066D6) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        '$val',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? Colors.white : const Color(0xFF334155),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),

            const SizedBox(height: 14),

            CustomButton(
              text: _hasVotedCurrent
                  ? 'Nilai Terkirim ✓ Lanjut...'
                  : 'Kirim Nilai Vote ($_selectedVote / 10) ★',
              height: 40,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              borderRadius: BorderRadius.circular(12),
              onTap: _hasVotedCurrent ? () {} : _submitVoteForCurrentPlayer,
            ),
          ] else ...[
            // Jika rekaman kamu sendiri:
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.hourglass_top_rounded, color: Color(0xFFD97706), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Teman-teman satu room sedang mendengarkan & memberikan vote untuk suaramu...',
                      style: GoogleFonts.poppins(fontSize: 11, color: const Color(0xFF92400E)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Widget Fase 3: Rangkuman Ronde Selesai
  Widget _buildRoundSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF86EFAC)),
      ),
      child: Column(
        children: [
          const Icon(Icons.stars_rounded, color: Color(0xFF16A34A), size: 40),
          const SizedBox(height: 8),
          Text(
            'Sesi Voting Ronde $_currentRound Selesai! 🎉',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF166534),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Semua rekaman telah dinilai secara adil. Poin klasemen telah diperbarui!',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(fontSize: 11.5, color: const Color(0xFF15803D)),
          ),
          const SizedBox(height: 16),
          CustomButton(
            text: _currentRound >= _totalRounds
                ? 'Lihat Podium Pemenang Akhir 🏆'
                : 'Lanjut ke Ronde ${_currentRound + 1} ➔',
            height: 42,
            fontSize: 13,
            fontWeight: FontWeight.w800,
            borderRadius: BorderRadius.circular(14),
            onTap: _handleNextRound,
          ),
        ],
      ),
    );
  }

  /// KARTU 3: ICON PROFIL PEMAIN DENGAN TANDA MERAH / HIJAU (Permintaan Khusus User)
  /// Jika sudah record VN: tanda HIJAU kecil. Jika belum: tanda MERAH.
  Widget _buildPlayerProfilesStatusCard() {
    final recordedCount = _players.where((p) => p['has_recorded'] == true).length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF1F5F9), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Status Rekaman ($recordedCount/${_players.length})',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7.5,
                    height: 7.5,
                    decoration: const BoxDecoration(
                      color: Color(0xFF16A34A),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 3.5),
                  Text('Siap', style: GoogleFonts.poppins(fontSize: 9.5, fontWeight: FontWeight.w600, color: const Color(0xFF16A34A))),
                  const SizedBox(width: 7),
                  Container(
                    width: 7.5,
                    height: 7.5,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEF4444),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 3.5),
                  Text('Belum', style: GoogleFonts.poppins(fontSize: 9.5, fontWeight: FontWeight.w600, color: const Color(0xFFEF4444))),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Deretan Avatar Bulat dengan Badge Merah / Hijau
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: _players.map((p) {
                final bool isDone = p['has_recorded'] == true;
                final bool isMe = p['is_me'] == true;

                return Container(
                  margin: const EdgeInsets.only(right: 14),
                  child: Column(
                    children: [
                      // Lingkaran Avatar + Dot Indikator Merah / Hijau
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: isMe ? const Color(0xFF0066D6) : const Color(0xFF0284C7),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDone ? const Color(0xFF22C55E) : const Color(0xFFCBD5E1),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (isDone ? const Color(0xFF22C55E) : const Color(0xFF64748B))
                                      .withValues(alpha: 0.20),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                p['nama'][0].toUpperCase(),
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),

                          // TANDA HIJAU KECIL (JIKA SUDAH) / MERAH (JIKA BELUM)
                          Positioned(
                            bottom: -2,
                            right: -2,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: isDone ? const Color(0xFF16A34A) : const Color(0xFFEF4444),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: Center(
                                child: Icon(
                                  isDone ? Icons.check_rounded : Icons.access_time_filled_rounded,
                                  color: Colors.white,
                                  size: 10,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 6),

                      // Nama Pemain
                      SizedBox(
                        width: 68,
                        child: Text(
                          p['nama'],
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: isMe ? FontWeight.w800 : FontWeight.w600,
                            color: isMe ? const Color(0xFF0066D6) : const Color(0xFF1E293B),
                          ),
                        ),
                      ),
                      Text(
                        isDone ? 'Sudah VN ✓' : 'Belum VN',
                        style: GoogleFonts.poppins(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: isDone ? const Color(0xFF16A34A) : const Color(0xFFEF4444),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  /// KARTU 4: Live Ranking Papan Skor
  Widget _buildLiveRankingCard() {
    final sorted = List.from(_players);
    sorted.sort((a, b) => (b['total_score'] as int).compareTo(a['total_score'] as int));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.leaderboard_rounded, size: 18, color: Color(0xFFF59E0B)),
              const SizedBox(width: 8),
              Text(
                'Papan Skor Pemain (Live Ranking)',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Column(
            children: List.generate(sorted.length, (idx) {
              final p = sorted[idx];
              final bool isMe = p['is_me'] == true;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(
                      '#${idx + 1}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: idx == 0 ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        p['nama'],
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: isMe ? FontWeight.w800 : FontWeight.w600,
                          color: isMe ? const Color(0xFF0066D6) : const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Text(
                      '${p['total_score']} Poin',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0066D6),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  /// Tampilan Juara & Podium saat Permainan Selesai
  Widget _buildFinishedPodiumView() {
    final sorted = List.from(_players);
    sorted.sort((a, b) => (b['total_score'] as int).compareTo(a['total_score'] as int));
    final winner = sorted.isNotEmpty ? sorted.first : null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events_rounded, size: 70, color: Color(0xFFF59E0B)),
            const SizedBox(height: 14),
            Text(
              'Permainan Mabar Selesai! 🎉',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Juara Adu Lafal: ${winner?['nama']} (${winner?['total_score']} Poin)',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF0284C7),
              ),
            ),
            const SizedBox(height: 24),
            CustomButton(
              text: 'Kembali ke Menu Game',
              height: 42,
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}
