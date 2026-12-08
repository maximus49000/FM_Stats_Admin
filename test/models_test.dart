import 'dart:convert';

import 'package:fm_stats_admin/models/estimation.dart';
import 'package:fm_stats_admin/models/etat_serveur.dart';
import 'package:fm_stats_admin/models/ligue.dart';
import 'package:fm_stats_admin/models/synchro.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

void main() {
  test('les ligues réelles s analysent ; nom vide remplacé ; saisons absentes tolérées', () {
    final l = (jsonDecode(fixture('ligues'))['ligues'] as List).map((e) => Ligue.fromJson(e)).toList();
    expect(l.length, 3);
    expect(l[0].saisonsChargees, [2025, 2026]);
    expect(l[1].derniereSynchro, '01/12 11:00');
    expect(l[2].nom, 'Ligue 99');
    expect(l[2].actif, false);
    expect(Ligue.fromJson({'ligue': 1, 'nom': 'x', 'actif': true}).saisonsConnues, isEmpty);
  });

  test('derniere_synchro en objet donne un texte, pas un plantage', () {
    expect(Ligue.fromJson({'ligue': 1, 'nom': 'x', 'actif': true, 'derniere_synchro': {'instant': 1796731200.8130405, 'etat': 'terminee'}}).derniereSynchro, '08/12 13:00 · terminee');
  });

  test('estimation et synchro', () {
    final e = Estimation.fromJson(jsonDecode(fixture('estimation')));
    expect([e.appelsMin, e.appelsMax, e.plafond, e.depasse], [43, 70, 3000, false]);
    final s = Synchro.fromJson(jsonDecode(fixture('synchro')));
    expect([s.id, s.fait, s.total, s.appels, s.estActive, s.attente], [7, 2, 8, 14, true, 'match en cours']);
    expect(Synchro.fromJson({'id': 1, 'etat': 'quelconque'}).estActive, false);
    expect(Synchro.fromJson({'id': 1, 'etat': 'en_attente'}).estActive, true);
  });

  test('état du serveur : sections nulles sans exception', () {
    final e = EtatServeur.fromJson(jsonDecode(fixture('serveur_sources_nulles')));
    expect([e.taches, e.ressources, e.quotas, e.incidents, e.retoursArriere], everyElement(isNull));
    expect(e.retoursArriereDisponibles, false);
    final p = EtatServeur.fromJson(jsonDecode(fixture('serveur')));
    expect(p.taches!.length, 2);
    expect(p.taches![1].derniereErreur, 'quota');
    expect(p.ressources!['memoire_mo'], 512);
  });
}
