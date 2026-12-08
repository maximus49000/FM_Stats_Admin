import 'package:flutter/material.dart';

import '../models/erreur_admin.dart';
import '../models/ligue.dart';
import '../services/admin_client.dart';
import '../widgets/charge.dart';
import '../widgets/ui.dart';
import 'catalogue_ecran.dart';
import 'positions_ecran.dart';
import 'synchro_ecran.dart';

class LiguesEcran extends StatelessWidget {
  final AdminClient client;
  const LiguesEcran({super.key, required this.client});

  @override
  Widget build(BuildContext context) => Charge<List<Ligue>>(chargeur: client.ligues, contenu: (c, l) => _Liste(client: client, ligues: l));
}

enum _Filtre { toutes, suivies, nonSuivies }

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
  _Filtre _filtre = _Filtre.suivies;
  String _recherche = '';

  Future<void> _basculer(Ligue l, bool actif) async {
    if (!actif) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Arrêter le suivi de ${l.nom} ?'),
          content: const Text('Le service ne chargera plus de nouvelles données pour cette ligue.\n\nRien n’est supprimé : tout ce qui est déjà enregistré reste en place, et vous pourrez la suivre à nouveau quand vous voulez.'),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Garder')), FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(120, 44)), onPressed: () => Navigator.pop(c, true), child: const Text('Arrêter le suivi'))],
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

  Widget _carte(Ligue l) {
    final connues = l.saisonsConnues.length;
    final part = connues == 0 ? 0.0 : l.saisonsChargees.length / connues;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Carte(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(l.nom, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            Text(l.actif ? 'Suivie' : 'Non suivie', style: TextStyle(color: l.actif ? vert : Colors.white54, fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            Switch(value: l.actif, onChanged: _occupees.contains(l.ligue) ? null : (v) => _basculer(l, v)),
          ]),
          if (connues > 0) ...[
            Text('${l.saisonsChargees.length} saisons sur $connues en base', style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: part, minHeight: 8, color: vert, backgroundColor: Colors.white12)),
          ] else
            const Text('Aucune saison enregistrée pour l’instant.', style: TextStyle(color: Colors.white70)),
          if (l.derniereSynchro != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Dernière synchronisation : ${l.derniereSynchro}', style: const TextStyle(color: Colors.white60, fontSize: 13))),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              if (l.actif && connues > 0)
                OutlinedButton.icon(
                  icon: const Icon(Icons.sync),
                  label: const Text('Charger des saisons'),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SynchroEcran(client: widget.client, ligue: l))),
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.format_list_numbered),
                label: const Text('Positions'),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PositionsEcran(client: widget.client, ligue: l))),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final suivies = _ligues.where((l) => l.actif).length;
    final q = _recherche.trim().toLowerCase();
    final affichees = _ligues.where((l) {
      if (_filtre == _Filtre.suivies && !l.actif) return false;
      if (_filtre == _Filtre.nonSuivies && l.actif) return false;
      return q.isEmpty || l.nom.toLowerCase().contains(q) || '${l.ligue}'.contains(q);
    }).toList()
      ..sort((a, b) => a.nom.compareTo(b.nom));
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      Carte(child: Row(children: [
        Expanded(child: Chiffre('$suivies', suivies > 1 ? 'ligues suivies' : 'ligue suivie', couleur: vert)),
        Expanded(child: Chiffre('${_ligues.length - suivies}', 'non suivies')),
      ])),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        icon: const Icon(Icons.palette_outlined),
        label: const Text('Catégories et couleurs'),
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CatalogueEcran(client: widget.client))),
      ),
      const SizedBox(height: 4),
      const Titre('Mes ligues', aide: 'Une ligue suivie est mise à jour automatiquement par le service.'),
      TextField(decoration: const InputDecoration(hintText: 'Rechercher une ligue', prefixIcon: Icon(Icons.search)), onChanged: (v) => setState(() => _recherche = v)),
      const SizedBox(height: 10),
      SegmentedButton<_Filtre>(
        showSelectedIcon: false,
        segments: const [ButtonSegment(value: _Filtre.suivies, label: Text('Suivies')), ButtonSegment(value: _Filtre.nonSuivies, label: Text('Non suivies')), ButtonSegment(value: _Filtre.toutes, label: Text('Toutes'))],
        selected: {_filtre},
        onSelectionChanged: (s) => setState(() => _filtre = s.first),
      ),
      const SizedBox(height: 14),
      if (_ligues.isEmpty) const Vide(Icons.sports_soccer, 'Aucune ligue dans le registre.'),
      if (_ligues.isNotEmpty && affichees.isEmpty) const Vide(Icons.search_off, 'Aucune ligue ne correspond.'),
      for (final l in affichees) _carte(l),
    ]);
  }
}
