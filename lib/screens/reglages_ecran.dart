import 'package:flutter/material.dart';

import '../models/erreur_admin.dart';
import '../services/connexion.dart';
import '../widgets/charge.dart';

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
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(connectee ? 'Connecté à ${widget.session.adresse}' : 'Pas encore connecté : saisissez l’adresse du service et le jeton administrateur.'),
      const SizedBox(height: 16),
      TextField(controller: _adresse, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Adresse du service (https://…)', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextField(
          controller: _jeton,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          decoration: InputDecoration(labelText: connectee ? 'Nouveau jeton administrateur (laisser vide pour garder)' : 'Jeton administrateur', border: const OutlineInputBorder())),
      if (_erreur != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_erreur!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      const SizedBox(height: 12),
      FilledButton(onPressed: _occupe ? null : _tester, child: Text(_occupe ? 'Vérification…' : 'Tester et enregistrer')),
      const Divider(height: 32),
      SwitchListTile(
        title: const Text('Verrou de l’appareil à l’ouverture'),
        subtitle: const Text('Empreinte, visage ou code de l’appareil.'),
        value: _verrou,
        onChanged: (v) async {
          setState(() => _verrou = v);
          await widget.session.regler(cleVerrou, v);
        },
      ),
      if (connectee)
        OutlinedButton(
          onPressed: () async {
            await widget.session.oublier();
            if (mounted) setState(() {});
          },
          child: const Text('Oublier le jeton sur ce téléphone'),
        ),
      const SizedBox(height: 16),
      const Text('Le jeton reste dans le stockage sécurisé du téléphone ; il n’est jamais dans l’application ni dans le dépôt.'),
    ]);
  }
}
