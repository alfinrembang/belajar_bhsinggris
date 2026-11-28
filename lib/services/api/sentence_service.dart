import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_client.dart';

/// Service untuk menangani Game Susun Kalimat (Sentence Builder) - Sesi Casual 5 Soal & Level
class SentenceService {
  /// 1. Ambil 5 Soal Baru untuk 1 Sesi (1 Soal Keluar Sekali per Akun Siswa)
  static Future<Map<String, dynamic>> getSessionSoals({
    int? siswaId,
    String? difficulty,
    int limit = 5,
  }) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        final queryParams = <String, String>{};
        if (siswaId != null) queryParams['siswa_id'] = siswaId.toString();
        if (difficulty != null && difficulty.isNotEmpty && difficulty.toLowerCase() != 'campuran') {
          queryParams['difficulty'] = difficulty.toLowerCase();
        }
        queryParams['limit'] = limit.toString();

        final uri = Uri.parse('$baseUrl/sentence/session-soals').replace(
          queryParameters: queryParams,
        );
        return http.get(uri, headers: {'Accept': 'application/json'});
      });

      final Map<String, dynamic> body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['status'] == 'success') {
        return {
          'success': true,
          'total': body['total'] ?? 0,
          'all_completed': body['all_completed'] == true,
          'remaining_unanswered': body['remaining_unanswered'] ?? 0,
          'data': body['data'] ?? [],
        };
      }

      return {
        'success': false,
        'message': body['message'] ?? 'Gagal memuat soal susun kalimat.',
        'data': [],
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal mengambil data soal: $e',
        'data': [],
      };
    }
  }

  /// 2. Simpan Hasil 1 Sesi Bermain (5 Soal) & Perolehan Koin
  static Future<Map<String, dynamic>> submitSession({
    required int siswaId,
    required int score,
    required int coinsEarned,
    required int correctCount,
    int? secondsUsed,
    required List<Map<String, dynamic>> answeredSoals,
    String difficulty = 'campuran',
  }) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        return http.post(
          Uri.parse('$baseUrl/sentence/submit-session'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'siswa_id': siswaId,
            'score': score,
            'coins_earned': coinsEarned,
            'correct_count': correctCount,
            'seconds_used': secondsUsed ?? 0,
            'answered_soals': answeredSoals,
            'difficulty': difficulty,
          }),
        );
      });

      final Map<String, dynamic> body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['status'] == 'success') {
        return {
          'success': true,
          'data': body['data'],
        };
      }

      return {
        'success': false,
        'message': body['message'] ?? 'Gagal menyimpan hasil permainan.',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal mengirim hasil permainan: $e',
      };
    }
  }

  /// 3. Ambil Statistik Permainan Siswa
  static Future<Map<String, dynamic>> getStats({required int siswaId}) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        final uri = Uri.parse('$baseUrl/sentence/stats?siswa_id=$siswaId');
        return http.get(uri, headers: {'Accept': 'application/json'});
      });

      final Map<String, dynamic> body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['status'] == 'success') {
        return {
          'success': true,
          'data': body['data'],
        };
      }

      return {
        'success': false,
        'message': body['message'] ?? 'Gagal mengambil statistik.',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal mengambil statistik: $e',
      };
    }
  }

  /// 4. Reset Riwayat Soal Siswa
  static Future<Map<String, dynamic>> resetHistory({required int siswaId}) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        return http.post(
          Uri.parse('$baseUrl/sentence/reset-history'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'siswa_id': siswaId}),
        );
      });

      final Map<String, dynamic> body = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && body['status'] == 'success',
        'message': body['message'] ?? '',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal reset riwayat: $e',
      };
    }
  }

  /// Backward-compatible methods
  static Future<Map<String, dynamic>> getSoals({int? level, String? difficulty, int? siswaId}) =>
      getSessionSoals(siswaId: siswaId, difficulty: difficulty, limit: 5);

  static Future<Map<String, dynamic>> getProgres({required int siswaId}) =>
      getStats(siswaId: siswaId);

  static Future<Map<String, dynamic>> submitLevel({
    required int siswaId,
    required int level,
    required int score,
    required int stars,
    String difficulty = 'mudah',
  }) =>
      submitSession(
        siswaId: siswaId,
        score: score,
        coinsEarned: stars * 10,
        correctCount: stars + 2,
        answeredSoals: [],
        difficulty: difficulty,
      );
}
