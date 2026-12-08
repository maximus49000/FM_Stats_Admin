import 'package:flutter/material.dart';

import '../models/suivi.dart';
import '../services/admin_client.dart';
import '../widgets/charge.dart';
import '../widgets/ui.dart';
import 'suivi_ecran.dart';

class ListeNoireEcran extends StatefulWidget {
  final AdminClient client;
  const ListeNoireEcran({super.key, required this.client});

  @override
  State<ListeNoireEcran> createState() => _ListeNoireEtat();
}

class _ListeNoireEtat extends State<ListeNoireEcran> {
  final GlobalKey<ChargeEtat<List<EntreeListeNoire>>> _cle = GlobalKey();

  String _libelle(String type) => switch (type) { 'adresse' => 'Adresse', 'visiteur' => 'Visiteur', 'agent' => 'Robot (agent)', _ => type };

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
              DropdownMenuItem(value: 'adresse', child: Text('Une adresse IP ou un réseau')),
              DropdownMenuItem(value: 'visiteur', child: Text('Un visiteur (début de son identifiant)')),
              DropdownMenuItem(value: 'agent', child: Text('Un robot (nom de son agent)')),
            ], onChanged: (v) => maj(() => type = v!)),
            const SizedBox(height: 8),
            TextField(controller: valeur, decoration: const InputDecoration(labelText: 'Valeur à bloquer')),
            const SizedBox(height: 8),
            TextField(controller: raison, decoration: const InputDecoration(labelText: 'Pourquoi ? (facultatif)')),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')), FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(110, 44)), onPressed: () => Navigator.pop(c, true), child: const Text('Bloquer'))],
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
        appBar: AppBar(title: const Text('Clients bloqués')),
        floatingActionButton: FloatingActionButton.extended(onPressed: _bloquer, icon: const Icon(Icons.add), label: const Text('Bloquer')),
        body: Charge<List<EntreeListeNoire>>(
          key: _cle,
          chargeur: widget.client.listeNoire,
          contenu: (c, l) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 90), children: [
            const Text('Un client bloqué reçoit un refus sur tout le service.', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            if (l.isEmpty) const Vide(Icons.shield_outlined, 'Personne n’est bloqué.'),
            for (final e in l)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Carte(
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${_libelle(e.type)} : ${e.valeur}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      if (e.raison.isNotEmpty) Text(e.raison, style: const TextStyle(color: Colors.white70)),
                    ])),
                    IconButton(icon: const Icon(Icons.lock_open), tooltip: 'Débloquer', onPressed: () => _debloquer(e)),
                  ]),
                ),
              ),
          ]),
        ),
      );
}
