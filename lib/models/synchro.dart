class Synchro {
  final int id;
  final int ligue;
  final List<int> saisons;
  final String etat;
  final int fait;
  final int total;
  final int appels;
  final String? attente;
  final String? erreur;

  const Synchro({required this.id, required this.ligue, required this.saisons, required this.etat, this.fait = 0, this.total = 0, this.appels = 0, this.attente, this.erreur});

  /// Tant que la tâche tourne ou attend son tour, on continue à la lire.
  bool get estActive => etat == 'en_attente' || etat == 'en_cours';

  factory Synchro.fromJson(Map<String, dynamic> j) {
    final av = j['avancement'];
    return Synchro(
      id: (j['id'] as num?)?.toInt() ?? 0,
      ligue: (j['ligue'] as num?)?.toInt() ?? 0,
      saisons: ((j['saisons'] as List?) ?? const []).map((e) => (e as num).toInt()).toList(),
      etat: '${j['etat'] ?? 'inconnu'}',
      fait: av is Map ? (av['fait'] as num?)?.toInt() ?? 0 : 0,
      total: av is Map ? (av['total'] as num?)?.toInt() ?? 0 : 0,
      appels: (j['appels'] as num?)?.toInt() ?? 0,
      attente: j['attente'] == null || '${j['attente']}'.isEmpty ? null : '${j['attente']}',
      erreur: j['erreur'] == null || '${j['erreur']}'.isEmpty ? null : '${j['erreur']}',
    );
  }
}
