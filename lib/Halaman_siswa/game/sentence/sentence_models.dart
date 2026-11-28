/// Model Data Soal Susun Kalimat (Sentence Builder)
class SentenceSoalModel {
  final int id;
  final int level;
  final String difficulty;
  final String sentence;
  final String meaning;
  final String? tensesCategory;
  final String? grammarTips;
  final String? audioUrl;
  final int points;
  final List<String> shuffledWords;
  final List<String> correctWords;

  const SentenceSoalModel({
    required this.id,
    this.level = 1,
    required this.difficulty,
    required this.sentence,
    required this.meaning,
    this.tensesCategory,
    this.grammarTips,
    this.audioUrl,
    required this.points,
    required this.shuffledWords,
    required this.correctWords,
  });

  factory SentenceSoalModel.fromJson(Map<String, dynamic> json) {
    List<String> parseList(dynamic val) {
      if (val is List) {
        return val.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
      }
      return [];
    }

    return SentenceSoalModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      level: json['level'] is int ? json['level'] : int.tryParse(json['level']?.toString() ?? '1') ?? 1,
      difficulty: json['difficulty']?.toString() ?? 'mudah',
      sentence: json['sentence']?.toString() ?? '',
      meaning: json['meaning']?.toString() ?? '',
      tensesCategory: json['tenses_category']?.toString(),
      grammarTips: json['grammar_tips']?.toString(),
      audioUrl: json['audio_url']?.toString(),
      points: json['points'] is int ? json['points'] : int.tryParse(json['points']?.toString() ?? '100') ?? 100,
      shuffledWords: parseList(json['shuffled_words']),
      correctWords: parseList(json['correct_words']),
    );
  }
}

/// Model Statistik Sesi Siswa
class SentenceSessionStatsModel {
  final int siswaId;
  final int koin;
  final int totalSoals;
  final int totalAnswered;
  final int totalCorrect;
  final int totalScore;
  final int remaining;

  const SentenceSessionStatsModel({
    required this.siswaId,
    this.koin = 0,
    this.totalSoals = 0,
    this.totalAnswered = 0,
    this.totalCorrect = 0,
    this.totalScore = 0,
    this.remaining = 0,
  });

  factory SentenceSessionStatsModel.fromJson(Map<String, dynamic> json) {
    return SentenceSessionStatsModel(
      siswaId: json['siswa_id'] is int ? json['siswa_id'] : int.tryParse(json['siswa_id']?.toString() ?? '0') ?? 0,
      koin: json['koin'] is int ? json['koin'] : int.tryParse(json['koin']?.toString() ?? '0') ?? 0,
      totalSoals: json['total_soals'] is int ? json['total_soals'] : int.tryParse(json['total_soals']?.toString() ?? '0') ?? 0,
      totalAnswered: json['total_answered'] is int ? json['total_answered'] : int.tryParse(json['total_answered']?.toString() ?? '0') ?? 0,
      totalCorrect: json['total_correct'] is int ? json['total_correct'] : int.tryParse(json['total_correct']?.toString() ?? '0') ?? 0,
      totalScore: json['total_score'] is int ? json['total_score'] : int.tryParse(json['total_score']?.toString() ?? '0') ?? 0,
      remaining: json['remaining'] is int ? json['remaining'] : int.tryParse(json['remaining']?.toString() ?? '0') ?? 0,
    );
  }
}

/// Model Progres Backward-Compatible
class SentenceProgresModel {
  final int siswaId;
  final int totalStars;
  final int totalScore;
  final int unlockedLevel;
  final List<int> completedLevels;

  const SentenceProgresModel({
    required this.siswaId,
    this.totalStars = 0,
    this.totalScore = 0,
    this.unlockedLevel = 1,
    this.completedLevels = const [],
  });

  factory SentenceProgresModel.fromJson(Map<String, dynamic> json) {
    return SentenceProgresModel(
      siswaId: json['siswa_id'] is int ? json['siswa_id'] : int.tryParse(json['siswa_id']?.toString() ?? '0') ?? 0,
      totalStars: json['total_stars'] is int ? json['total_stars'] : int.tryParse(json['total_stars']?.toString() ?? '0') ?? 0,
      totalScore: json['total_score'] is int ? json['total_score'] : int.tryParse(json['total_score']?.toString() ?? '0') ?? 0,
      unlockedLevel: json['unlocked_level'] is int ? json['unlocked_level'] : int.tryParse(json['unlocked_level']?.toString() ?? '1') ?? 1,
      completedLevels: const [],
    );
  }
}
