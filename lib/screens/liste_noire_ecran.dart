import 'package:flutter/material.dart';

import '../models/suivi.dart';
import '../services/admin_client.dart';
import '../widgets/charge.dart';
import 'suivi_ecran.dart';

class ListeNoireEcran extends StatefulWidget {
  final AdminClient client;
  const ListeNoireEcran({super.key, required this.client});

  @override
  State<ListeNoireEcran> createState() => _ListeNoireEtat();
}

class _ListeNoireEtat extends State<ListeNoireEcran> {
  final GlobalKey<ChargeEtat<List<EntreeListeNoire>>> _cle = GlobalKey();

  Future<void> _bloquer() async {
    String type = 'adresse';
    final valeur = TextEditingController();
    final raison = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, maj) => AlertDialog(
          title: const Text('Bloquer un client'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButton<String>(isExpanded: true, value: type, items: const [
              DropdownMenuItem(value: 'adresse', child: Text('adresse ou réseau IP')),
              DropdownMenuItem(value: 'visiteur', child: Text('visiteur (début de l’identifiant)')),
              DropdownMenuItem(value: 'agent', child: Text('agent utilisateur (morceau)')),
            ], onChanged: (v) => maj(() => type = v!)),
            TextField(controller: valeur, decoration: const InputDecoration(labelText: 'Valeur')),
            TextField(controller: raison, decoration: const InputDecoration(labelText: 'Raison')),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Bloquer'))],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await widget.client.bloquer(type, valeur.text.trim(), raison.text.trim().isEmpty ? 'ajouté depuis l’application' : raison.text.trim());
      await _cle.currentState?.recharger();
    } catch (e) {
      if (mounted) messageBas(context, texteErreur(e));
    }
  }

  Future<void> _debloquer(EntreeListeNoire e) async {
    try {
      await widget.client.debloquer(e.type, e.valeur);
      await _cle.currentState?.recharger();
    } catch (err) {
      if (mounted) messageBas(context, texteErreur(err));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Liste noire')),
        floatingActionButton: FloatingActionButton(onPressed: _bloquer, tooltip: 'Bloquer', child: const Icon(Icons.add)),
        body: Charge<List<EntreeListeNoire>>(
          key: _cle,
          chargeur: widget.client.listeNoire,
          contenu: (c, l) => l.isEmpty
              ? ListView(children: const [Padding(padding: EdgeInsets.all(24), child: Text('Liste noire vide.'))])
              : ListView(children: [
                  for (final e in l)
                    ListTile(
                      title: Text('${e.type} : ${e.valeur}'),
                      subtitle: Text('${e.raison}${e.depuis.isEmpty ? '' : '\ndepuis ${e.depuis}'}'),
                      trailing: IconButton(icon: const Icon(Icons.lock_open), tooltip: 'Débloquer', onPressed: () => _debloquer(e)),
                    ),
                ]),
        ),
      );
}
