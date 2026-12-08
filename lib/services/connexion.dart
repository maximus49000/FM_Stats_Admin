import 'package:http/http.dart' as http;

import '../models/erreur_admin.dart';
import 'admin_client.dart';
import 'stockage_securise.dart';

const cleAdresse = 'adresse';
const cleJeton = 'jeton';
const cleVerrou = 'verrou';

/// Adresse normalisée : `https://` imposé (sauf localhost / 127.0.0.1 pour les essais), sans `/` final.
/// Lève [ErreurAdmin] (requeteInvalide) si elle est inutilisable.
Uri normaliserAdresse(String saisie) {
  var t = saisie.trim();
  if (t.isEmpty) throw const ErreurAdmin(GenreErreur.requeteInvalide, "Adresse du service vide.");
  if (!t.contains('://')) t = 'https://$t';
  final u = Uri.tryParse(t);
  if (u == null || u.host.isEmpty) throw const ErreurAdmin(GenreErreur.requeteInvalide, "Adresse du service illisible.");
  final local = u.host == 'localhost' || u.host == '127.0.0.1';
  if (u.scheme != 'https' && !(u.scheme == 'http' && local)) {
    throw const ErreurAdmin(GenreErreur.requeteInvalide, "Adresse refusée : le jeton ne doit jamais circuler sans HTTPS (https://…).");
  }
  return Uri(scheme: u.scheme, host: u.host, port: u.hasPort ? u.port : null, path: u.path.endsWith('/') ? u.path.substring(0, u.path.length - 1) : u.path);
}

/// Le client connecté et ce qu'il faut pour l'afficher ; vide tant qu'aucun jeton n'est enregistré.
class Session {
  final StockageSecurise stockage;
  final http.Client? _http;
  AdminClient? client;
  Uri? adresse;

  Session(this.stockage, {http.Client? http}) : _http = http; // ignore: prefer_initializing_formals

  bool get connectee => client != null;

  /// Valide par un `ping`, puis seulement enregistre. Un jeton refusé n'est jamais gardé.
  Future<AdminClient> connecter(String adresseSaisie, String jeton) async {
    final u = normaliserAdresse(adresseSaisie);
    final j = jeton.trim();
    if (j.isEmpty) throw const ErreurAdmin(GenreErreur.requeteInvalide, 'Jeton administrateur vide.');
    final c = AdminClient(u, j, http: _http);
    await c.ping();
    await stockage.ecrire(cleAdresse, u.toString());
    await stockage.ecrire(cleJeton, j);
    client = c;
    adresse = u;
    return c;
  }

  /// Reprend les valeurs enregistrées au démarrage (sans appel réseau).
  Future<void> charger() async {
    final a = await stockage.lire(cleAdresse);
    final j = await stockage.lire(cleJeton);
    if (a == null || j == null || a.isEmpty || j.isEmpty) return;
    adresse = Uri.parse(a);
    client = AdminClient(adresse!, j, http: _http);
  }

  Future<void> oublier() async {
    await stockage.effacer(cleAdresse);
    await stockage.effacer(cleJeton);
    client = null;
    adresse = null;
  }

  Future<bool> verrouActif() async => (await stockage.lire(cleVerrou)) != '0';
  Future<void> regler(String cle, bool actif) => stockage.ecrire(cle, actif ? '1' : '0');
}
