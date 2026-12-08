import 'dart:convert';

import 'package:fm_stats_admin/models/erreur_admin.dart';
import 'package:fm_stats_admin/services/admin_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'aide.dart';

Future<ErreurAdmin> attendre(Future<Object?> f) async {
  try {
    await f;
  } on ErreurAdmin catch (e) {
    return e;
  }
  fail('aucune erreur levée');
}

void main() {
  test('le jeton part dans l en-tête Authorization, jamais dans l URL', () async {
    final faux = Faux({'GET /api/admin/ligues': (r) => json200(fixture('ligues'))});
    final l = await faux.client().ligues();
    expect(l.length, 3);
    expect(faux.vues.single.headers['Authorization'], 'Bearer $jetonEssai');
    expect(faux.vues.single.url.toString().contains(jetonEssai), false);
  });

  test('401 -> nonAutorise ; 503 désactivée ; 503 index en préparation ; 409 conflit ; 400 message du serveur', () async {
    Future<ErreurAdmin> avec(http.Response r) => attendre(Faux({'GET /api/admin/ligues': (_) => r}).client().ligues());
    expect((await avec(http.Response('jeton administrateur requis', 401))).genre, GenreErreur.nonAutorise);
    expect((await avec(http.Response.bytes(utf8.encode('administration désactivée'), 503))).genre, GenreErreur.desactive);
    expect((await avec(erreur(503, 'index en préparation, réessayer'))).genre, GenreErreur.indexEnPreparation);
    final c = await avec(erreur(409, 'plafond dépassé'));
    expect([c.genre, c.message], [GenreErreur.conflit, 'plafond dépassé']);
    final b = await avec(erreur(400, 'saison inconnue'));
    expect([b.genre, b.message], [GenreErreur.requeteInvalide, 'saison inconnue']);
    expect((await avec(http.Response('boom', 500))).genre, GenreErreur.serveur);
    final occupe = await avec(erreur(503, 'base de données occupée, réessayer'));
    expect([occupe.genre, occupe.message], [GenreErreur.serveur, 'base de données occupée, réessayer']);
    final passerelle = await avec(http.Response('Bad Gateway', 502));
    expect(passerelle.genre, GenreErreur.serveur);
    expect(passerelle.message, contains('occupé'));
  });

  test('le jeton n apparaît dans aucun message, même si le serveur le renvoie', () async {
    final e = await attendre(Faux({'GET /api/admin/ligues': (_) => erreur(400, 'mauvais $jetonEssai et Bearer $jetonEssai')}).client().ligues());
    expect(e.message.contains(jetonEssai), false);
    expect('$e'.contains(jetonEssai), false);
    expect('${Faux({}).client()}'.contains(jetonEssai), false);
  });

  test('coupure réseau et délai -> reseau, sans détail de l exception', () async {
    final coupe = AdminClient(adresseEssai, jetonEssai, http: MockClient((_) async => throw Exception('connexion à https://service.exemple.test?x=$jetonEssai')));
    final e = await attendre(coupe.ping());
    expect(e.genre, GenreErreur.reseau);
    expect(e.message.contains(jetonEssai), false);
    final lent = AdminClient(adresseEssai, jetonEssai, delai: const Duration(milliseconds: 50), http: MockClient((_) => Future.delayed(const Duration(seconds: 1), () => http.Response('{}', 200))));
    expect((await attendre(lent.ping())).genre, GenreErreur.reseau);
  });

  test('estimation, lancement confirmé, annulation, plafond, serveur, suivi, liste noire', () async {
    final faux = Faux({
      'GET /api/admin/ligues/40/synchro/estimation': (_) => json200(fixture('estimation')),
      'POST /api/admin/ligues/40/synchro': (_) => http.Response(fixture('synchro'), 202),
      'POST /api/admin/synchros/7/annuler': (_) => json200('{}'),
      'PUT /api/admin/reglages/plafond-synchro': (_) => json200('{}'),
      'GET /api/admin/serveur': (_) => json200(fixture('serveur')),
      'GET /api/admin/suivi/suspects': (_) => json200(fixture('suspects')),
      'GET /api/admin/liste-noire': (_) => json200(fixture('liste_noire')),
      'POST /api/admin/liste-noire/bloquer': (_) => json200(fixture('liste_noire')),
      'POST /api/admin/liste-noire/debloquer': (_) => json200('{"entrees": []}'),
      'POST /api/admin/ligues/62/activer': (_) => json200('{"ligue": 62, "actif": true, "change": false}'),
    });
    final c = faux.client();
    expect((await c.estimer(40, [2023, 2022])).appelsMax, 70);
    expect(faux.vues.last.url.queryParameters['saisons'], '2023,2022');
    await c.estimer(40, 'toutes');
    expect(faux.vues.last.url.queryParameters['saisons'], 'toutes');
    final s = await c.lancerSynchro(40, 'toutes', confirmer: true);
    expect(s.id, 7);
    expect(jsonDecode(faux.vues.last.body), {'saisons': 'toutes', 'confirmer': true});
    await c.annuler(7);
    await c.reglerPlafond(5000);
    expect(jsonDecode(faux.vues.last.body), {'appels': 5000});
    expect((await c.serveur()).taches!.length, 2);
    expect(((await c.suivi('suspects', {'periode': '24h'}))['suspects'] as List).length, 1);
    expect((await c.listeNoire()).single.valeur, 'GPTBot');
    await c.bloquer('visiteur', '9e5c', 'suspect');
    expect(jsonDecode(faux.vues.last.body), {'type': 'visiteur', 'valeur': '9e5c', 'raison': 'suspect'});
    expect(await c.debloquer('agent', 'GPTBot'), isEmpty);
    expect(await c.activer(62), false);
  });
}
