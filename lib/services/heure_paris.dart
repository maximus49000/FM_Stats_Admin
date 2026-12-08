/// Heure de Paris (CET/CEST) sans dépendance : l'été commence le dernier dimanche de mars à 01:00 UTC et finit le dernier dimanche d'octobre à 01:00 UTC.
DateTime _dernierDimanche(int annee, int mois) {
  var d = DateTime.utc(annee, mois + 1, 0, 1);
  while (d.weekday != DateTime.sunday) {
    d = d.subtract(const Duration(days: 1));
  }
  return d;
}

DateTime versParis(DateTime utc) {
  final u = utc.toUtc();
  final debut = _dernierDimanche(u.year, 3);
  final fin = _dernierDimanche(u.year, 10);
  final ete = !u.isBefore(debut) && u.isBefore(fin);
  return u.add(Duration(hours: ete ? 2 : 1));
}

String _deux(int n) => n.toString().padLeft(2, '0');

/// « 08/12 14:05 » en heure de Paris ; texte inchangé s'il n'est pas une date ISO ; vide si absent.
/// Un horodatage Unix (secondes) est aussi accepté.
String formaterInstant(Object? v) {
  if (v == null) return '';
  DateTime? d;
  if (v is num) {
    d = DateTime.fromMillisecondsSinceEpoch((v * 1000).round(), isUtc: true);
  } else {
    final t = '$v';
    final epoch = double.tryParse(t);
    if (epoch != null && epoch > 1e8) return formaterInstant(epoch);
    d = DateTime.tryParse(t);
    if (d != null && !t.endsWith('Z') && !RegExp(r'[+-]\d\d:?\d\d$').hasMatch(t)) d = DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second);
    if (d == null) return t;
  }
  final p = versParis(d);
  return '${_deux(p.day)}/${_deux(p.month)} ${_deux(p.hour)}:${_deux(p.minute)}';
}
