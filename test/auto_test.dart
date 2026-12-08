import 'dart:convert';

import 'package:fm_stats_admin/models/auto.dart';
import 'package:fm_stats_admin/screens/auto_ecran.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

const _est = '{"portee":"ligue","saisons":3,"appels_ia":3,"sautees":2,"ligues":1,"plafond":300,"depasse":false,"indisponible":null,"active":false}';

String _tache(String etat, int fait) =>
    '{"id":7,"portee":"ligue","etat":"$etat","fait":$fait,"total":3,"sures":${fait > 0 ? fait - 1 : 0},"doutes":${fait > 0 ? 1 : 0},"sautees":2,"echecs":[],"erreur":null}';

void grand(WidgetTester t) {
  t.view.physicalSize = const Size(3000, 2400);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
}

void main() {
  group('Auto', () {
    testWidgets('estimation affichée, confirmation, suivi puis bilan', (t) async {
      grand(t);
      var lu = 0;
      final faux = Faux({
        'GET /api/admin/categories/auto': (_) => json200('{"taches": [], "plafond": 300}'),
        'POST /api/admin/categories/auto/estimation': (_) => json200(_est),
        'POST /api/admin/categories/auto': (r) {
          expect(jsonDecode(r.body)['confirmer'], true);
          return json200(_tache('en_cours', 0));
        },
        'GET /api/admin/categories/auto/7': (_) => json200(_tache(++lu < 2 ? 'en_cours' : 'terminee', lu < 2 ? 1 : 3)),
      });
      await t.pumpWidget(MaterialApp(home: AutoEcran(client: faux.client(), demande: const DemandeAuto.ligue(40), titre: 'Championship', periodeSondage: const Duration(milliseconds: 100))));
      await t.pumpAndSettle();
      expect(find.text('3'), findsWidgets);
      await t.tap(find.widgetWithText(FilledButton, 'Lancer Auto'));
      await t.pumpAndSettle();
      expect(find.text('Lancer Auto ?'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Lancer'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Terminée'), findsOneWidget);
      expect(find.text('3 / 3'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('IA indisponible : message et bouton désactivé', (t) async {
      grand(t);
      final faux = Faux({
        'GET /api/admin/categories/auto': (_) => json200('{"taches": [], "plafond": 300}'),
        'POST /api/admin/categories/auto/estimation': (_) => json200(_est.replaceAll('"indisponible":null', '"indisponible":"jeton absent"')),
      });
      await t.pumpWidget(MaterialApp(home: AutoEcran(client: faux.client(), demande: const DemandeAuto.globale(), titre: 'toute la base')));
      await t.pumpAndSettle();
      expect(find.textContaining('jeton absent'), findsOneWidget);
      expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Lancer Auto')).onPressed, isNull);
    });

    testWidgets('une tâche déjà en cours est reprise à l ouverture, et peut être arrêtée', (t) async {
      grand(t);
      final faux = Faux({
        'GET /api/admin/categories/auto': (_) => json200('{"taches": [${_tache('en_cours', 1)}], "plafond": 300}'),
        'POST /api/admin/categories/auto/estimation': (_) => json200(_est.replaceAll('"active":false', '"active":true')),
        'GET /api/admin/categories/auto/7': (_) => json200(_tache('en_cours', 1)),
        'POST /api/admin/categories/auto/7/annuler': (_) => json200(_tache('en_cours', 1)),
      });
      await t.pumpWidget(MaterialApp(home: AutoEcran(client: faux.client(), demande: const DemandeAuto.ligue(40), titre: 'Championship', periodeSondage: const Duration(milliseconds: 100))));
      await t.pumpAndSettle(const Duration(milliseconds: 50));
      expect(find.text('En cours'), findsOneWidget);
      await t.tap(find.text('Arrêter après la saison en cours'));
      await t.pump();
      expect(faux.vues.any((r) => r.url.path.endsWith('/annuler')), true);
      await t.pumpWidget(const SizedBox());
    });
  });
}
