import 'package:fm_stats_admin/models/erreur_admin.dart';
import 'package:fm_stats_admin/services/connexion.dart';
import 'package:fm_stats_admin/services/stockage_securise.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('adresse : https imposé, schéma complété, / final retiré, localhost admis en http', () {
    expect(normaliserAdresse('service.exemple.test/').toString(), 'https://service.exemple.test');
    expect(normaliserAdresse('  https://a.b/x/ ').toString(), 'https://a.b/x');
    expect(normaliserAdresse('http://localhost:8080').toString(), 'http://localhost:8080');
    expect(() => normaliserAdresse('http://service.exemple.test'), throwsA(isA<ErreurAdmin>()));
    expect(() => normaliserAdresse(''), throwsA(isA<ErreurAdmin>()));
  });

  test('ping 200 : adresse et jeton enregistrés (espaces du jeton retirés)', () async {
    final s = StockageMemoire();
    String? recu;
    final session = Session(s, http: MockClient((r) async {
      recu = r.headers['Authorization'];
      return http.Response('{"admin": true}', 200);
    }));
    await session.connecter('service.exemple.test', '  abc \n');
    expect(recu, 'Bearer abc');
    expect(s.valeurs[cleJeton], 'abc');
    expect(s.valeurs[cleAdresse], 'https://service.exemple.test');
    expect(session.connectee, true);
  });

  test('ping 401 : rien n est enregistré', () async {
    final s = StockageMemoire();
    final session = Session(s, http: MockClient((_) async => http.Response('refus', 401)));
    await expectLater(session.connecter('service.exemple.test', 'mauvais'), throwsA(isA<ErreurAdmin>()));
    expect(s.valeurs, isEmpty);
    expect(session.connectee, false);
  });

  test('charger reprend le stockage ; oublier efface les deux valeurs', () async {
    final s = StockageMemoire()..valeurs.addAll({cleAdresse: 'https://a.b', cleJeton: 'x'});
    final session = Session(s);
    await session.charger();
    expect(session.connectee, true);
    await session.oublier();
    expect(s.valeurs, isEmpty);
    expect(session.connectee, false);
  });

  test('verrou actif par défaut, désactivable', () async {
    final session = Session(StockageMemoire());
    expect(await session.verrouActif(), true);
    await session.regler(cleVerrou, false);
    expect(await session.verrouActif(), false);
  });
}
