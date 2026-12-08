import 'package:flutter/material.dart';

import '../models/erreur_admin.dart';
import '../models/ligue.dart';
import '../services/admin_client.dart';
import '../services/heure_paris.dart';
import '../widgets/charge.dart';
import 'synchro_ecran.dart';

class LiguesEcran extends StatelessWidget {
  final AdminClient client;
  const LiguesEcran({super.key, required this.client});

  @override
  Widget build(BuildContext context) => Charge<List<Ligue>>(chargeur: client.ligues, contenu: (c, l) => _Liste(client: client, ligues: l));
}

class _Liste extends StatefulWidget {
  final AdminClient client;
  final List<Ligue> ligues;
  const _Liste({required this.client, required this.ligues});

  @override
  State<_Liste> createState() => _ListeEtat();
}

class _ListeEtat extends State<_Liste> {
  late List<Ligue> _ligues = widget.ligues;
  final Set<int> _occupees = {};

  Future<void> _basculer(Ligue l, bool actif) async {
    if (!actif) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Désactiver ${l.nom} ?'),
          content: const Text('Le service ne chargera plus rien pour cette ligue. Les données déjà enregistrées ne sont jamais supprimées.'),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Désactiver'))],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _occupees.add(l.ligue));
    try {
      if (actif) {
        await widget.client.activer(l.ligue);
      } else {
        await widget.client.desactiver(l.ligue);
      }
      final nouvelles = await widget.client.ligues();
      if (mounted) setState(() => _ligues = nouvelles);
    } on ErreurAdmin catch (e) {
      if (mounted) messageBas(context, '$e');
    } finally {
      if (mounted) setState(() => _occupees.remove(l.ligue));
    }
  }

  Widget _ligne(Ligue l) => ListTile(
        title: Text(l.nom),
        subtitle: Text('${l.saisonsChargees.length} saison(s) chargée(s) sur ${l.saisonsConnues.length}'
            '${l.derniereSynchro != null ? '\ndernière synchro : ${formaterInstant(l.derniereSynchro)}' : ''}'),
        isThreeLine: l.derniereSynchro != null,
        onTap: l.actif ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SynchroEcran(client: widget.client, ligue: l))) : null,
        trailing: Switch(value: l.actif, onChanged: _occupees.contains(l.ligue) ? null : (v) => _basculer(l, v)),
      );

  @override
  Widget build(BuildContext context) {
    final actives = _ligues.where((l) => l.actif).toList();
    final inactives = _ligues.where((l) => !l.actif).toList();
    if (_ligues.isEmpty) return ListView(children: const [Padding(padding: EdgeInsets.all(24), child: Text('Aucune ligue dans le registre.'))]);
    return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('Actives (${actives.length})', style: const TextStyle(fontWeight: FontWeight.bold))),
      for (final l in actives) _ligne(l),
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('Non actives (${inactives.length})', style: const TextStyle(fontWeight: FontWeight.bold))),
      for (final l in inactives) _ligne(l),
    ]);
  }
}
