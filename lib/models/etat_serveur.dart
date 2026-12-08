/// L'état du serveur ; chaque section peut manquer (« une source illisible donne null »).
class TacheServeur {
  final String nom;
  final String etat;
  final String? derniereExecution;
  final String? derniereErreur;
  final String? avancement;
  const TacheServeur({required this.nom, required this.etat, this.derniereExecution, this.derniereErreur, this.avancement});

  factory TacheServeur.fromJson(Map<String, dynamic> j) => TacheServeur(
        nom: '${j['nom'] ?? '?'}',
        etat: '${j['etat'] ?? 'inconnu'}',
        derniereExecution: j['derniere_execution']?.toString(),
        derniereErreur: j['derniere_erreur']?.toString(),
        avancement: j['avancement']?.toString(),
      );
}

class Incident {
  final String type;
  final String instant;
  final String detail;
  const Incident({required this.type, required this.instant, required this.detail});

  factory Incident.fromJson(Map<String, dynamic> j) => Incident(type: '${j['type'] ?? '?'}', instant: '${j['instant'] ?? ''}', detail: '${j['detail'] ?? ''}');
}

class EtatServeur {
  final List<TacheServeur>? taches;
  final Map<String, dynamic>? ressources;
  final Map<String, dynamic>? quotas;
  final Map<String, dynamic>? version;
  final List<dynamic>? retoursArriere;
  final bool retoursArriereDisponibles;
  final List<Incident>? incidents;

  const EtatServeur({this.taches, this.ressources, this.quotas, this.version, this.retoursArriere, this.retoursArriereDisponibles = false, this.incidents});

  static Map<String, dynamic>? _objet(Object? v) => v is Map ? v.cast<String, dynamic>() : null;

  factory EtatServeur.fromJson(Map<String, dynamic> j) => EtatServeur(
        taches: j['taches'] is List ? (j['taches'] as List).whereType<Map>().map((e) => TacheServeur.fromJson(e.cast<String, dynamic>())).toList() : null,
        ressources: _objet(j['ressources']),
        quotas: _objet(j['quotas']),
        version: _objet(j['version']),
        retoursArriere: j['retours_arriere'] is List ? j['retours_arriere'] as List : null,
        retoursArriereDisponibles: j['retours_arriere_disponibles'] == true,
        incidents: j['incidents'] is List ? (j['incidents'] as List).whereType<Map>().map((e) => Incident.fromJson(e.cast<String, dynamic>())).toList() : null,
      );
}
