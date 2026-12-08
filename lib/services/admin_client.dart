import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/auto.dart';
import '../models/categories.dart';
import '../models/erreur_admin.dart';
import '../models/estimation.dart';
import '../models/etat_serveur.dart';
import '../models/ligue.dart';
import '../models/suivi.dart';
import '../models/synchro.dart';

/// Client de `/api/admin/*`. Le jeton ne sort que dans l'en-tête `Authorization` : jamais dans une URL,
/// un message d'erreur ou un `toString`.
class AdminClient {
  final Uri base;
  final String _jeton;
  final http.Client _http;
  final Duration delai;

  AdminClient(this.base, String jeton, {http.Client? http, this.delai = const Duration(seconds: 10)})
      : _jeton = jeton,
        _http = http ?? _clientParDefaut();

  static http.Client _clientParDefaut() => http.Client();

  @override
  String toString() => 'AdminClient($base)';

  Uri _url(String chemin, [Map<String, String>? requete]) {
    final b = base.path.endsWith('/') ? base.path.substring(0, base.path.length - 1) : base.path;
    return base.replace(path: '$b$chemin', queryParameters: requete == null || requete.isEmpty ? null : requete);
  }

  String _expurger(String texte) {
    var t = texte;
    if (_jeton.isNotEmpty) t = t.replaceAll(_jeton, '***');
    return t.replaceAll(RegExp(r'Bearer\s+\S+', caseSensitive: false), 'Bearer ***');
  }

  /// Message du serveur : `{"erreur": ...}` ou texte brut, borné et expurgé.
  String _messageServeur(http.Response r) {
    var texte = utf8.decode(r.bodyBytes, allowMalformed: true).trim();
    try {
      final j = jsonDecode(texte);
      if (j is Map && j['erreur'] != null) texte = '${j['erreur']}';
    } catch (_) {}
    if (texte.length > 300) texte = texte.substring(0, 300);
    return _expurger(texte);
  }

  Future<http.Response> _envoyer(String methode, String chemin, {Map<String, String>? requete, Object? corps}) async {
    final req = http.Request(methode, _url(chemin, requete));
    req.headers['Authorization'] = 'Bearer $_jeton';
    req.headers['Accept'] = 'application/json';
    if (corps != null) {
      req.headers['Content-Type'] = 'application/json; charset=utf-8';
      req.body = jsonEncode(corps);
    }
    http.Response r;
    try {
      r = await http.Response.fromStream(await _http.send(req).timeout(delai));
    } on TimeoutException {
      throw const ErreurAdmin(GenreErreur.reseau, "Le service ne répond pas (délai dépassé). Vérifiez l'adresse et la connexion.");
    } catch (_) {
      // Pas de détail de l'exception : certaines bibliothèques y recopient l'adresse complète.
      throw const ErreurAdmin(GenreErreur.reseau, "Service injoignable. Vérifiez l'adresse et la connexion.");
    }
    if (r.statusCode >= 200 && r.statusCode < 300) return r;
    final m = _messageServeur(r);
    switch (r.statusCode) {
      case 401:
        throw const ErreurAdmin(GenreErreur.nonAutorise, 'Jeton administrateur refusé par le service.');
      case 503:
        if (m.toLowerCase().contains('index')) throw ErreurAdmin(GenreErreur.indexEnPreparation, 'Le service prépare ses index après un redémarrage : réessayez dans quelques minutes.');
        if (m.toLowerCase().contains('désactiv')) throw ErreurAdmin(GenreErreur.desactive, m);
        throw ErreurAdmin(GenreErreur.serveur, m.isEmpty ? 'Service momentanément indisponible, réessayez.' : m);
      case 502:
      case 504:
        throw ErreurAdmin(GenreErreur.serveur, 'Le service n’a pas répondu (${r.statusCode}) : il est occupé ou en redémarrage. Réessayez dans un instant.');
      case 409:
        throw ErreurAdmin(GenreErreur.conflit, m);
      case 400:
      case 404:
      case 413:
        throw ErreurAdmin(GenreErreur.requeteInvalide, m.isEmpty ? 'Requête refusée (${r.statusCode}).' : m);
      default:
        throw ErreurAdmin(GenreErreur.serveur, 'Erreur du service (${r.statusCode}). $m'.trim());
    }
  }

  Future<Map<String, dynamic>> _json(http.Response r) async {
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      if (j is Map<String, dynamic>) return j;
    } catch (_) {}
    throw const ErreurAdmin(GenreErreur.serveur, 'Réponse du service illisible.');
  }

  Future<void> ping() async => _json(await _envoyer('GET', '/api/admin/ping'));

  Future<List<Ligue>> ligues() async {
    final j = await _json(await _envoyer('GET', '/api/admin/ligues'));
    return ((j['ligues'] as List?) ?? const []).whereType<Map>().map((e) => Ligue.fromJson(e.cast<String, dynamic>())).toList();
  }

  Future<bool> activer(int ligue) async => (await _json(await _envoyer('POST', '/api/admin/ligues/$ligue/activer')))['change'] == true;

  Future<bool> desactiver(int ligue) async => (await _json(await _envoyer('POST', '/api/admin/ligues/$ligue/desactiver')))['change'] == true;

  /// `saisons` : liste d'années ou la chaîne `toutes`.
  String _saisonsTexte(Object saisons) => saisons is List ? saisons.join(',') : '$saisons';

  Future<Estimation> estimer(int ligue, Object saisons) async =>
      Estimation.fromJson(await _json(await _envoyer('GET', '/api/admin/ligues/$ligue/synchro/estimation', requete: {'saisons': _saisonsTexte(saisons)})));

  Future<Synchro> lancerSynchro(int ligue, Object saisons, {required bool confirmer}) async =>
      Synchro.fromJson(await _json(await _envoyer('POST', '/api/admin/ligues/$ligue/synchro', corps: {'saisons': saisons, 'confirmer': confirmer})));

  Future<List<Synchro>> synchros() async {
    final j = await _json(await _envoyer('GET', '/api/admin/synchros'));
    return ((j['synchros'] as List?) ?? const []).whereType<Map>().map((e) => Synchro.fromJson(e.cast<String, dynamic>())).toList();
  }

  Future<Synchro> synchro(int id) async => Synchro.fromJson(await _json(await _envoyer('GET', '/api/admin/synchros/$id')));

  Future<void> annuler(int id) async => _json(await _envoyer('POST', '/api/admin/synchros/$id/annuler'));

  Future<void> reglerPlafond(int appels) async => _json(await _envoyer('PUT', '/api/admin/reglages/plafond-synchro', corps: {'appels': appels}));

  Future<EtatServeur> serveur() async => EtatServeur.fromJson(await _json(await _envoyer('GET', '/api/admin/serveur')));

  Future<Map<String, dynamic>> suivi(String vue, [Map<String, String> filtres = const {}]) async =>
      _json(await _envoyer('GET', '/api/admin/suivi/${Uri.encodeComponent(vue)}', requete: filtres));

  List<EntreeListeNoire> _entrees(Map<String, dynamic> j) =>
      ((j['entrees'] as List?) ?? const []).whereType<Map>().map((e) => EntreeListeNoire.fromJson(e.cast<String, dynamic>())).toList();

  Future<List<EntreeListeNoire>> listeNoire() async => _entrees(await _json(await _envoyer('GET', '/api/admin/liste-noire')));

  Future<List<EntreeListeNoire>> bloquer(String type, String valeur, String raison) async =>
      _entrees(await _json(await _envoyer('POST', '/api/admin/liste-noire/bloquer', corps: {'type': type, 'valeur': valeur, 'raison': raison})));

  Future<List<EntreeListeNoire>> debloquer(String type, String valeur) async =>
      _entrees(await _json(await _envoyer('POST', '/api/admin/liste-noire/debloquer', corps: {'type': type, 'valeur': valeur})));

  // ---- catégories de fin de saison (catalogue global et positions par saison) ----
  Future<List<ItemCatalogue>> catalogue() async {
    final j = await _json(await _envoyer('GET', '/api/admin/categories'));
    return ((j['items'] as List?) ?? const []).whereType<Map>().map((e) => ItemCatalogue.fromJson(e.cast<String, dynamic>())).toList();
  }

  Future<void> changerCouleur(String item, String couleur) async =>
      _json(await _envoyer('POST', '/api/admin/categories/${Uri.encodeComponent(item)}/couleur', corps: {'couleur': couleur}));

  /// Reprend le code et les modèles du Maître ; rend le bilan (importées, maître, ignorées).
  Future<Map<String, dynamic>> amorcerCategories() async => _json(await _envoyer('POST', '/api/admin/categories/amorcer'));

  Future<List<ResumeSaison>> saisonsCategories(int ligue) async {
    final j = await _json(await _envoyer('GET', '/api/admin/categories/ligues/$ligue'));
    return ((j['saisons'] as List?) ?? const []).whereType<Map>().map((e) => ResumeSaison.fromJson(e.cast<String, dynamic>())).toList();
  }

  Future<PositionsSaison> positionsSaison(int ligue, int saison) async =>
      PositionsSaison.fromJson(await _json(await _envoyer('GET', '/api/admin/categories/ligues/$ligue/$saison')));

  Future<PositionsSaison> enregistrerPositions(int ligue, int saison, List<CategorieSaison> cats, {required String etat, int? clubs}) async =>
      PositionsSaison.fromJson(await _json(await _envoyer('POST', '/api/admin/categories/ligues/$ligue/$saison',
          corps: {'categories': [for (final c in cats) c.versJson()], 'etat': etat, 'clubs': ?clubs})));

  Future<void> changerEtatSaison(int ligue, int saison, {required bool valider}) async =>
      _json(await _envoyer('POST', '/api/admin/categories/ligues/$ligue/$saison/${valider ? 'valider' : 'douter'}'));

  // ---- noms des ligues ----
  /// UN appel API-Football pour les noms et pays des ligues sans nom ; rend le bilan (ajoutées, introuvables…).
  Future<Map<String, dynamic>> chargerNomsLigues() async => _json(await _envoyer('POST', '/api/admin/ligues/noms/charger', corps: {'confirmer': true}));

  /// Nom saisi à la main ; vide = on le retire.
  Future<bool> nommerLigue(int ligue, String nom) async => (await _json(await _envoyer('POST', '/api/admin/ligues/$ligue/nom', corps: {'nom': nom})))['change'] == true;

  // ---- Auto : l'IA définit les positions des saisons ----
  Future<EstimationAuto> estimerAuto(DemandeAuto d) async => EstimationAuto.fromJson(await _json(await _envoyer('POST', '/api/admin/categories/auto/estimation', corps: d.versJson())));

  Future<TacheAuto> lancerAuto(DemandeAuto d) async =>
      TacheAuto.fromJson(await _json(await _envoyer('POST', '/api/admin/categories/auto', corps: {...d.versJson(), 'confirmer': true})));

  Future<List<TacheAuto>> tachesAuto() async {
    final j = await _json(await _envoyer('GET', '/api/admin/categories/auto'));
    return ((j['taches'] as List?) ?? const []).whereType<Map>().map((e) => TacheAuto.fromJson(e.cast<String, dynamic>())).toList();
  }

  Future<TacheAuto> tacheAuto(int id) async => TacheAuto.fromJson(await _json(await _envoyer('GET', '/api/admin/categories/auto/$id')));

  Future<TacheAuto> annulerAuto(int id) async => TacheAuto.fromJson(await _json(await _envoyer('POST', '/api/admin/categories/auto/$id/annuler')));
}
