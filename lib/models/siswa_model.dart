class SiswaModel {
  final int? id;
  final String namaLengkap;
  final String email;
  final String? nisn;
  final String? nis;
  final String? kelas;
  final String? jurusan;
  final String? noKelas;
  final String? noAbsen;
  final String? kelasLengkap;
  final String? tahunAjaranAktif;
  final String? statusKelulusan;
  final String? token;
  final String? foto;
  final String? fotoUrl;
  final int? koin;

  SiswaModel({
    this.id,
    required this.namaLengkap,
    required this.email,
    this.nisn,
    this.nis,
    this.kelas,
    this.jurusan,
    this.noKelas,
    this.noAbsen,
    this.kelasLengkap,
    this.tahunAjaranAktif,
    this.statusKelulusan,
    this.token,
    this.foto,
    this.fotoUrl,
    this.koin,
  });

  factory SiswaModel.fromJson(Map<String, dynamic> json, {String? token}) {
    final rawKelas = json['kelas']?.toString();
    final rawJurusan = json['jurusan']?.toString();
    final rawNoKelas = json['no_kelas']?.toString();

    String? generatedKelasLengkap;
    if (json['kelas_lengkap'] != null && json['kelas_lengkap'].toString().isNotEmpty) {
      generatedKelasLengkap = json['kelas_lengkap'].toString();
    } else {
      final parts = [rawKelas, rawJurusan, rawNoKelas]
          .where((e) => e != null && e.toString().trim().isNotEmpty)
          .join(' ');
      generatedKelasLengkap = parts.isNotEmpty ? parts : rawKelas;
    }

    return SiswaModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      namaLengkap: json['nama_lengkap']?.toString() ?? json['nama']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      nisn: json['nisn']?.toString(),
      nis: json['nis']?.toString(),
      kelas: rawKelas,
      jurusan: rawJurusan,
      noKelas: rawNoKelas,
      noAbsen: json['no_absen']?.toString(),
      kelasLengkap: generatedKelasLengkap,
      tahunAjaranAktif: json['tahun_ajaran_aktif']?.toString(),
      statusKelulusan: json['status_kelulusan']?.toString(),
      token: token ?? json['api_token']?.toString(),
      foto: json['foto']?.toString(),
      fotoUrl: json['foto_url']?.toString(),
      koin: json['koin'] != null ? int.tryParse(json['koin'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama_lengkap': namaLengkap,
      'email': email,
      'nisn': nisn,
      'nis': nis,
      'kelas': kelas,
      'jurusan': jurusan,
      'no_kelas': noKelas,
      'no_absen': noAbsen,
      'kelas_lengkap': kelasLengkap,
      'tahun_ajaran_aktif': tahunAjaranAktif,
      'status_kelulusan': statusKelulusan,
      'api_token': token,
      'foto': foto,
      'foto_url': fotoUrl,
      'koin': koin,
    };
  }

  SiswaModel copyWith({
    int? id,
    String? namaLengkap,
    String? email,
    String? nisn,
    String? nis,
    String? kelas,
    String? jurusan,
    String? noKelas,
    String? noAbsen,
    String? kelasLengkap,
    String? tahunAjaranAktif,
    String? statusKelulusan,
    String? token,
    String? foto,
    String? fotoUrl,
  }) {
    return SiswaModel(
      id: id ?? this.id,
      namaLengkap: namaLengkap ?? this.namaLengkap,
      email: email ?? this.email,
      nisn: nisn ?? this.nisn,
      nis: nis ?? this.nis,
      kelas: kelas ?? this.kelas,
      jurusan: jurusan ?? this.jurusan,
      noKelas: noKelas ?? this.noKelas,
      noAbsen: noAbsen ?? this.noAbsen,
      kelasLengkap: kelasLengkap ?? this.kelasLengkap,
      tahunAjaranAktif: tahunAjaranAktif ?? this.tahunAjaranAktif,
      statusKelulusan: statusKelulusan ?? this.statusKelulusan,
      token: token ?? this.token,
      foto: foto ?? this.foto,
      fotoUrl: fotoUrl ?? this.fotoUrl,
    );
  }
}
