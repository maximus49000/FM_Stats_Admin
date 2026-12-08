import 'package:flutter/material.dart';

import '../models/categories.dart';
import '../models/erreur_admin.dart';
import '../services/admin_client.dart';
import '../widgets/charge.dart';
import '../widgets/ui.dart';

const _palette = [
  '#00C88C', '#27AE60', '#16A085', '#4FA6E0', '#2E86DE', '#8E7FE0', '#C39BD3', '#E056A0',
  '#F39C12', '#F5A524', '#E67E22', '#E74C3C', '#C0392B', '#5A6068', '#95A5A6', '#F1C40F',
];

/// Les catégories de fin de saison (Champion, Ligue des champions, Relégation…) : une couleur par catégorie, la même dans tous les championnats.
class CatalogueEcran extends StatefulWidget {
  final AdminClient client;
  const CatalogueEcran({super.key, required this.client});

  @override
  State<CatalogueEcran> createState() => _CatalogueEtat();
}

class _CatalogueEtat extends State<CatalogueEcran> {
  int _version = 0;
  bool _import = false;

  void _recharger() => setState(() => _version++);

  Future<void> _importer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Importer les règles existantes ?'),
        content: const Text('Le service reprend les règles déjà connues (Ligue 1, Ligue 2 et les modèles que vous avez définis).\n\nRien n’est écrasé : une saison déjà réglée à la main reste telle quelle.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')), FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(120, 44)), onPressed: () => Navigator.pop(c, true), child: const Text('Importer'))],
      ),
    );
    if (ok != true) return;
    setState(() => _import = true);
    try {
      final b = await widget.client.amorcerCategories();
      if (mounted) {
        messageBas(context, '${b['importees'] ?? 0} saisons reprises du code, ${b['maitre'] ?? 0} de vos modèles.');
        _recharger();
      }
    } on ErreurAdmin catch (e) {
      if (mounted) messageBas(context, '$e');
    } finally {
      if (mounted) setState(() => _import = false);
    }
  }

  Future<void> _choisir(ItemCatalogue item) async {
    final hex = await showModalBottomSheet<String>(context: context, isScrollControlled: true, builder: (c) => _ChoixCouleur(item: item));
    if (hex == null) return;
    try {
      await widget.client.changerCouleur(item.id, hex);
      if (mounted) {
        messageBas(context, 'Couleur de « ${item.libelle} » changée dans tous les championnats.');
        _recharger();
      }
    } on ErreurAdmin catch (e) {
      if (mounted) messageBas(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Catégories et couleurs')),
        body: Charge<List<ItemCatalogue>>(
          key: ValueKey(_version),
          chargeur: widget.client.catalogue,
          contenu: (c, items) => ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            const Titre('Une couleur par catégorie', aide: 'Elle colore le classement dans tous les championnats qui utilisent cette catégorie. Touchez une ligne pour la changer.'),
            for (final i in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Carte(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _choisir(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        Container(width: 34, height: 34, decoration: BoxDecoration(color: i.teinte, borderRadius: BorderRadius.circular(10))),
                        const SizedBox(width: 14),
                        Expanded(child: Text(i.libelle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                        Text(i.couleur, style: const TextStyle(color: Colors.white54)),
                        const SizedBox(width: 6),
                        const Icon(Icons.chevron_right, color: Colors.white38),
                      ]),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(icon: const Icon(Icons.download), label: Text(_import ? 'Import en cours…' : 'Importer les règles existantes'), onPressed: _import ? null : _importer),
          ]),
        ),
      );
}

class _ChoixCouleur extends StatefulWidget {
  final ItemCatalogue item;
  const _ChoixCouleur({required this.item});

  @override
  State<_ChoixCouleur> createState() => _ChoixEtat();
}

class _ChoixEtat extends State<_ChoixCouleur> {
  late String _hex = widget.item.couleur.toUpperCase();
  late final TextEditingController _saisie = TextEditingController(text: _hex);

  bool get _valide => RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(_hex);

  @override
  void dispose() {
    _saisie.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.item.libelle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final h in _palette)
              GestureDetector(
                onTap: () => setState(() {
                  _hex = h;
                  _saisie.text = h;
                }),
                child: Container(
                  key: ValueKey('couleur-$h'),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: couleurDepuisHex(h), borderRadius: BorderRadius.circular(12), border: Border.all(color: _hex.toUpperCase() == h ? Colors.white : Colors.transparent, width: 3)),
                ),
              ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Container(width: 44, height: 44, decoration: BoxDecoration(color: couleurDepuisHex(_valide ? _hex : null), borderRadius: BorderRadius.circular(12))),
            const SizedBox(width: 12),
            Expanded(child: TextField(controller: _saisie, decoration: const InputDecoration(labelText: 'Couleur (#RRGGBB)'), onChanged: (v) => setState(() => _hex = v.trim()))),
          ]),
          const SizedBox(height: 16),
          FilledButton(onPressed: _valide ? () => Navigator.pop(context, _hex.toUpperCase()) : null, child: const Text('Appliquer à tous les championnats')),
        ]),
      );
}
