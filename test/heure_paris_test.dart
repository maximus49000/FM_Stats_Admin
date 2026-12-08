import 'package:fm_stats_admin/services/heure_paris.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hiver UTC+1, été UTC+2, bascules du dernier dimanche', () {
    expect(formaterInstant('2026-12-08T12:00:00Z'), '08/12 13:00');
    expect(formaterInstant('2026-07-01T12:00:00Z'), '01/07 14:00');
    expect(formaterInstant('2026-03-29T00:59:00Z'), '29/03 01:59'); // veille du passage à l'heure d'été
    expect(formaterInstant('2026-03-29T01:00:00Z'), '29/03 03:00');
    expect(formaterInstant('2026-10-25T00:59:00Z'), '25/10 02:59');
    expect(formaterInstant('2026-10-25T01:00:00Z'), '25/10 02:00');
  });
  test('sans fuseau = UTC ; horodatage Unix ; texte libre et absent', () {
    expect(formaterInstant('2026-12-08T12:00:00'), '08/12 13:00');
    expect(formaterInstant(1796731200), '08/12 13:00');
    expect(formaterInstant('hier'), 'hier');
    expect(formaterInstant(null), '');
  });
}
