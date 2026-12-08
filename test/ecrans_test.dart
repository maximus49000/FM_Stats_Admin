import 'dart:convert';

import 'package:fm_stats_admin/app.dart';
import 'package:fm_stats_admin/models/ligue.dart';
import 'package:fm_stats_admin/screens/ligues_ecran.dart';
import 'package:fm_stats_admin/screens/reglages_ecran.dart';
import 'package:fm_stats_admin/screens/serveur_ecran.dart';
import 'package:fm_stats_admin/screens/suivi_ecran.dart';
import 'package:fm_stats_admin/screens/synchro_ecran.dart';
import 'package:fm_stats_admin/services/connexion.dart';
import 'package:fm_stats_admin/services/stockage_securise.dart';
import 'package:fm_stats_admin/services/verrou.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'aide.dart';

Widget _app(Widget w) => MaterialApp(theme: themeSombre(), home: Scaffold(body: w));

const _ligue40 = Ligue(ligue: 40, nom: 'Championship', actif: true, saisonsConnues: [2022, 2023], saisonsChargees: [2023]);

void grand(WidgetTester t) {
  t.view.physicalSize = const Size(3000, 2400);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
}

void main() {
  testWidgets('quatre onglets, et Réglages d abord sans jeton enregistré', (t) async {
    grand(t);
    final session = Session(StockageMemoire());
    await t.pumpWidget(MaterialApp(theme: themeSombre(), home: CoqueAdmin(session: session)));
    for (final l in ['Suivi', 'Ligues', 'Serveur', 'Réglages']) {
      expect(find.text(l), findsWidgets);
    }
    expect(find.text('Tester et enregistrer'), findsOneWidget);
  });

  testWidgets('Réglages : 401 affiche une erreur claire et n enregistre rien ; succès bascule', (t) async {
    grand(t);
    final s = StockageMemoire();
    var code = 401;
    final session = Session(s, http: MockClient((_) async => http.Response(code == 200 ? '{"admin": true}' : 'refus', code)));
    var connecte = false;
    await t.pumpWidget(_app(ReglagesEcran(session: session, surConnecte: () => connecte = true)));
    await t.enterText(find.byType(TextField).at(0), 'service.exemple.test');
    await t.enterText(find.byType(TextField).at(1), 'secret');
    await t.tap(find.text('Tester et enregistrer'));
    await t.pumpAndSettle();
    expect(find.text('Jeton administrateur refusé par le service.'), findsOneWidget);
    expect(s.valeurs, isEmpty);
    code = 200;
    await t.tap(find.text('Tester et enregistrer'));
    await t.pumpAndSettle();
    expect(connecte, true);
    expect(s.valeurs[cleJeton], 'secret');
  });

  testWidgets('Réglages : le champ jeton est masqué ; oublier retire le jeton', (t) async {
    grand(t);
    final s = StockageMemoire()..valeurs.addAll({cleAdresse: 'https://a.b', cleJeton: 'x'});
    final session = Session(s);
    await session.charger();
    await t.pumpWidget(_app(ReglagesEcran(session: session, surConnecte: () {})));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(find.byType(TextField).at(1)).obscureText, true);
    await t.ensureVisible(find.text('Oublier le jeton sur ce téléphone'));
    await t.tap(find.text('Oublier le jeton sur ce téléphone'));
    await t.pumpAndSettle();
    expect(s.valeurs, isEmpty);
  });

  testWidgets('Serveur : sections, heures de Paris, « indisponible » pour les sources nulles', (t) async {
    grand(t);
    final faux = Faux({'GET /api/admin/serveur': (_) => json200(fixture('serveur'))});
    await t.pumpWidget(_app(ServeurEcran(client: faux.client())));
    await t.pumpAndSettle();
    expect(find.text('Matchs en direct'), findsOneWidget);
    expect(find.text('En panne'), findsOneWidget);
    expect(find.text('Une tâche est en panne'), findsOneWidget);
    expect(find.textContaining('Dernier passage : 08/12 13:00'), findsOneWidget);
    expect(find.text('Le quota d’appels API-Football est atteint.'), findsWidgets);
    expect(find.textContaining('pas disponible'), findsOneWidget);
    expect(find.text('Page lente'), findsOneWidget);
    expect(find.text('08/12 10:30'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    final nulles = Faux({'GET /api/admin/serveur': (_) => json200(fixture('serveur_sources_nulles'))});
    await t.pumpWidget(_app(ServeurEcran(client: nulles.client())));
    await t.pumpAndSettle();
    expect(find.text('Information indisponible.'), findsNWidgets(4));
  });

  testWidgets('Ligues : actives / non actives, désactiver demande confirmation, 503 index -> Réessayer', (t) async {
    grand(t);
    final appels = <String>[];
    var actifs = true;
    final faux = Faux({
      'GET /api/admin/ligues': (_) => json200(jsonEncode({'ligues': [{'ligue': 62, 'nom': 'Ligue 2', 'actif': actifs, 'saisons_connues': [2025], 'saisons_chargees': [2025]}]})),
      'POST /api/admin/ligues/62/desactiver': (r) {
        appels.add(r.url.path);
        actifs = false;
        return json200('{"ligue": 62, "actif": false, "change": true}');
      },
    });
    await t.pumpWidget(_app(LiguesEcran(client: faux.client())));
    await t.pumpAndSettle();
    expect(find.text('ligue suivie'), findsOneWidget);
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(find.textContaining('Rien n’est supprimé'), findsOneWidget);
    expect(appels, isEmpty); // pas d'appel avant confirmation
    await t.tap(find.text('Arrêter le suivi'));
    await t.pumpAndSettle();
    expect(appels, ['/api/admin/ligues/62/desactiver']);
    expect(find.text('non suivies'), findsOneWidget);
    expect(find.text('Aucune ligue ne correspond.'), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    final enPreparation = Faux({'GET /api/admin/ligues': (_) => erreur(503, 'index en préparation, réessayer')});
    await t.pumpWidget(_app(LiguesEcran(client: enPreparation.client())));
    await t.pumpAndSettle();
    expect(find.text('Réessayer'), findsOneWidget);
  });

  testWidgets('Ligues : liste vide -> message', (t) async {
    grand(t);
    final faux = Faux({'GET /api/admin/ligues': (_) => json200('{"ligues": []}')});
    await t.pumpWidget(_app(LiguesEcran(client: faux.client())));
    await t.pumpAndSettle();
    expect(find.text('Aucune ligue dans le registre.'), findsOneWidget);
  });

  group('Synchronisation', () {
    Faux serveur({bool depasse = false, int lancements = 0, List<String>? journal}) {
      var etat = 'en_cours';
      return Faux({
        'GET /api/admin/synchros': (_) => json200('{"synchros": []}'),
        'GET /api/admin/ligues/40/synchro/estimation': (r) => json200(jsonEncode({'appels_min': 43, 'appels_max': 70, 'saisons': [2023], 'plafond': 50, 'depasse': depasse})),
        'POST /api/admin/ligues/40/synchro': (r) {
          journal?.add('lancement ${r.body}');
          return http.Response(fixture('synchro'), 202);
        },
        'GET /api/admin/synchros/7': (_) => json200(jsonEncode({'id': 7, 'ligue': 40, 'saisons': [2023], 'etat': etat, 'avancement': {'fait': 3, 'total': 8}, 'appels': 20})),
        'POST /api/admin/synchros/7/annuler': (_) {
          journal?.add('annulation');
          etat = 'annulee';
          return json200('{}');
        },
        'PUT /api/admin/reglages/plafond-synchro': (r) {
          journal?.add('plafond ${r.body}');
          return json200('{}');
        },
      });
    }

    testWidgets('estimation affichée ; Lancer exige la confirmation ; double appui = un seul envoi', (t) async {
    grand(t);
      final journal = <String>[];
      final faux = serveur(journal: journal);
      await t.pumpWidget(MaterialApp(home: SynchroEcran(client: faux.client(), ligue: _ligue40, periodeSondage: const Duration(milliseconds: 100))));
      await t.pumpAndSettle();
      expect(find.textContaining('de 43 à 70 appels'), findsOneWidget);
      final lancer = find.widgetWithText(FilledButton, 'Lancer le chargement');
      expect(t.widget<FilledButton>(lancer).onPressed, isNull);
      await t.tap(find.byType(CheckboxListTile));
      await t.pump();
      await t.tap(lancer);
      await t.tap(lancer, warnIfMissed: false);
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(journal.where((j) => j.startsWith('lancement')).length, 1);
      expect(find.textContaining('Chargement lancé'), findsOneWidget); // retour visible après le lancement
      expect(find.widgetWithText(FilledButton, 'Chargement en cours'), findsOneWidget);
      expect(journal.first, 'lancement ${jsonEncode({'saisons': 'toutes', 'confirmer': true})}');
      await t.pump(const Duration(milliseconds: 250));
      expect(find.textContaining('3 étapes terminées sur 8'), findsOneWidget);
      // annulation
      await t.tap(find.text('Annuler le chargement'));
      await t.pump(const Duration(milliseconds: 50));
      await t.pump(const Duration(milliseconds: 300));
      expect(journal, contains('annulation'));
      expect(find.text('Annulée'), findsOneWidget);
      // le sondage s'arrête à la fin de la tâche : plus aucune lecture ensuite
      final avant = faux.vues.length;
      await t.pump(const Duration(milliseconds: 500));
      expect(faux.vues.length, avant);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('plafond dépassé : Lancer désactivé, plafond réglable', (t) async {
    grand(t);
      final journal = <String>[];
      final faux = serveur(depasse: true, journal: journal);
      await t.pumpWidget(MaterialApp(home: SynchroEcran(client: faux.client(), ligue: _ligue40)));
      await t.pumpAndSettle();
      expect(find.textContaining('Au-dessus de la limite'), findsOneWidget);
      expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Lancer le chargement')).onPressed, isNull);
      await t.enterText(find.widgetWithText(TextField, 'Nouvelle limite (1 à 100 000)'), '5000');
      await t.tap(find.text('Régler'));
      await t.pumpAndSettle();
      expect(journal, ['plafond ${jsonEncode({'appels': 5000})}']);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('409 synchro déjà en cours : bascule sur la synchro en cours, cause affichée', (t) async {
    grand(t);
      var lance = false;
      final faux = Faux({
        'GET /api/admin/synchros': (_) => json200(lance ? '{"synchros": [${fixture('synchro')}]}' : '{"synchros": []}'),
        'GET /api/admin/ligues/40/synchro/estimation': (_) => json200(fixture('estimation')),
        'GET /api/admin/synchros/7': (_) => json200(fixture('synchro')),
        'POST /api/admin/ligues/40/synchro': (_) {
          lance = true;
          return erreur(409, 'une synchronisation est déjà en cours sur la ligue 40');
        },
      });
      await t.pumpWidget(MaterialApp(home: SynchroEcran(client: faux.client(), ligue: _ligue40)));
      await t.pumpAndSettle();
      await t.tap(find.byType(CheckboxListTile));
      await t.pump();
      await t.tap(find.widgetWithText(FilledButton, 'Lancer le chargement'));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.textContaining('déjà en cours'), findsWidgets);
      expect(find.text('Impossible de continuer'), findsNothing); // le 409 n'est pas présenté comme une erreur
      expect(find.text('Chargement en cours'), findsWidgets);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('le sondage est arrêté quand l écran est fermé', (t) async {
    grand(t);
      final faux = serveur();
      await t.pumpWidget(MaterialApp(home: SynchroEcran(client: faux.client(), ligue: _ligue40, periodeSondage: const Duration(milliseconds: 100))));
      await t.pumpAndSettle();
      await t.tap(find.byType(CheckboxListTile));
      await t.pump();
      await t.tap(find.widgetWithText(FilledButton, 'Lancer le chargement'));
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpWidget(const SizedBox());
      final avant = faux.vues.length;
      await t.pump(const Duration(milliseconds: 500));
      expect(faux.vues.length, avant);
    });
  });

  group('Suivi', () {
    Faux faux() => Faux({
          'GET /api/admin/suivi/direct': (_) => json200('{"visiteurs": 12, "requetes_par_s": 5.0, "erreurs": 0, "p95_ms": 120, "par_minute": [1,2,3,4,5]}'),
          'GET /api/admin/suivi/pages': (_) => json200('{"pages": [{"chemin": "/match/1", "requetes": 9}]}'),
          'GET /api/admin/suivi/suspects': (_) => json200(fixture('suspects')),
          'GET /api/admin/suivi/flux': (_) => json200('{"flux": []}'),
          'POST /api/admin/liste-noire/bloquer': (_) => json200(fixture('liste_noire')),
          'GET /api/admin/liste-noire': (_) => json200(fixture('liste_noire')),
          'POST /api/admin/liste-noire/debloquer': (_) => json200('{"entrees": []}'),
        });

    testWidgets('vue direct affichée ; période relue ; suspects : confirmation puis blocage', (t) async {
    grand(t);
      final f = faux();
      await t.pumpWidget(_app(SuiviEcran(client: f.client(), periodeFlux: const Duration(milliseconds: 100))));
      await t.pumpAndSettle();
      expect(find.text('300'), findsOneWidget);
      await t.tap(find.text('Pages vues'));
      await t.pumpAndSettle();
      expect(find.text('/match/1'), findsOneWidget);
      expect(f.vues.last.url.queryParameters['periode'], '24h');
      await t.tap(find.text('Suspects'));
      await t.pumpAndSettle();
      expect(find.textContaining('balayage de pages'), findsOneWidget);
      await t.tap(find.text('Bloquer ce visiteur'));
      await t.pumpAndSettle();
      expect(f.vues.where((r) => r.method == 'POST'), isEmpty); // pas d'appel avant confirmation
      await t.tap(find.widgetWithText(FilledButton, 'Bloquer'));
      await t.pumpAndSettle();
      final post = f.vues.firstWhere((r) => r.method == 'POST');
      expect(jsonDecode(post.body)['type'], 'visiteur');
      expect(jsonDecode(post.body)['valeur'], '9e5ccb05');
      expect(find.text('Aucun suspect sur la période : tout est normal.'), findsOneWidget);
    });

    testWidgets('flux relu périodiquement, arrêté à la fermeture', (t) async {
    grand(t);
      final f = faux();
      await t.pumpWidget(_app(SuiviEcran(client: f.client(), periodeFlux: const Duration(milliseconds: 100))));
      await t.pumpAndSettle();
      await t.tap(find.text('Flux en direct'));
      await t.pump(const Duration(milliseconds: 450));
      final n = f.vues.where((r) => r.url.path.endsWith('/flux')).length;
      expect(n, greaterThanOrEqualTo(3));
      await t.pumpWidget(const SizedBox());
      final avant = f.vues.length;
      await t.pump(const Duration(milliseconds: 500));
      expect(f.vues.length, avant);
    });

    testWidgets('liste noire : lister, débloquer', (t) async {
    grand(t);
      final f = faux();
      await t.pumpWidget(_app(SuiviEcran(client: f.client())));
      await t.pumpAndSettle();
      await t.tap(find.text('Liste noire (clients bloqués)'));
      await t.pumpAndSettle();
      expect(find.text('Robot (agent) : GPTBot'), findsOneWidget);
      await t.tap(find.byTooltip('Débloquer'));
      await t.pumpAndSettle();
      expect(f.vues.any((r) => r.url.path.endsWith('/debloquer')), true);
    });

    testWidgets('refus du serveur (400) affiché sans planter', (t) async {
    grand(t);
      final f = Faux({'GET /api/admin/suivi/direct': (_) => erreur(400, 'période illisible')});
      await t.pumpWidget(_app(SuiviEcran(client: f.client())));
      await t.pumpAndSettle();
      expect(find.text('période illisible'), findsOneWidget);
    });
  });

  testWidgets('porte : verrou refusé -> écran verrouillé ; accepté -> coque', (t) async {
    grand(t);
    final session = Session(StockageMemoire()..valeurs.addAll({cleAdresse: 'https://a.b', cleJeton: 'x'}));
    await t.pumpWidget(MaterialApp(home: PorteAdmin(session: session, porte: PorteVerrou(_Verrou(false)))));
    await t.pumpAndSettle();
    expect(find.text('Application verrouillée'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(home: PorteAdmin(session: session, porte: PorteVerrou(_Verrou(true)))));
    await t.pumpAndSettle();
    expect(find.text('Application verrouillée'), findsNothing);
  });

  testWidgets('porte : cycle de vie — inactive/courte pause ignorés ; longue pause = une seule demande', (t) async {
    grand(t);
    final session = Session(StockageMemoire()..valeurs.addAll({cleAdresse: 'https://a.b', cleJeton: 'x'}));
    var h = DateTime(2026, 12, 8, 12);
    final v = _Compte();
    final porte = PorteVerrou(v, maintenant: () => h, grace: Duration.zero);
    await t.pumpWidget(MaterialApp(home: PorteAdmin(session: session, porte: porte)));
    await t.pumpAndSettle();
    expect(v.demandes, 1);
    final b = t.binding;
    b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(v.demandes, 1);
    b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    b.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    h = h.add(const Duration(seconds: 10));
    b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(v.demandes, 1); // 10 s : pas de reverrouillage
    b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    b.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    h = h.add(const Duration(seconds: 45));
    b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(v.demandes, 2); // vrai retour après 45 s : une demande
    b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    b.handleAppLifecycleStateChanged(AppLifecycleState.resumed); // reprise causée par la boîte système
    await t.pumpAndSettle();
    expect(v.demandes, 2); // aucune boucle
  });
}

class _Compte implements Verrou {
  int demandes = 0;
  @override
  Future<bool> disponible() async => true;
  @override
  Future<bool> authentifier() async {
    demandes++;
    return true;
  }
}

class _Verrou implements Verrou {
  final bool ok;
  _Verrou(this.ok);
  @override
  Future<bool> disponible() async => true;
  @override
  Future<bool> authentifier() async => ok;
}
