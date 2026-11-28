import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../widgets/custom_button.dart';

/// Modal Petunjuk / Cara Bermain Susun Kalimat (Sentence Builder)
/// Tampilan cerah, terstruktur rapi, ramah pengguna, dan nyaman dipandang (gaya Gambar 2).
void showSentenceHowToPlay(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return Container(
        height: MediaQuery.of(ctx).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          children: [
            // Drag Handle
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 16),

            // Header Modal
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF7C3AED).withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text('🧩', style: TextStyle(fontSize: 26)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Cara Bermain Susun Kalimat',
                            style: GoogleFonts.poppins(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEDE9FE),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '5 Soal / Sesi',
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF7C3AED),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'Asah tata bahasa Inggris & susun kata jadi kalimat utuh!',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),
            const Divider(color: Color(0xFFF1F5F9), height: 1),
            const SizedBox(height: 12),

            // Konten Panduan Langkah demi Langkah (Sesuai Gaya Gambar 2)
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                children: [
                  _buildGuideCard(
                    step: '1',
                    emoji: '📖',
                    title: 'Pahami Arti & Kategori Kalimat',
                    desc: 'Baca arti kalimat dalam bahasa Indonesia serta perhatikan petunjuk grammar/tenses di kartu atas sebagai panduan susunan kata.',
                    bgColor: const Color(0xFFF5F3FF),
                    borderColor: const Color(0xFFDDD6FE),
                    accentColor: const Color(0xFF7C3AED),
                  ),
                  const SizedBox(height: 12),
                  _buildGuideCard(
                    step: '2',
                    emoji: '🔊',
                    title: 'Dengarkan Bantuan Audio Bule',
                    desc: 'Butuh bantuan? Tekan tombol speaker 🔊 untuk mendengarkan pelafalan kalimat bahasa Inggris secara lengkap.',
                    bgColor: const Color(0xFFF0F9FF),
                    borderColor: const Color(0xFFBAE6FD),
                    accentColor: const Color(0xFF0284C7),
                  ),
                  const SizedBox(height: 12),
                  _buildGuideCard(
                    step: '3',
                    emoji: '👆',
                    title: 'Ketuk Kata untuk Menyusun',
                    desc: 'Ketuk keping kata di wadah bawah untuk memasukkannya ke garis kalimat. Jika salah urutan, ketuk kata di atas untuk membatalkannya.',
                    bgColor: const Color(0xFFFEFCE8),
                    borderColor: const Color(0xFFFDE047),
                    accentColor: const Color(0xFFD97706),
                  ),
                  const SizedBox(height: 12),
                  _buildGuideCard(
                    step: '4',
                    emoji: '⏱️',
                    title: 'Selesaikan 5 Soal dalam 100 Detik',
                    desc: 'Kamu memiliki waktu 100 detik untuk menuntaskan 5 soal. Semakin cepat kamu selesai, semakin banyak bonus sisa waktu yang kamu dapatkan!',
                    bgColor: const Color(0xFFECFDF5),
                    borderColor: const Color(0xFFA7F3D0),
                    accentColor: const Color(0xFF059669),
                  ),
                  const SizedBox(height: 12),
                  _buildGuideCard(
                    step: '5',
                    emoji: '🪙',
                    title: 'Raih Uang Koin & Soal Unik Tiap Akun',
                    desc: 'Tiap soal hanya muncul 1 kali per akunmu (tidak berulang). Dapatkan hadiah hingga 40 Koin reward yang langsung masuk ke saldo akunmu!',
                    bgColor: const Color(0xFFFFF7ED),
                    borderColor: const Color(0xFFFED7AA),
                    accentColor: const Color(0xFFEA580C),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),

            // Tombol Tutup
            CustomButton(
              text: 'Mengerti, Siap Susun Kalimat! 🧩',
              icon: Icons.check_circle_rounded,
              gradientColors: const [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      );
    },
  );
}

Widget _buildGuideCard({
  required String step,
  required String emoji,
  required String title,
  required String desc,
  required Color bgColor,
  required Color borderColor,
  required Color accentColor,
}) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: bgColor,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: borderColor, width: 1.2),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Badge Nomor & Emoji
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: accentColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: 0.3),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Text(
              step,
              style: GoogleFonts.poppins(
                fontSize: 15,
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
                  Text(emoji, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                desc,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  height: 1.45,
                  color: const Color(0xFF475569),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
