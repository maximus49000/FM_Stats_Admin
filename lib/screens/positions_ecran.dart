import 'package:flutter/material.dart';

import '../models/auto.dart';
import '../models/categories.dart';
import '../models/ligue.dart';
import '../services/admin_client.dart';
import '../services/traductions.dart';
import '../widgets/charge.dart';
import '../widgets/ui.dart';
import 'auto_ecran.dart';
import 'saison_positions_ecran.dart';

String libelleSaison(int s) => '$s-${s + 1}';

Niveau niveauEtat(String? etat) => switch (libelleEtat(etat).niveau) {
      0 => Niveau.ok,
      1 => Niveau.attention,
      2 => Niveau.attention,
      _ => Niveau.neutre,
    };

/// Les saisons d'une ligue avec l'état de leurs positions (validée, à vérifier, importée, non définie).
class PositionsEcran extends StatefulWidget {
  final AdminClient client;
  final Ligue ligue;
  const PositionsEcran({super.key, required this.client, required this.ligue});

  @override
  State<PositionsEcran> createState() => _PositionsEtat();
}

class _PositionsEtat extends State<PositionsEcran> {
  int _version = 0;
  bool _seulementATraiter = false;

  Future<void> _ouvrir(int saison) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SaisonPositionsEcran(client: widget.client, ligue: widget.ligue, saison: saison)));
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Positions · ${widget.ligue.nom}'), actions: [
          IconButton(
            tooltip: 'Auto : l’IA traite les saisons de cette ligue',
            icon: const Icon(Icons.auto_awesome),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AutoEcran(client: widget.client, demande: DemandeAuto.ligue(widget.ligue.ligue), titre: widget.ligue.nom)));
              if (mounted) setState(() => _version++);
            },
          ),
        ]),
        body: Charge<List<ResumeSaison>>(
          key: ValueKey(_version),
          chargeur: () => widget.client.saisonsCategories(widget.ligue.ligue),
          contenu: (c, resumes) {
            final parSaison = {for (final r in resumes) r.saison: r};
            final toutes = {...widget.ligue.saisonsConnues, ...parSaison.keys}.toList()..sort((a, b) => b.compareTo(a));
            final affichees = toutes.where((s) => !_seulementATraiter || !(parSaison[s]?.etat.validee ?? false)).toList();
            final validees = toutes.where((s) => parSaison[s]?.etat.validee ?? false).length;
            return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              Carte(child: Row(children: [
                Expanded(child: Chiffre('$validees', 'saisons validées', couleur: vert)),
                Expanded(child: Chiffre('${toutes.length - validees}', 'à traiter')),
              ])),
              const Titre('Saisons', aide: 'Les positions donnent leur couleur au classement : champion, Ligue des champions, relégation…'),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: false, label: Text('Toutes')), ButtonSegment(value: true, label: Text('À traiter'))],
                selected: {_seulementATraiter},
                onSelectionChanged: (s) => setState(() => _seulementATraiter = s.first),
              ),
              const SizedBox(height: 12),
              if (toutes.isEmpty) const Vide(Icons.event_busy, 'Aucune saison connue pour cette ligue.'),
              if (toutes.isNotEmpty && affichees.isEmpty) const Vide(Icons.check_circle_outline, 'Toutes les saisons sont validées.'),
              for (final s in affichees)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Carte(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _ouvrir(s),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(libelleSaison(s), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                            Text(parSaison[s] == null ? 'Aucune position définie' : '${parSaison[s]!.nbCategories} catégories', style: const TextStyle(color: Colors.white60)),
                          ])),
                          Pastille(libelleEtat(parSaison[s]?.etat.etat).texte, niveauEtat(parSaison[s]?.etat.etat)),
                          const SizedBox(width: 6),
                          const Icon(Icons.chevron_right, color: Colors.white38),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]);
          },
        ),
      );
}
