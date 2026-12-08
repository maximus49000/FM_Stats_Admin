/// Estimation d'une demande d'Auto : combien de saisons l'IA devrait traiter, sans rien lancer.
class EstimationAuto {
  final int saisons;
  final int sautees;
  final int ligues;
  final int plafond;
  final bool depasse;
  final String? indisponible;
  final bool active;
  const EstimationAuto({required this.saisons, required this.sautees, required this.ligues, required this.plafond, required this.depasse, this.indisponible, required this.active});

  factory EstimationAuto.fromJson(Map<String, dynamic> j) => EstimationAuto(
        saisons: _n(j['saisons']),
        sautees: _n(j['sautees']),
        ligues: _n(j['ligues']),
        plafond: _n(j['plafond']),
        depasse: j['depasse'] == true,
        indisponible: j['indisponible'] is String && (j['indisponible'] as String).isNotEmpty ? j['indisponible'] as String : null,
        active: j['active'] == true,
      );
}

/// Une tâche d'Auto : avancement, bilan (sûres = validées, douteuses = à vérifier) et échecs.
class TacheAuto {
  final int id;
  final String portee;
  final String etat;
  final int fait;
  final int total;
  final int sures;
  final int doutes;
  final int sautees;
  final List<String> echecs;
  final String? erreur;
  const TacheAuto({required this.id, required this.portee, required this.etat, this.fait = 0, this.total = 0, this.sures = 0, this.doutes = 0, this.sautees = 0, this.echecs = const [], this.erreur});

  bool get estActive => etat == 'en_attente' || etat == 'en_cours';

  factory TacheAuto.fromJson(Map<String, dynamic> j) => TacheAuto(
        id: _n(j['id']),
        portee: '${j['portee']}',
        etat: '${j['etat']}',
        fait: _n(j['fait']),
        total: _n(j['total']),
        sures: _n(j['sures']),
        doutes: _n(j['doutes']),
        sautees: _n(j['sautees']),
        echecs: [for (final e in (j['echecs'] as List?) ?? const []) if (e is Map) '${e['ligue']} · ${e['saison']} : ${e['erreur']}'],
        erreur: j['erreur'] is String && (j['erreur'] as String).isNotEmpty ? j['erreur'] as String : null,
      );
}

/// Ce qu'on demande à Auto : une saison, une ligue entière, ou toute la base.
class DemandeAuto {
  final String portee; // saison | ligue | globale
  final int? ligue;
  final int? saison;
  final bool forcer;
  const DemandeAuto.saison(int this.ligue, int this.saison, {this.forcer = false}) : portee = 'saison';
  const DemandeAuto.ligue(int this.ligue, {this.forcer = false}) : portee = 'ligue', saison = null;
  const DemandeAuto.globale({this.forcer = false}) : portee = 'globale', ligue = null, saison = null;

  DemandeAuto avecForcer(bool f) => switch (portee) {
        'saison' => DemandeAuto.saison(ligue!, saison!, forcer: f),
        'ligue' => DemandeAuto.ligue(ligue!, forcer: f),
        _ => DemandeAuto.globale(forcer: f),
      };

  Map<String, Object?> versJson() => {'portee': portee, 'ligue': ?ligue, 'saison': ?saison, 'forcer': forcer};
}

int _n(Object? v) => v is num ? v.toInt() : 0;

/// Libellé français de l'état d'une tâche d'Auto.
String libelleTacheAuto(String etat) => switch (etat) {
      'en_attente' => 'En attente',
      'en_cours' => 'En cours',
      'terminee' => 'Terminée',
      'annulee' => 'Annulée',
      'interrompue' => 'Interrompue (redémarrage du service)',
      'erreur' => 'Arrêtée sur erreur',
      _ => etat,
    };
