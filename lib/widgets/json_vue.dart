import 'package:flutter/material.dart';

/// Affiche sobrement un JSON de suivi dont la forme varie selon la vue : listes d'objets en lignes, objets en clé/valeur.
class JsonVue extends StatelessWidget {
  final Object? donnees;
  const JsonVue(this.donnees, {super.key});

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(12), children: _noeud(context, donnees, 0));

  List<Widget> _noeud(BuildContext context, Object? v, int niveau) {
    if (v is Map) {
      return [
        for (final e in v.entries)
          if (e.value is Map || e.value is List)
            ExpansionTile(
              key: PageStorageKey('${niveau}_${e.key}'),
              initiallyExpanded: niveau == 0,
              tilePadding: EdgeInsets.only(left: 8.0 * niveau),
              title: Text('${e.key}${e.value is List ? '  (${(e.value as List).length})' : ''}'),
              children: _noeud(context, e.value, niveau + 1),
            )
          else
            ListTile(dense: true, contentPadding: EdgeInsets.only(left: 8.0 * niveau + 16, right: 8), title: Text('${e.key}'), trailing: Text(_texte(e.value))),
      ];
    }
    if (v is List) {
      return [
        for (final e in v.take(200))
          if (e is Map && e.values.every((x) => x is! Map && x is! List))
            ListTile(dense: true, contentPadding: EdgeInsets.only(left: 8.0 * niveau + 16, right: 8), title: Text(e.entries.map((x) => '${x.key}: ${_texte(x.value)}').join(' · ')))
          else if (e is Map || e is List)
            ExpansionTile(title: const Text('…'), tilePadding: EdgeInsets.only(left: 8.0 * niveau), children: _noeud(context, e, niveau + 1))
          else
            ListTile(dense: true, contentPadding: EdgeInsets.only(left: 8.0 * niveau + 16), title: Text(_texte(e))),
      ];
    }
    return [ListTile(dense: true, title: Text(_texte(v)))];
  }

  String _texte(Object? v) => v == null ? '—' : (v is double ? v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 2) : '$v');
}
