import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/siswa_model.dart';
import '../../../services/api_service.dart';
import '../../../widgets/custom_button.dart';
import '../../../widgets/student_background.dart';
import 'pronounce_mabar_room_page.dart';

/// Halaman Lobi Mabar Game Adu Lafal (Maksimal 5 Pemain)
class PronounceMabarLobbyPage extends StatefulWidget {
  final SiswaModel? siswa;

  const PronounceMabarLobbyPage({super.key, this.siswa});

  @override
  State<PronounceMabarLobbyPage> createState() => _PronounceMabarLobbyPageState();
}

class _PronounceMabarLobbyPageState extends State<PronounceMabarLobbyPage> {
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();

  bool _isInRoom = false;
  Map<String, dynamic>? _roomData;
  Timer? _pollingTimer;
  bool _isLoading = false;
  bool _botAssistanceEnabled = false;

  final List<Map<String, dynamic>> _botRoster = const [
    {'name': 'Budi Santoso (Bot)', 'id': 9901},
    {'name': 'Siti Aisyah (Bot)', 'id': 9902},
    {'name': 'Rian Pratama (Bot)', 'id': 9903},
    {'name': 'Nadia Putri (Bot)', 'id': 9904},
  ];

  /// Gabungkan bot ke daftar pemain room agar selalu berjumlah 5 pemain
  /// dan otomatis menyesuaikan jika ada pemain riil yang bergabung
  List<Map<String, dynamic>> _mergeBotsWithPlayers(List rawPlayers) {
    // Ambil hanya pemain riil (bukan bot)
    final realPlayers = rawPlayers
        .where((p) => p['is_bot'] != true)
        .map((p) => Map<String, dynamic>.from(p as Map))
        .toList();

    if (!_botAssistanceEnabled) {
      return realPlayers;
    }

    // Bot menyesuaikan sisa slot kosong hingga maksimal 5 pemain
    final neededBots = 5 - realPlayers.length;
    final merged = List<Map<String, dynamic>>.from(realPlayers);

    for (int i = 0; i < neededBots; i++) {
      final bot = _botRoster[i % _botRoster.length];
      merged.add({
        'id': bot['id'],
        'siswa_id': bot['id'],
        'nama': bot['name'],
        'is_host': false,
        'is_ready': true,
        'is_bot': true,
        'total_score': 0,
      });
    }

    return merged;
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _codeController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  /// Memulai polling realtime status room setiap 2.5 detik
  void _startPolling(String code) {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(milliseconds: 2500), (_) async {
      final res = await ApiService.getPronounceRoom(code);
      if (!mounted) return;

      if (res['success'] == true && res['data'] != null) {
        final data = Map<String, dynamic>.from(res['data'] as Map);
        final backendPlayers = List.from(data['players'] ?? []);
        data['players'] = _mergeBotsWithPlayers(backendPlayers);
        setState(() => _roomData = data);

        // Jika host sudah memulai permainan, langsung pindah ke arena mabar
        if (data['status'] == 'playing') {
          _pollingTimer?.cancel();
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => PronounceMabarRoomPage(
                siswa: widget.siswa,
                initialRoomData: data,
              ),
            ),
          );
        }
      }
    });
  }

  /// Membuat room baru sebagai Host
  Future<void> _handleCreateRoom() async {
    final hostId = widget.siswa?.id ?? 1;
    final title = _titleController.text.trim().isNotEmpty
        ? _titleController.text.trim()
        : 'Room Adu Lafal ${widget.siswa?.namaLengkap ?? "Siswa"}';

    setState(() => _isLoading = true);
    final res = await ApiService.createPronounceRoom(hostId: hostId, title: title);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res['success'] == true && res['data'] != null) {
      final data = res['data'] as Map<String, dynamic>;
      setState(() {
        _isInRoom = true;
        _roomData = data;
      });
      _startPolling(data['code']);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message'] ?? 'Gagal membuat room.')),
      );
    }
  }

  /// Bergabung ke room yang sudah ada via kode 6 digit
  Future<void> _handleJoinRoom() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan kode room 6 digit!')),
      );
      return;
    }

    final siswaId = widget.siswa?.id ?? 1;
    setState(() => _isLoading = true);
    final res = await ApiService.joinPronounceRoom(code: code, siswaId: siswaId);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res['success'] == true && res['data'] != null) {
      final data = res['data'] as Map<String, dynamic>;
      setState(() {
        _isInRoom = true;
        _roomData = data;
      });
      _startPolling(data['code']);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message'] ?? 'Gagal bergabung ke room.')),
      );
    }
  }

  /// Toggle status siap
  Future<void> _handleToggleReady() async {
    if (_roomData == null) return;
    final code = _roomData!['code'];
    final siswaId = widget.siswa?.id ?? 1;
    final res = await ApiService.togglePronounceReady(code: code, siswaId: siswaId);
    if (res['success'] == true && res['data'] != null) {
      setState(() => _roomData = res['data'] as Map<String, dynamic>);
    }
  }

  /// Tambahkan atau hapus bot simulasi agar pengguna bisa test mabar sendirian tanpa teman
  void _handleToggleBotFriends() {
    if (_roomData == null) return;
    setState(() {
      _botAssistanceEnabled = !_botAssistanceEnabled;
      final rawPlayers = List.from(_roomData!['players'] ?? []);
      _roomData!['players'] = _mergeBotsWithPlayers(rawPlayers);
    });

    if (_botAssistanceEnabled) {
      final totalP = (_roomData!['players'] as List).length;
      final botCount = (_roomData!['players'] as List).where((p) => p['is_bot'] == true).length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$botCount Teman Bot berhasil mengisi slot kosong (Penuh $totalP/5)! Bot otomatis menyesuaikan bila teman asli bergabung.'),
          backgroundColor: const Color(0xFF0284C7),
          duration: const Duration(seconds: 3),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Teman bot dihapus. Menunggu teman asli bergabung ke room.'),
          backgroundColor: Color(0xFF64748B),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  /// Host memulai permainan
  Future<void> _handleStartGame() async {
    if (_roomData == null) return;
    final code = _roomData!['code'];
    final hostId = widget.siswa?.id ?? 1;
    final currentBots = (_roomData?['players'] as List? ?? []).where((p) => p['is_bot'] == true).toList();

    setState(() => _isLoading = true);
    final res = await ApiService.startPronounceGame(code: code, hostId: hostId);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res['success'] == true && res['data'] != null) {
      _pollingTimer?.cancel();
      final roomData = Map<String, dynamic>.from(res['data'] as Map);
      if (currentBots.isNotEmpty) {
        final List roomPlayers = List.from(roomData['players'] ?? []);
        for (var b in currentBots) {
          if (!roomPlayers.any((p) => p['nama'] == b['nama'])) {
            roomPlayers.add(b);
          }
        }
        roomData['players'] = roomPlayers;
        roomData['is_simulation'] = true;
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PronounceMabarRoomPage(
            siswa: widget.siswa,
            initialRoomData: roomData,
          ),
        ),
      );
    } else {
      // Jika server butuh respon atau ada issue koneksi, buka arena mabar langsung dengan data room yang ada
      if (currentBots.isNotEmpty || _roomData != null) {
        _pollingTimer?.cancel();
        final localRoom = Map<String, dynamic>.from(_roomData!);
        localRoom['status'] = 'playing';
        localRoom['current_round'] = 1;
        localRoom['total_rounds'] = 3;
        localRoom['current_turn_siswa_id'] = widget.siswa?.id ?? 1;
        localRoom['current_turn_nama'] = widget.siswa?.namaLengkap ?? 'Kamu';
        localRoom['current_word'] = {
          'id': 1,
          'word': 'Wednesday',
          'phonetic': '/ˈwɛnzdeɪ/',
          'meaning': 'Hari Rabu',
          'example': 'We have an English quiz every Wednesday.',
          'translation': 'Kami mengadakan kuis bahasa Inggris setiap hari Rabu.',
        };
        localRoom['is_simulation'] = true;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => PronounceMabarRoomPage(
              siswa: widget.siswa,
              initialRoomData: localRoom,
            ),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message'] ?? 'Gagal memulai permainan.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
                      onTap: () {
                        _pollingTimer?.cancel();
                        Navigator.pop(context);
                      },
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
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isInRoom ? 'Ruang Tunggu Mabar' : 'Lobi Mabar Adu Lafal',
                            style: GoogleFonts.poppins(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            _isInRoom
                                ? '${_roomData?['title'] ?? 'Room 5 Player'}'
                                : 'Maksimal 5 pemain dalam 1 room',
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

              Expanded(
                child: _isInRoom ? _buildRoomWaitingView() : _buildLobbySelectionView(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// TAMPILAN 1: Pilihan Buat Room atau Masuk Kode
  Widget _buildLobbySelectionView() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        children: [
          // KARTU 1: GABUNG DENGAN KODE ROOM
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.vpn_key_rounded, color: Color(0xFF2563EB), size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Punya Kode Room?',
                            style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Masukkan kode 6 digit dari temanmu',
                            style: GoogleFonts.poppins(fontSize: 11, color: const Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _codeController,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 6,
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 6,
                    color: const Color(0xFF0F172A),
                  ),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'CONTOH: VZUBVQ',
                    hintStyle: GoogleFonts.poppins(
                      fontSize: 13,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF94A3B8),
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                CustomButton(
                  text: _isLoading ? 'Memeriksa...' : 'Gabung Room Sekarang ➔',
                  height: 42,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  borderRadius: BorderRadius.circular(14),
                  onTap: _isLoading ? () {} : _handleJoinRoom,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // PEMBATAS "ATAU"
          Row(
            children: [
              const Expanded(child: Divider(color: Color(0xFFE2E8F0))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  'ATAU',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ),
              const Expanded(child: Divider(color: Color(0xFFE2E8F0))),
            ],
          ),

          const SizedBox(height: 20),

          // KARTU 2: BUAT ROOM SENDIRI SEBAGAI HOST
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.add_home_rounded, color: Color(0xFF16A34A), size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Buat Room Baru',
                            style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Jadilah Host dan undang hingga 4 temanmu',
                            style: GoogleFonts.poppins(fontSize: 11, color: const Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    hintText: 'Nama Room (Opsional)',
                    hintStyle: GoogleFonts.poppins(fontSize: 12, color: const Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                CustomButton(
                  text: _isLoading ? 'Membuat Room...' : 'Buat Room (Maks. 5 Pemain) 👑',
                  height: 42,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  borderRadius: BorderRadius.circular(14),
                  onTap: _isLoading ? () {} : _handleCreateRoom,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// TAMPILAN 2: Ruang Tunggu Pemain (Slot 1–5)
  Widget _buildRoomWaitingView() {
    final code = _roomData?['code'] ?? '------';
    final List players = (_roomData?['players'] as List?) ?? [];
    final hostId = _roomData?['host_id'];
    final myId = widget.siswa?.id ?? 1;
    final isHost = hostId == myId;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        children: [
          // Banner Kode Room Besar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0066D6), Color(0xFF0284C7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0066D6).withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  'KODE ROOM MABAR',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.85),
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      code,
                      style: GoogleFonts.poppins(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 6,
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      icon: const Icon(Icons.copy_rounded, color: Colors.white, size: 22),
                      tooltip: 'Salin Kode',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: code));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Kode room disalin ke clipboard!')),
                        );
                      },
                    ),
                  ],
                ),
                Text(
                  'Bagikan kode ini ke maksimal 4 teman sekelasmu',
                  style: GoogleFonts.poppins(fontSize: 10.5, color: Colors.white.withValues(alpha: 0.90)),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Judul Daftar Pemain
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pemain Tergabung (${players.length}/5)',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
              Text(
                'Otomatis Diperbarui 🔄',
                style: GoogleFonts.poppins(fontSize: 10, color: const Color(0xFF64748B)),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Daftar 5 Slot Pemain
          Column(
            children: List.generate(5, (index) {
              final isOccupied = index < players.length;
              final player = isOccupied ? players[index] : null;

              if (isOccupied && player != null) {
                final bool isPlayerHost = player['is_host'] == true;
                final bool isReady = player['is_ready'] == true;

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isPlayerHost ? const Color(0xFFBAE6FD) : const Color(0xFFF1F5F9),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isPlayerHost ? const Color(0xFF0284C7) : const Color(0xFF64748B),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${player['nama'] ?? 'P'}'[0].toUpperCase(),
                            style: GoogleFonts.poppins(
                              fontSize: 16,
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
                            Row(
                              children: [
                                Text(
                                  player['nama'] ?? 'Pemain',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                                if (isPlayerHost) ...[
                                  const SizedBox(width: 6),
                                  const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 16),
                                ],
                              ],
                            ),
                            Text(
                              isPlayerHost ? 'Host Pembuat Room' : (isReady ? 'Sudah Siap' : 'Menunggu Siap'),
                              style: GoogleFonts.poppins(
                                fontSize: 10.5,
                                color: isReady ? const Color(0xFF16A34A) : const Color(0xFF94A3B8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isReady ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          isReady ? 'SIAP ✓' : 'STANDBY',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isReady ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              // Slot Kosong (Menunggu Player)
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0), style: BorderStyle.solid),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE2E8F0),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(Icons.person_add_rounded, size: 18, color: Color(0xFF94A3B8)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Slot ${index + 1} Kosong (Menunggu Pemain)',
                      style: GoogleFonts.poppins(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              );
            }),
          ),

          const SizedBox(height: 18),

          // Tombol Aksi di Bawah (Mulai Game untuk Host / Siap untuk Anggota)
          if (isHost) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  side: BorderSide(
                    color: _botAssistanceEnabled ? const Color(0xFFFED7AA) : const Color(0xFFBAE6FD),
                    width: 1.2,
                  ),
                  backgroundColor: _botAssistanceEnabled ? const Color(0xFFFFF7ED) : const Color(0xFFF0F9FF),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: Icon(
                  _botAssistanceEnabled ? Icons.person_remove_rounded : Icons.smart_toy_rounded,
                  color: _botAssistanceEnabled ? const Color(0xFFEA580C) : const Color(0xFF0284C7),
                  size: 18,
                ),
                label: Text(
                  _botAssistanceEnabled
                      ? 'Hapus Teman Bot (Tunggu Pemain Asli) ✕'
                      : 'Tambah Teman Bot (Penuhi 5 Pemain) 🤖',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _botAssistanceEnabled ? const Color(0xFFEA580C) : const Color(0xFF0284C7),
                  ),
                ),
                onPressed: _handleToggleBotFriends,
              ),
            ),
            const SizedBox(height: 10),
            CustomButton(
              text: _isLoading ? 'Memulai...' : 'Mulai Permainan Mabar 🚀',
              height: 44,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              borderRadius: BorderRadius.circular(14),
              onTap: _isLoading ? () {} : _handleStartGame,
            ),
          ] else ...[
            CustomButton(
              text: 'Ubah Status Siap ⚡',
              height: 44,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              borderRadius: BorderRadius.circular(14),
              onTap: _handleToggleReady,
            ),
          ],
        ],
      ),
    );
  }
}
