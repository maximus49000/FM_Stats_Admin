import 'package:flutter/material.dart';

import '../models/auto.dart';
import '../models/erreur_admin.dart';
import '../services/admin_client.dart';
import '../services/sondage.dart';
import '../services/traductions.dart';
import '../widgets/charge.dart';
import '../widgets/ui.dart';

/// « Auto » : l'IA définit les positions (titre, Ligue des champions, relégation…) des saisons pas encore validées.
/// Une saison sûre devient « validée » (jamais repassée) ; une saison douteuse reste « à vérifier » avec la raison.
/// La tâche continue sur le service si on quitte l'écran : en revenant, on la retrouve.
class AutoEcran extends StatefulWidget {
  final AdminClient client;
  final DemandeAuto demande;
  final String titre;
  final Duration periodeSondage;
  const AutoEcran({super.key, required this.client, required this.demande, required this.titre, this.periodeSondage = const Duration(seconds: 3)});

  @override
  State<AutoEcran> createState() => _AutoEtat();
}

class _AutoEtat extends State<AutoEcran> with WidgetsBindingObserver {
  late DemandeAuto _demande = widget.demande;
  EstimationAuto? _estimation;
  TacheAuto? _tache;
  String? _erreur;
  bool _lancement = false;
  int _jeton = 0;
  late final Sondage _sondage = Sondage(widget.periodeSondage, _lire);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reprendre();
    _estimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sondage.arreter();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    if (etat == AppLifecycleState.resumed) {
      if (_tache?.estActive == true) _sondage.demarrer();
    } else {
      _sondage.arreter();
    }
  }

  /// Une tâche déjà en cours (lancée avant, ou 409) : on la suit.
  Future<void> _reprendre() async {
    try {
      final actives = (await widget.client.tachesAuto()).where((t) => t.estActive).toList();
      if (actives.isNotEmpty && mounted) _suivre(actives.first);
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = '$e');
    }
  }

  void _suivre(TacheAuto t) {
    setState(() => _tache = t);
    if (t.estActive) {
      _sondage.demarrer();
    } else {
      _sondage.arreter();
    }
  }

  Future<void> _lire() async {
    final t = _tache;
    if (t == null) return;
    final n = await widget.client.tacheAuto(t.id);
    if (mounted) {
      _suivre(n);
      if (!n.estActive) _estimer();
    }
  }

  Future<void> _estimer() async {
    final mon = ++_jeton;
    try {
      final e = await widget.client.estimerAuto(_demande);
      if (mounted && mon == _jeton) {
        setState(() {
          _estimation = e;
          _erreur = null;
        });
      }
    } on ErreurAdmin catch (e) {
      if (mounted && mon == _jeton) {
        setState(() {
          _estimation = null;
          _erreur = '$e';
        });
      }
    }
  }

  Future<void> _lancer() async {
    final e = _estimation;
    if (e == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Lancer Auto ?'),
        content: Text('L’IA va traiter ${e.saisons} saison${e.saisons > 1 ? 's' : ''} (${e.saisons} appel${e.saisons > 1 ? 's' : ''}, un par saison) avec votre abonnement Claude. '
            'Les saisons validées ou saisies à la main ne sont pas repassées.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(110, 44)), onPressed: () => Navigator.pop(c, true), child: const Text('Lancer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _lancement = true);
    try {
      _suivre(await widget.client.lancerAuto(_demande));
      if (mounted) messageBas(context, 'Auto lancé : l’avancement s’affiche ici, même si vous quittez l’écran.');
    } on ErreurAdmin catch (err) {
      if (err.genre == GenreErreur.conflit) {
        await _reprendre();
        if (mounted) messageBas(context, 'Une tâche d’Auto est déjà en cours : voici son avancement.');
      } else if (mounted) {
        messageBas(context, 'Lancement refusé : $err');
      }
    } finally {
      if (mounted) setState(() => _lancement = false);
    }
  }

  Future<void> _annuler() async {
    final t = _tache;
    if (t == null) return;
    try {
      _suivre(await widget.client.annulerAuto(t.id));
      if (mounted) messageBas(context, 'Arrêt demandé : la saison en cours se termine, puis la tâche s’arrête.');
    } on ErreurAdmin catch (e) {
      if (mounted) messageBas(context, '$e');
    }
  }

  Widget _estimationCarte(EstimationAuto e) {
    final indispo = e.indisponible;
    return Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Chiffre('${e.saisons}', 'saisons pour l’IA', couleur: e.saisons == 0 ? null : vert)),
          Expanded(child: Chiffre('${e.sautees}', 'déjà validées')),
          if (_demande.portee == 'globale') Expanded(child: Chiffre('${e.ligues}', 'ligues')),
        ]),
        if (e.depasse) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Plus de ${e.plafond} saisons : au-dessus du plafond, la demande sera refusée.', style: const TextStyle(color: Colors.orangeAccent))),
        if (indispo != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('L’IA n’est pas disponible : $indispo', style: const TextStyle(color: Colors.orangeAccent))),
        if (e.saisons == 0) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Rien à faire : toutes les saisons concernées sont validées.', style: TextStyle(color: Colors.white70))),
      ]),
    );
  }

  Widget _tacheCarte(TacheAuto t) {
    final progression = t.total == 0 ? null : t.fait / t.total;
    return Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(libelleTacheAuto(t.etat), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          Pastille('${t.fait} / ${t.total}', t.estActive ? Niveau.attention : (t.etat == 'terminee' ? Niveau.ok : Niveau.neutre)),
        ]),
        if (t.estActive) Padding(padding: const EdgeInsets.only(top: 10), child: LinearProgressIndicator(value: progression)),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            Expanded(child: Chiffre('${t.sures}', 'validées par l’IA', couleur: vert)),
            Expanded(child: Chiffre('${t.doutes}', 'à vérifier')),
            Expanded(child: Chiffre('${t.echecs.length}', 'échecs')),
          ]),
        ),
        if (t.erreur != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(t.erreur!, style: const TextStyle(color: Colors.orangeAccent))),
        for (final e in t.echecs.take(5)) Padding(padding: const EdgeInsets.only(top: 4), child: Text(e, style: const TextStyle(color: Colors.white60, fontSize: 12))),
        if (t.estActive) Padding(padding: const EdgeInsets.only(top: 10), child: OutlinedButton.icon(icon: const Icon(Icons.stop_circle_outlined), label: const Text('Arrêter après la saison en cours'), onPressed: _annuler)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actif = _tache?.estActive == true;
    final e = _estimation;
    return Scaffold(
      appBar: AppBar(title: Text('Auto · ${widget.titre}')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
        const Carte(child: Text('L’IA propose les positions de chaque saison : titre, Ligue des champions, Europa League, Conférence League, barrages, maintien, relégation. '
            'Une saison sûre est validée et ne sera plus repassée ; en cas de doute elle reste « à vérifier » et sera reparcourue au prochain Auto.')),
        if (_tache != null) ...[const Titre('Tâche'), _tacheCarte(_tache!)],
        if (!actif) ...[
          const Titre('Nouvelle demande'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Repasser aussi les saisons validées'),
            subtitle: const Text('Sauf celles saisies à la main, jamais écrasées.'),
            value: _demande.forcer,
            onChanged: (v) {
              setState(() => _demande = _demande.avecForcer(v));
              _estimer();
            },
          ),
          if (_erreur != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_erreur!, style: const TextStyle(color: Colors.orangeAccent))),
          if (e != null) _estimationCarte(e),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.auto_awesome),
            label: Text(_lancement ? 'Lancement…' : 'Lancer Auto'),
            onPressed: (e == null || e.saisons == 0 || e.depasse || e.indisponible != null || e.active || _lancement) ? null : _lancer,
          ),
        ],
      ]),
    );
  }
}
