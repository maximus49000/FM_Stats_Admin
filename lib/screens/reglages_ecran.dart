import 'package:flutter/material.dart';

import '../models/erreur_admin.dart';
import '../services/connexion.dart';
import '../services/traductions.dart';
import '../widgets/charge.dart';
import '../widgets/ui.dart';

class ReglagesEcran extends StatefulWidget {
  final Session session;
  final VoidCallback surConnecte;
  const ReglagesEcran({super.key, required this.session, required this.surConnecte});

  @override
  State<ReglagesEcran> createState() => _ReglagesEtat();
}

class _ReglagesEtat extends State<ReglagesEcran> {
  late final TextEditingController _adresse = TextEditingController(text: widget.session.adresse?.toString() ?? '');
  final TextEditingController _jeton = TextEditingController();
  String? _erreur;
  bool _occupe = false;
  bool _verrou = true;

  @override
  void initState() {
    super.initState();
    widget.session.verrouActif().then((v) {
      if (mounted) setState(() => _verrou = v);
    });
  }

  Future<void> _tester() async {
    setState(() {
      _erreur = null;
      _occupe = true;
    });
    try {
      await widget.session.connecter(_adresse.text, _jeton.text);
      _jeton.clear();
      if (!mounted) return;
      messageBas(context, 'Connecté au service.');
      widget.surConnecte();
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = '$e');
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final connectee = widget.session.connectee;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      Bandeau(
        niveau: connectee ? Niveau.ok : Niveau.attention,
        titre: connectee ? 'Connecté au service' : 'Connexion à faire',
        detail: connectee ? '${widget.session.adresse}' : 'Saisissez l’adresse du service et votre jeton administrateur. Ils restent sur ce téléphone.',
      ),
      const Titre('Connexion'),
      Carte(
        child: Column(children: [
          TextField(controller: _adresse, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Adresse du service (https://…)')),
          const SizedBox(height: 12),
          TextField(
              controller: _jeton,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: InputDecoration(labelText: connectee ? 'Nouveau jeton (laisser vide pour garder)' : 'Jeton administrateur')),
          if (_erreur != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_erreur!, style: const TextStyle(color: rouge))),
          const SizedBox(height: 16),
          FilledButton(onPressed: _occupe ? null : _tester, child: Text(_occupe ? 'Vérification…' : 'Tester et enregistrer')),
        ]),
      ),
      const Titre('Sécurité'),
      Carte(
        child: Column(children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Verrouiller l’application'),
            subtitle: const Text('Empreinte, visage ou code du téléphone à chaque ouverture.'),
            value: _verrou,
            onChanged: (v) async {
              setState(() => _verrou = v);
              await widget.session.regler(cleVerrou, v);
            },
          ),
          if (connectee) ...[
            const Divider(),
            const SizedBox(height: 4),
            OutlinedButton(
              onPressed: () async {
                await widget.session.oublier();
                if (mounted) setState(() {});
              },
              child: const Text('Oublier le jeton sur ce téléphone'),
            ),
          ],
        ]),
      ),
      const SizedBox(height: 16),
      const Text('Le jeton est gardé dans le coffre sécurisé du téléphone. Il n’est jamais dans l’application ni sur Internet.', style: TextStyle(color: Colors.white60, height: 1.4)),
    ]);
  }
}
