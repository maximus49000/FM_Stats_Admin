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
    final texte = erreur is ErreurAdmin ? '$erreur' : 'Quelque chose s’est mal passé.';
    return ListView(padding: const EdgeInsets.all(28), children: [
      const SizedBox(height: 48),
      const Icon(Icons.cloud_off, size: 52, color: Color(0xFFF0524F)),
      const SizedBox(height: 16),
      Text(texte, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.4)),
      if (surReessayer != null) Padding(padding: const EdgeInsets.only(top: 20), child: FilledButton(onPressed: surReessayer, child: const Text('Réessayer'))),
    ]);
  }
}

/// Un message en bas d'écran : il REMPLACE le précédent (sinon les messages s'empilent et une erreur arrive après les anciens).
void messageBas(BuildContext context, String texte) {
  final m = ScaffoldMessenger.of(context);
  m.clearSnackBars();
  m.showSnackBar(SnackBar(content: Text(texte), behavior: SnackBarBehavior.floating));
}
