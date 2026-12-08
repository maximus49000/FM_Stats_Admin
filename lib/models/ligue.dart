import '../services/heure_paris.dart';

int _entier(Object? v) => v is int ? v : int.tryParse('$v') ?? 0;

List<int> _entiers(Object? v) => v is List ? v.map(_entier).toList() : <int>[];

class Ligue {
  final int ligue;
  final String nom;
  final bool nomConnu;
  final String? pays;
  final String? nomOrigine;
  final bool actif;
  final List<int> saisonsConnues;
  final List<int> saisonsChargees;
  final String? derniereSynchro;

  const Ligue({
    required this.ligue,
    required this.nom,
    this.nomConnu = true,
    this.pays,
    this.nomOrigine,
    required this.actif,
    this.saisonsConnues = const [],
    this.saisonsChargees = const [],
    this.derniereSynchro,
  });

  factory Ligue.fromJson(Map<String, dynamic> j) => Ligue(
        ligue: _entier(j['ligue']),
        nom: (j['nom'] as String?)?.trim().isNotEmpty == true ? j['nom'] as String : 'Ligue ${j['ligue']}',
        nomConnu: (j['nom'] as String?)?.trim().isNotEmpty == true,
        pays: j['pays'] as String?,
        nomOrigine: j['nom_origine'] as String?,
        actif: j['actif'] == true,
        saisonsConnues: _entiers(j['saisons_connues']),
        saisonsChargees: _entiers(j['saisons_chargees']),
        derniereSynchro: _texteDerniere(j['derniere_synchro']),
      );

  /// La dernière synchro peut être un texte, un objet ou absente : on garde un texte lisible ou rien.
  static String? _texteDerniere(Object? v) {
    if (v == null) return null;
    if (v is String) return v.isEmpty ? null : formaterInstant(v);
    if (v is num) return formaterInstant(v);
    if (v is Map) {
      final instant = v['instant'] ?? v['fin'] ?? v['debut'];
      final etat = v['etat'] ?? v['resultat'];
      final morceaux = [if (instant != null) formaterInstant(instant), if (etat != null) '$etat'];
      return morceaux.isEmpty ? null : morceaux.join(' · ');
    }
    return '$v';
  }
}
