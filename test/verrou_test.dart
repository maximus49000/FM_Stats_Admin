import 'package:fm_stats_admin/services/verrou.dart';
import 'package:flutter_test/flutter_test.dart';

class _Faux implements Verrou {
  final bool dispo;
  final bool reponse;
  int demandes = 0;
  _Faux(this.dispo, this.reponse);
  @override
  Future<bool> disponible() async => dispo;
  @override
  Future<bool> authentifier() async {
    demandes++;
    return reponse;
  }
}

void main() {
  test('verrou actif : authentification demandée ; refusée -> reste fermé', () async {
    final v = _Faux(true, false);
    final p = PorteVerrou(v);
    expect(await p.ouvrir(actif: true), false);
    expect(v.demandes, 1);
  });
  test('verrou désactivé ou indisponible : ouvre sans demander', () async {
    final v = _Faux(true, false);
    expect(await PorteVerrou(v).ouvrir(actif: false), true);
    expect(v.demandes, 0);
    expect(await PorteVerrou(_Faux(false, false)).ouvrir(actif: true), true);
  });
  test('retour d arrière-plan : reverrouille après 30 s seulement', () async {
    var t = DateTime(2026, 12, 8, 12);
    final p = PorteVerrou(_Faux(true, true), maintenant: () => t);
    await p.ouvrir(actif: true);
    t = t.add(const Duration(seconds: 6)); // la grâce après succès est passée
    p.miseEnArrierePlan();
    t = t.add(const Duration(seconds: 20));
    expect(p.doitSeVerrouiller(), false);
    t = t.add(const Duration(seconds: 11));
    expect(p.doitSeVerrouiller(), true);
  });

  test('boucle : un vieux départ n est pas rejoué après l authentification', () async {
    var t = DateTime(2026, 12, 8, 12);
    final v = _Faux(true, true);
    final p = PorteVerrou(v, maintenant: () => t);
    await p.ouvrir(actif: true);
    t = t.add(const Duration(seconds: 6));
    p.miseEnArrierePlan();
    t = t.add(const Duration(minutes: 5));
    expect(p.doitSeVerrouiller(), true);
    await p.ouvrir(actif: true); // nouvelle authentification réussie
    expect(v.demandes, 2);
    expect(p.doitSeVerrouiller(), false); // le départ ancien est effacé : pas de relance
  });
  test('pause/reprise provoquées par la boîte d empreinte ignorées (en cours, puis grâce)', () async {
    var t = DateTime(2026, 12, 8, 12);
    late PorteVerrou p;
    final v = _Pendant(() {
      p.miseEnArrierePlan(); // la boîte système met l'appli en pause pendant l'authentification
      expect(p.doitSeVerrouiller(), false);
    });
    p = PorteVerrou(v, maintenant: () => t);
    await p.ouvrir(actif: true);
    t = t.add(const Duration(seconds: 2));
    p.miseEnArrierePlan(); // pause tardive dans la période de grâce : ignorée
    t = t.add(const Duration(minutes: 10));
    expect(p.doitSeVerrouiller(), false);
    // un vrai départ après la grâce, lui, compte
    p.miseEnArrierePlan();
    t = t.add(const Duration(seconds: 40));
    expect(p.doitSeVerrouiller(), true);
  });
  test('échec : une seule demande, pas de relance automatique ; double appel concurrent = une demande', () async {
    final v = _Faux(true, false);
    final p = PorteVerrou(v);
    final a = p.ouvrir(actif: true);
    final b = p.ouvrir(actif: true);
    await Future.wait([a, b]);
    expect(v.demandes, 1);
    expect(p.deverrouille, false);
    p.miseEnArrierePlan();
    expect(p.doitSeVerrouiller(), false); // verrouillé : rien à reverrouiller, pas de relance
  });
  test('inactive n est jamais un départ : seul paused compte (le garde est dans l écran)', () {
    final p = PorteVerrou(_Faux(true, true));
    expect(p.doitSeVerrouiller(), false);
  });
}

class _Pendant implements Verrou {
  final void Function() pendant;
  _Pendant(this.pendant);
  @override
  Future<bool> disponible() async => true;
  @override
  Future<bool> authentifier() async {
    pendant();
    return true;
  }
}
