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
  test('retour d arrière-plan : reverrouille après 60 s seulement', () async {
    var t = DateTime(2026, 12, 8, 12);
    final p = PorteVerrou(_Faux(true, true), maintenant: () => t);
    await p.ouvrir(actif: true);
    p.miseEnArrierePlan();
    t = t.add(const Duration(seconds: 30));
    expect(p.doitSeVerrouiller(), false);
    t = t.add(const Duration(seconds: 31));
    expect(p.doitSeVerrouiller(), true);
  });
}
