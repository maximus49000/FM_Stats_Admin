import 'package:flutter/material.dart';

import '../models/etat_serveur.dart';
import '../services/admin_client.dart';
import '../services/heure_paris.dart';
import '../widgets/charge.dart';

class ServeurEcran extends StatelessWidget {
  final AdminClient client;
  const ServeurEcran({super.key, required this.client});

  @override
  Widget build(BuildContext context) => Charge<EtatServeur>(chargeur: client.serveur, contenu: (c, e) => _Contenu(e));
}

class _Contenu extends StatelessWidget {
  final EtatServeur e;
  const _Contenu(this.e);

  Widget _titre(String t) => Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)));
  Widget _indisponible() => const ListTile(dense: true, title: Text('indisponible'));

  List<Widget> _paires(Map<String, dynamic> m) => [for (final k in m.entries) ListTile(dense: true, title: Text(k.key), trailing: Text('${k.value}'))];

  @override
  Widget build(BuildContext context) {
    return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
      _titre('Tâches en fond'),
      if (e.taches == null) _indisponible(),
      if (e.taches != null && e.taches!.isEmpty) const ListTile(dense: true, title: Text('aucune')),
      for (final t in e.taches ?? const <TacheServeur>[])
        ListTile(
          title: Text('${t.nom} — ${t.etat}'),
          subtitle: Text([
            if (t.derniereExecution != null) 'dernière exécution ${formaterInstant(t.derniereExecution)}',
            if (t.avancement != null) 'avancement ${t.avancement}',
            if (t.derniereErreur != null) 'erreur : ${t.derniereErreur}',
          ].join('\n')),
          isThreeLine: t.derniereErreur != null,
        ),
      _titre('Ressources'),
      if (e.ressources == null) _indisponible() else ..._paires(e.ressources!),
      _titre('Quotas API-Football'),
      if (e.quotas == null) _indisponible() else ..._paires(e.quotas!),
      _titre('Version'),
      if (e.version == null) _indisponible() else ..._paires(e.version!),
      _titre('Retours arrière'),
      if (!e.retoursArriereDisponibles) const ListTile(dense: true, title: Text('non disponible (le service ne lit pas le journal de déploiement)')),
      for (final r in e.retoursArriere ?? const []) ListTile(dense: true, title: Text('$r')),
      _titre('Incidents'),
      if (e.incidents == null) _indisponible(),
      if (e.incidents != null && e.incidents!.isEmpty) const ListTile(dense: true, title: Text('aucun')),
      for (final i in e.incidents ?? const <Incident>[]) ListTile(dense: true, title: Text('${i.type} — ${formaterInstant(i.instant)}'), subtitle: Text(i.detail)),
    ]);
  }
}
