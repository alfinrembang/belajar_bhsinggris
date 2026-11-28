import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_client.dart';

/// Service untuk menangani Game Adu Lafal (Pronounce Hero) - Single & Mabar
class PronounceService {
  /// 1. Ambil Daftar Kosakata Pelafalan (GET /api/pronounce/words)
  static Future<Map<String, dynamic>> getWords({
    String difficulty = 'all',
    int? siswaId,
  }) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        final queryParams = <String, String>{'difficulty': difficulty};
        if (siswaId != null) queryParams['siswa_id'] = siswaId.toString();
        final uri = Uri.parse('$baseUrl/pronounce/words').replace(
          queryParameters: queryParams,
        );
        return http.get(uri, headers: {'Accept': 'application/json'});
      });

      final Map<String, dynamic> body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['status'] == 'success') {
        return {
          'success': true,
          'total': body['total'] ?? 0,
          'data': body['data'] ?? [],
        };
      }

      return {
        'success': false,
        'message': body['message'] ?? 'Gagal memuat kosakata pelafalan.',
        'data': [],
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal mengambil data kosakata: $e',
        'data': [],
      };
    }
  }

  /// 2. Simpan Skor Mode Solo Player (POST /api/pronounce/single/submit)
  static Future<Map<String, dynamic>> submitSingle({
    required int siswaId,
    required int wordId,
    required int accuracy,
  }) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        return http.post(
          Uri.parse('$baseUrl/pronounce/single/submit'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'siswa_id': siswaId,
            'word_id': wordId,
            'accuracy': accuracy,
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
        'message': body['message'] ?? 'Gagal menyimpan hasil pelafalan.',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal mengirim evaluasi suara: $e',
      };
    }
  }

  /// 3. Buat Room Mabar Baru (POST /api/pronounce/room/create)
  static Future<Map<String, dynamic>> createRoom({
    required int hostId,
    String? title,
  }) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        return http.post(
          Uri.parse('$baseUrl/pronounce/room/create'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'host_id': hostId,
            'title': title,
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
        'message': body['message'] ?? 'Gagal membuat room.',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal membuat room: $e',
      };
    }
  }

  /// 4. Gabung Room Mabar Menggunakan Kode 6 Digit (POST /api/pronounce/room/join)
  static Future<Map<String, dynamic>> joinRoom({
    required String code,
    required int siswaId,
  }) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        return http.post(
          Uri.parse('$baseUrl/pronounce/room/join'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'code': code,
            'siswa_id': siswaId,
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
        'message': body['message'] ?? 'Gagal bergabung ke room.',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal bergabung: $e',
      };
    }
  }

  /// 5. Ambil Detail & Status Room Terkini (GET /api/pronounce/room/{code})
  static Future<Map<String, dynamic>> getRoom(String code) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        return http.get(
          Uri.parse('$baseUrl/pronounce/room/$code'),
          headers: {'Accept': 'application/json'},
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
        'message': body['message'] ?? 'Room tidak ditemukan.',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal memuat status room: $e',
      };
    }
  }

  /// 6. Toggle Status Siap / Ready (POST /api/pronounce/room/{code}/ready)
  static Future<Map<String, dynamic>> toggleReady({
    required String code,
    required int siswaId,
  }) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        return http.post(
          Uri.parse('$baseUrl/pronounce/room/$code/ready'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'siswa_id': siswaId}),
        );
      });

      final Map<String, dynamic> body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['status'] == 'success') {
        return {
          'success': true,
          'is_ready': body['is_ready'] ?? false,
          'data': body['data'],
        };
      }

      return {'success': false, 'message': 'Gagal mengubah status.'};
    } catch (e) {
      return {'success': false, 'message': '$e'};
    }
  }

  /// 7. Mulai Permainan oleh Host (POST /api/pronounce/room/{code}/start)
  static Future<Map<String, dynamic>> startGame({
    required String code,
    required int hostId,
  }) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        return http.post(
          Uri.parse('$baseUrl/pronounce/room/$code/start'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'host_id': hostId}),
        );
      });

      final Map<String, dynamic> body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['status'] == 'success') {
        return {
          'success': true,
          'data': body['data'],
        };
      }

      return {'success': false, 'message': body['message'] ?? 'Gagal memulai game.'};
    } catch (e) {
      return {'success': false, 'message': '$e'};
    }
  }

  /// 8. Kirim Rekaman Suara VN Ronde (POST /api/pronounce/room/{code}/record)
  static Future<Map<String, dynamic>> recordSubmission({
    required String code,
    required int siswaId,
    required int round,
    required int wordId,
    int? aiAccuracy,
    String? audioBase64,
  }) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        return http.post(
          Uri.parse('$baseUrl/pronounce/room/$code/record'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'siswa_id': siswaId,
            'round': round,
            'word_id': wordId,
            'ai_accuracy': aiAccuracy,
            'audio_base64': audioBase64,
          }),
        );
      });

      final Map<String, dynamic> body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['status'] == 'success') {
        return {
          'success': true,
          'submission_id': body['submission_id'],
          'data': body['data'],
        };
      }

      return {'success': false, 'message': body['message'] ?? 'Gagal mengirim rekaman.'};
    } catch (e) {
      return {'success': false, 'message': '$e'};
    }
  }

  /// 9. Kirim Nilai Voting dari Teman (POST /api/pronounce/room/{code}/vote)
  static Future<Map<String, dynamic>> submitVote({
    required String code,
    required int submissionId,
    required int voterSiswaId,
    required int score,
  }) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        return http.post(
          Uri.parse('$baseUrl/pronounce/room/$code/vote'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'submission_id': submissionId,
            'voter_siswa_id': voterSiswaId,
            'score': score,
          }),
        );
      });

      final Map<String, dynamic> body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['status'] == 'success') {
        return {
          'success': true,
          'average_score': body['average_score'],
          'total_voters': body['total_voters'],
          'data': body['data'],
        };
      }

      return {'success': false, 'message': body['message'] ?? 'Gagal mengirim vote.'};
    } catch (e) {
      return {'success': false, 'message': '$e'};
    }
  }

  /// 10. Lanjut ke Giliran Pemain Berikutnya (POST /api/pronounce/room/{code}/next-turn)
  static Future<Map<String, dynamic>> nextTurn(String code) async {
    try {
      final response = await ApiClient.sendRequest((baseUrl) {
        return http.post(
          Uri.parse('$baseUrl/pronounce/room/$code/next-turn'),
          headers: {'Accept': 'application/json'},
        );
      });

      final Map<String, dynamic> body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['status'] == 'success') {
        return {
          'success': true,
          'data': body['data'],
        };
      }

      return {'success': false, 'message': body['message'] ?? 'Gagal ganti giliran.'};
    } catch (e) {
      return {'success': false, 'message': '$e'};
    }
  }
}
