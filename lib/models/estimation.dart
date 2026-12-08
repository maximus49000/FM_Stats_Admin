class Estimation {
  final int appelsMin;
  final int appelsMax;
  final List<int> saisons;
  final int plafond;
  final bool depasse;

  const Estimation({required this.appelsMin, required this.appelsMax, required this.saisons, required this.plafond, required this.depasse});

  factory Estimation.fromJson(Map<String, dynamic> j) => Estimation(
        appelsMin: (j['appels_min'] as num?)?.toInt() ?? 0,
        appelsMax: (j['appels_max'] as num?)?.toInt() ?? 0,
        saisons: ((j['saisons'] as List?) ?? const []).map((e) => (e as num).toInt()).toList(),
        plafond: (j['plafond'] as num?)?.toInt() ?? 0,
        depasse: j['depasse'] == true,
      );
}
