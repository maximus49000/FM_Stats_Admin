import 'package:flutter/material.dart';

import '../models/erreur_admin.dart';

/// Charge une donnée, affiche l'attente, l'erreur (avec « Réessayer ») ou le contenu ; tirer pour rafraîchir.
class Charge<T> extends StatefulWidget {
  final Future<T> Function() chargeur;
  final Widget Function(BuildContext, T) contenu;
  const Charge({super.key, required this.chargeur, required this.contenu});

  @override
  State<Charge<T>> createState() => ChargeEtat<T>();
}

class ChargeEtat<T> extends State<Charge<T>> {
  late Future<T> _f;

  @override
  void initState() {
    super.initState();
    _f = widget.chargeur();
  }

  Future<void> recharger() async {
    final f = widget.chargeur();
    setState(() => _f = f);
    try {
      await f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _f,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return BlocErreur(erreur: s.error!, surReessayer: recharger);
          return RefreshIndicator(onRefresh: recharger, child: widget.contenu(c, s.data as T));
        },
      );
}

class BlocErreur extends StatelessWidget {
  final Object erreur;
  final VoidCallback? surReessayer;
  const BlocErreur({super.key, required this.erreur, this.surReessayer});

  @override
  Widget build(BuildContext context) {
    final texte = erreur is ErreurAdmin ? '$erreur' : 'Erreur inattendue.';
    return ListView(padding: const EdgeInsets.all(24), children: [
      const SizedBox(height: 40),
      const Icon(Icons.error_outline, size: 40),
      const SizedBox(height: 12),
      Text(texte, textAlign: TextAlign.center),
      if (surReessayer != null) Padding(padding: const EdgeInsets.only(top: 16), child: Center(child: FilledButton(onPressed: surReessayer, child: const Text('Réessayer')))),
    ]);
  }
}

void messageBas(BuildContext context, String texte) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texte)));
