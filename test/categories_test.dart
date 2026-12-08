import 'dart:convert';

import 'package:fm_stats_admin/models/categories.dart';
import 'package:fm_stats_admin/models/ligue.dart';
import 'package:fm_stats_admin/screens/catalogue_ecran.dart';
import 'package:fm_stats_admin/screens/ligues_ecran.dart';
import 'package:fm_stats_admin/screens/positions_ecran.dart';
import 'package:fm_stats_admin/screens/saison_positions_ecran.dart';
import 'package:fm_stats_admin/widgets/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

const _ligue = Ligue(ligue: 61, nom: 'Ligue 1', actif: true, saisonsConnues: [2023, 2024, 2025], saisonsChargees: [2025]);

String _catalogue() => jsonEncode({
      'items': [
        {'id': 'titre', 'libelle': 'Champion', 'couleur': '#00C88C'},
        {'id': 'ldc', 'libelle': 'Ligue des champions', 'couleur': '#4FA6E0'},
        {'id': 'releg', 'libelle': 'Relégation', 'couleur': '#E74C3C'},
      ]
    });

void grand(WidgetTester t) {
  t.view.physicalSize = const Size(3000, 2400);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
}

Widget app(Widget w) => MaterialApp(theme: themeAdmin(), home: w);

void main() {
  group('modèle', () {
    test('verifierPlages : chevauchement, hors clubs, positions invalides, vide', () {
      CategorieSaison c(String id, int a, int b) => CategorieSaison(id: id, libelle: id, p1: a, p2: b);
      expect(verifierPlages([c('titre', 1, 1), c('ldc', 2, 4)], 18), isNull);
      expect(verifierPlages([c('titre', 1, 2), c('ldc', 2, 4)], 18), contains('position 2'));
      expect(verifierPlages([c('releg', 17, 21)], 18), contains('dépasse'));
      expect(verifierPlages([c('releg', 5, 4)], null), contains('invalides'));
      expect(verifierPlages([c('releg', 0, 1)], null), contains('invalides'));
      expect(verifierPlages([], null), isNotNull);
    });
    test('couleurs : hex vers couleur et retour ; texte illisible = gris', () {
      expect(hexDepuisCouleur(couleurDepuisHex('#e74c3c')), '#E74C3C');
      expect(couleurDepuisHex('rouge'), const Color(0xFF888888));
    });
    test('états en français', () {
      expect(libelleEtat('validee').texte, 'Validée');
      expect(libelleEtat('doute').texte, 'À vérifier');
      expect(libelleEtat('importee').texte, 'Importée, à valider');
      expect(libelleEtat(null).texte, 'Non définie');
    });
  });

  group('client', () {
    test('couleur et enregistrement : corps JSON exacts, erreur 400 lisible', () async {
      final faux = Faux({
        'POST /api/admin/categories/titre/couleur': (r) => json200('{"item": "titre", "couleur": "#112233", "change": true}'),
        'POST /api/admin/categories/ligues/61/2025': (r) => json200(jsonEncode({'categories': [], 'etat': {'etat': 'validee'}})),
        'POST /api/admin/categories/ligues/61/2024': (r) => erreur(400, 'la position 2 est dans deux catégories'),
      });
      final c = faux.client();
      await c.changerCouleur('titre', '#112233');
      expect(jsonDecode(faux.vues.last.body), {'couleur': '#112233'});
      final r = await c.enregistrerPositions(61, 2025, [const CategorieSaison(id: 'titre', libelle: 'x', p1: 1, p2: 1)], etat: 'validee', clubs: 18);
      expect(r.etat!.validee, true);
      expect(jsonDecode(faux.vues.last.body), {'categories': [{'id': 'titre', 'p1': 1, 'p2': 1, 'mis_en_avant': false}], 'etat': 'validee', 'clubs': 18});
      await expectLater(c.enregistrerPositions(61, 2024, [], etat: 'manuelle'), throwsA(predicate((e) => '$e'.contains('deux catégories'))));
      expect(jsonDecode(faux.vues.last.body).containsKey('clubs'), false);
    });
  });

  group('écrans', () {
    testWidgets('Catalogue : liste, choix d une couleur, envoi, rechargement', (t) async {
      grand(t);
      var couleur = '#E74C3C';
      final faux = Faux({
        'GET /api/admin/categories': (_) => json200(jsonEncode({'items': [
              {'id': 'titre', 'libelle': 'Champion', 'couleur': '#00C88C'},
              {'id': 'releg', 'libelle': 'Relégation', 'couleur': couleur},
            ]})),
        'POST /api/admin/categories/releg/couleur': (r) {
          couleur = jsonDecode(r.body)['couleur'] as String;
          return json200('{"item": "releg", "couleur": "$couleur", "change": true}');
        },
      });
      await t.pumpWidget(app(CatalogueEcran(client: faux.client())));
      await t.pumpAndSettle();
      expect(find.text('Champion'), findsOneWidget);
      expect(find.text('Relégation'), findsOneWidget);
      await t.tap(find.text('Relégation'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('couleur-#8E7FE0')));
      await t.pump();
      await t.tap(find.text('Appliquer à tous les championnats'));
      await t.pumpAndSettle();
      expect(couleur, '#8E7FE0');
      expect(find.textContaining('changée dans tous les championnats'), findsOneWidget);
      expect(find.text('#8E7FE0'), findsOneWidget); // la liste rechargée montre la nouvelle couleur
    });

    testWidgets('Catalogue : une couleur illisible bloque le bouton', (t) async {
      grand(t);
      final faux = Faux({'GET /api/admin/categories': (_) => json200(_catalogue())});
      await t.pumpWidget(app(CatalogueEcran(client: faux.client())));
      await t.pumpAndSettle();
      await t.tap(find.text('Champion'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'rouge');
      await t.pump();
      expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Appliquer à tous les championnats')).onPressed, isNull);
    });

    testWidgets('Positions : états des saisons, filtre « À traiter »', (t) async {
      grand(t);
      final faux = Faux({
        'GET /api/admin/categories/ligues/61': (_) => json200(jsonEncode({'ligue': '61', 'saisons': [
              {'saison': 2025, 'etat': 'validee', 'source': 'manuel', 'clubs': 18, 'nb_categories': 3},
              {'saison': 2024, 'etat': 'importee', 'source': 'regles_saison.py', 'clubs': 18, 'nb_categories': 4},
            ]})),
      });
      await t.pumpWidget(app(PositionsEcran(client: faux.client(), ligue: _ligue)));
      await t.pumpAndSettle();
      expect(find.text('2025-2026'), findsOneWidget);
      expect(find.text('Validée'), findsOneWidget);
      expect(find.text('Importée, à valider'), findsOneWidget);
      expect(find.text('Non définie'), findsOneWidget); // 2023 : aucune règle
      expect(find.text('1'), findsWidgets);
      await t.tap(find.text('À traiter'));
      await t.pumpAndSettle();
      expect(find.text('Validée'), findsNothing);
      expect(find.text('2024-2025'), findsOneWidget);
      expect(find.text('2023-2024'), findsOneWidget);
    });

    testWidgets('Saison : chevauchement refusé sans envoi ; saisie valide envoyée et validée ; refus du service affiché', (t) async {
      grand(t);
      final envois = <Map<String, dynamic>>[];
      var refuser = false;
      final faux = Faux({
        'GET /api/admin/categories': (_) => json200(_catalogue()),
        'GET /api/admin/categories/ligues/61/2025': (_) => json200(jsonEncode({'ligue': '61', 'saison': 2025, 'etat': {'etat': 'importee', 'source': 'x', 'clubs': 18}, 'categories': [
              {'id': 'titre', 'label': 'Champion', 'p1': 1, 'p2': 1, 'couleur': '#00C88C', 'mis_en_avant': false},
              {'id': 'ldc', 'label': 'Ligue des champions', 'p1': 2, 'p2': 3, 'couleur': '#4FA6E0', 'mis_en_avant': false},
            ]})),
        'POST /api/admin/categories/ligues/61/2025': (r) {
          if (refuser) return erreur(400, 'refus du service');
          envois.add(jsonDecode(r.body) as Map<String, dynamic>);
          return json200(jsonEncode({'ligue': '61', 'saison': 2025, 'categories': [], 'etat': {'etat': 'validee', 'clubs': 18}}));
        },
      });
      await t.pumpWidget(app(SaisonPositionsEcran(client: faux.client(), ligue: _ligue, saison: 2025)));
      await t.pumpAndSettle();
      expect(find.text('Importée, à valider'), findsOneWidget);
      expect(find.text('Champion'), findsWidgets);
      // on ajoute une catégorie qui chevauche (la suivante part de la place 4 ; on la ramène à 3)
      await t.tap(find.text('Ajouter une catégorie'));
      await t.pumpAndSettle();
      final champs = find.byType(TextField);
      await t.enterText(champs.at(5), '3'); // « De la place » de la 3e ligne
      await t.pump();
      await t.scrollUntilVisible(find.text('Enregistrer et valider'), 300, scrollable: find.byType(Scrollable).first);
      await t.tap(find.text('Enregistrer et valider'));
      await t.pumpAndSettle();
      expect(find.textContaining('dans deux catégories'), findsOneWidget);
      expect(envois, isEmpty);
      // on corrige : la 3e ligne part de la place 4
      await t.scrollUntilVisible(find.text('Ajouter une catégorie'), -300, scrollable: find.byType(Scrollable).first);
      await t.enterText(find.byType(TextField).at(5), '4');
      await t.enterText(find.byType(TextField).at(6), '4');
      await t.pump();
      await t.scrollUntilVisible(find.text('Enregistrer et valider'), 300, scrollable: find.byType(Scrollable).first);
      await t.tap(find.text('Enregistrer et valider'));
      await t.pumpAndSettle();
      expect(envois, hasLength(1));
      expect(envois.single['etat'], 'validee');
      expect(envois.single['clubs'], 18);
      expect((envois.single['categories'] as List).map((c) => [c['id'], c['p1'], c['p2']]).toList(), [['titre', 1, 1], ['ldc', 2, 3], ['titre', 4, 4]]);
      expect(find.text('Validée'), findsOneWidget);
      // le service peut refuser : le message s'affiche
      refuser = true;
      await t.scrollUntilVisible(find.text('Enregistrer sans valider'), 300, scrollable: find.byType(Scrollable).first);
      await t.tap(find.text('Enregistrer sans valider'));
      await t.pumpAndSettle();
      expect(find.textContaining('refus du service'), findsOneWidget);
    });
  });

  group('noms des ligues', () {
    String listeJson(bool nommees) => jsonEncode({'ligues': [
          {'ligue': 61, 'nom': 'Ligue 1', 'nom_origine': 'maitre', 'actif': true, 'saisons_connues': [2025], 'saisons_chargees': [2025]},
          {'ligue': 301, 'nom': nommees ? 'UAE Pro League' : null, 'nom_origine': nommees ? 'api' : null, 'pays': nommees ? 'United-Arab-Emirates' : null, 'actif': true, 'saisons_connues': [2025], 'saisons_chargees': [2025]},
        ]});

    testWidgets('Ligues sans nom : bandeau, chargement confirmé (1 appel), noms affichés', (t) async {
      grand(t);
      var nommees = false;
      final corps = <Map<String, dynamic>>[];
      final faux = Faux({
        'GET /api/admin/ligues': (_) => json200(listeJson(nommees)),
        'POST /api/admin/ligues/noms/charger': (r) {
          corps.add(jsonDecode(r.body) as Map<String, dynamic>);
          nommees = true;
          return json200('{"appels": 1, "trouvees": 900, "ajoutees": 1, "mises_a_jour": 0, "introuvables": ["999"]}');
        },
      });
      await t.pumpWidget(app(Scaffold(body: LiguesEcran(client: faux.client()))));
      await t.pumpAndSettle();
      expect(find.text('1 ligues sans nom'), findsOneWidget);
      expect(find.text('Ligue 301'), findsOneWidget);
      expect(find.textContaining('Nom inconnu'), findsOneWidget);
      await t.tap(find.text('Charger les noms des ligues'));
      await t.pumpAndSettle();
      expect(find.textContaining('1 appel API-Football'), findsOneWidget);       // la confirmation annonce le coût
      expect(corps, isEmpty);
      await t.tap(find.text('Charger (1 appel)'));
      await t.pumpAndSettle();
      expect(corps, [{'confirmer': true}]);
      expect(find.text('UAE Pro League'), findsOneWidget);
      expect(find.text('United-Arab-Emirates'), findsOneWidget);
      expect(find.textContaining('sans nom'), findsNothing);
      expect(find.textContaining('introuvables chez API-Football'), findsOneWidget);
    });

    testWidgets('Ligues : annuler la confirmation n envoie rien ; saisie d un nom à la main', (t) async {
      grand(t);
      var nom = '';
      final faux = Faux({
        'GET /api/admin/ligues': (_) => json200(listeJson(nom.isNotEmpty)),
        'POST /api/admin/ligues/301/nom': (r) {
          nom = (jsonDecode(r.body) as Map)['nom'] as String;
          return json200('{"ligue": "301", "change": true}');
        },
      });
      await t.pumpWidget(app(Scaffold(body: LiguesEcran(client: faux.client()))));
      await t.pumpAndSettle();
      await t.tap(find.text('Charger les noms des ligues'));
      await t.pumpAndSettle();
      await t.tap(find.text('Annuler'));
      await t.pumpAndSettle();
      expect(faux.vues.where((r) => r.method == 'POST'), isEmpty);
      await t.tap(find.text('Ligue 301'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, 'Pro League des Émirats');
      await t.tap(find.text('Enregistrer'));
      await t.pumpAndSettle();
      expect(nom, 'Pro League des Émirats');
    });

    testWidgets('Ligues : refus du service (quota) affiché', (t) async {
      grand(t);
      final faux = Faux({
        'GET /api/admin/ligues': (_) => json200(listeJson(false)),
        'POST /api/admin/ligues/noms/charger': (_) => erreur(503, 'quota API-Football : mode économe'),
      });
      await t.pumpWidget(app(Scaffold(body: LiguesEcran(client: faux.client()))));
      await t.pumpAndSettle();
      await t.tap(find.text('Charger les noms des ligues'));
      await t.pumpAndSettle();
      await t.tap(find.text('Charger (1 appel)'));
      await t.pumpAndSettle();
      expect(find.textContaining('mode économe'), findsOneWidget);
    });
  });
}
