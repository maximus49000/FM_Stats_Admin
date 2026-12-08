import 'package:flutter/material.dart';

import '../models/auto.dart';
import '../models/categories.dart';
import '../models/erreur_admin.dart';
import '../models/ligue.dart';
import '../services/admin_client.dart';
import '../widgets/charge.dart';
import '../widgets/ui.dart';
import 'auto_ecran.dart';
import 'positions_ecran.dart' show libelleSaison, niveauEtat;

class _Ligne {
  String item;
  final TextEditingController p1;
  final TextEditingController p2;
  _Ligne(this.item, int a, int b)
      : p1 = TextEditingController(text: '$a'),
        p2 = TextEditingController(text: '$b');
  void liberer() {
    p1.dispose();
    p2.dispose();
  }
}

/// Les positions d'une saison : quelle plage de places donne quelle catégorie (titre, Ligue des champions, relégation…).
class SaisonPositionsEcran extends StatelessWidget {
  final AdminClient client;
  final Ligue ligue;
  final int saison;
  const SaisonPositionsEcran({super.key, required this.client, required this.ligue, required this.saison});

  Future<(List<ItemCatalogue>, PositionsSaison)> _charger() async {
    final items = await client.catalogue();
    final pos = await client.positionsSaison(ligue.ligue, saison);
    return (items, pos);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('${ligue.nom} · ${libelleSaison(saison)}'), actions: [
          IconButton(
            tooltip: 'Auto : l’IA propose les positions',
            icon: const Icon(Icons.auto_awesome),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AutoEcran(client: client, demande: DemandeAuto.saison(ligue.ligue, saison), titre: '${ligue.nom} ${libelleSaison(saison)}'))),
          ),
        ]),
        body: Charge<(List<ItemCatalogue>, PositionsSaison)>(chargeur: _charger, contenu: (c, d) => _Edition(client: client, ligue: ligue, saison: saison, items: d.$1, positions: d.$2)),
      );
}

class _Edition extends StatefulWidget {
  final AdminClient client;
  final Ligue ligue;
  final int saison;
  final List<ItemCatalogue> items;
  final PositionsSaison positions;
  const _Edition({required this.client, required this.ligue, required this.saison, required this.items, required this.positions});

  @override
  State<_Edition> createState() => _EditionEtat();
}

class _EditionEtat extends State<_Edition> {
  late final List<_Ligne> _lignes = [for (final c in widget.positions.categories) _Ligne(c.id, c.p1, c.p2)];
  late final TextEditingController _clubs = TextEditingController(text: widget.positions.etat?.clubs?.toString() ?? '');
  late EtatSaison? _etat = widget.positions.etat;
  bool _envoi = false;

  @override
  void dispose() {
    for (final l in _lignes) {
      l.liberer();
    }
    _clubs.dispose();
    super.dispose();
  }

  ItemCatalogue? _item(String id) {
    for (final i in widget.items) {
      if (i.id == id) return i;
    }
    return null;
  }

  int? get _nbClubs => int.tryParse(_clubs.text.trim());

  List<CategorieSaison> _categories() => [
        for (final l in _lignes)
          CategorieSaison(id: l.item, libelle: _item(l.item)?.libelle ?? l.item, p1: int.tryParse(l.p1.text.trim()) ?? 0, p2: int.tryParse(l.p2.text.trim()) ?? 0, couleur: _item(l.item)?.couleur ?? ''),
      ];

  void _ajouter() {
    final cats = _categories();
    final suivante = cats.isEmpty ? 1 : cats.map((c) => c.p2).reduce((a, b) => a > b ? a : b) + 1;
    setState(() => _lignes.add(_Ligne(widget.items.first.id, suivante, suivante)));
  }

  Future<void> _enregistrer({required bool valider}) async {
    final cats = _categories();
    final probleme = verifierPlages(cats, _nbClubs);
    if (probleme != null) {
      messageBas(context, probleme);
      return;
    }
    setState(() => _envoi = true);
    try {
      final r = await widget.client.enregistrerPositions(widget.ligue.ligue, widget.saison, cats, etat: valider ? 'validee' : 'manuelle', clubs: _nbClubs);
      if (mounted) {
        setState(() => _etat = r.etat);
        messageBas(context, valider ? 'Saison validée.' : 'Positions enregistrées.');
      }
    } on ErreurAdmin catch (e) {
      if (mounted) messageBas(context, '$e');
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  Future<void> _douter() async {
    try {
      await widget.client.changerEtatSaison(widget.ligue.ligue, widget.saison, valider: false);
      if (mounted) {
        setState(() => _etat = EtatSaison(etat: 'doute', source: _etat?.source, clubs: _etat?.clubs));
        messageBas(context, 'Saison remise « à vérifier ».');
      }
    } on ErreurAdmin catch (e) {
      if (mounted) messageBas(context, '$e');
    }
  }

  Widget _apercu() {
    final cats = _categories();
    final n = _nbClubs ?? (cats.isEmpty ? 0 : cats.map((c) => c.p2).reduce((a, b) => a > b ? a : b));
    if (n < 1) return const SizedBox.shrink();
    Color? couleurDe(int p) {
      for (final c in cats) {
        if (p >= c.p1 && p <= c.p2) return c.teinte;
      }
      return null;
    }

    return Wrap(spacing: 4, runSpacing: 4, children: [
      for (var p = 1; p <= n; p++)
        Container(
          width: 34,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: couleurDe(p) ?? Colors.white10, borderRadius: BorderRadius.circular(8)),
          child: Text('$p', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: couleurDe(p) == null ? Colors.white54 : Colors.black87)),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final e = libelleEtat(_etat?.etat);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
      Carte(child: Row(children: [
        Expanded(child: Text('État de la saison', style: TextStyle(color: Theme.of(context).hintColor))),
        Pastille(e.texte, niveauEtat(_etat?.etat)),
      ])),
      const Titre('Aperçu du classement', aide: 'Chaque case est une place ; sa couleur est celle de la catégorie.'),
      Carte(child: _apercu()),
      const Titre('Nombre de clubs'),
      TextField(controller: _clubs, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Facultatif, ex. 18'), onChanged: (_) => setState(() {})),
      const Titre('Catégories', aide: 'De quelle place à quelle place. Une place ne peut être que dans une catégorie.'),
      for (var i = 0; i < _lignes.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Carte(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 22, height: 22, decoration: BoxDecoration(color: _item(_lignes[i].item)?.teinte ?? Colors.grey, borderRadius: BorderRadius.circular(6))),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    value: _item(_lignes[i].item) == null ? null : _lignes[i].item,
                    hint: Text(_lignes[i].item),
                    items: [for (final it in widget.items) DropdownMenuItem(value: it.id, child: Text(it.libelle))],
                    onChanged: (v) => setState(() => _lignes[i].item = v ?? _lignes[i].item),
                  ),
                ),
                IconButton(tooltip: 'Retirer cette catégorie', icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _lignes.removeAt(i).liberer())),
              ]),
              Row(children: [
                Expanded(child: TextField(controller: _lignes[i].p1, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'De la place'), onChanged: (_) => setState(() {}))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: _lignes[i].p2, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'À la place'), onChanged: (_) => setState(() {}))),
              ]),
            ]),
          ),
        ),
      OutlinedButton.icon(icon: const Icon(Icons.add), label: const Text('Ajouter une catégorie'), onPressed: widget.items.isEmpty ? null : _ajouter),
      const SizedBox(height: 18),
      FilledButton(onPressed: _envoi ? null : () => _enregistrer(valider: true), child: Text(_envoi ? 'Envoi…' : 'Enregistrer et valider')),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: _envoi ? null : () => _enregistrer(valider: false), child: const Text('Enregistrer sans valider')),
      if (_etat != null && _etat!.etat != 'doute') ...[
        const SizedBox(height: 8),
        TextButton(onPressed: _envoi ? null : _douter, child: const Text('Remettre à vérifier')),
      ],
    ]);
  }
}
