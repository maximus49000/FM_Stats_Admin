import 'package:flutter/material.dart';

import '../models/erreur_admin.dart';
import '../models/estimation.dart';
import '../models/ligue.dart';
import '../models/synchro.dart';
import '../services/admin_client.dart';
import '../services/sondage.dart';

/// Synchroniser une ligue : choix des saisons, estimation, plafond, confirmation, avancement, annulation.
class SynchroEcran extends StatefulWidget {
  final AdminClient client;
  final Ligue ligue;
  final Duration periodeSondage;
  const SynchroEcran({super.key, required this.client, required this.ligue, this.periodeSondage = const Duration(seconds: 3)});

  @override
  State<SynchroEcran> createState() => _SynchroEtat();
}

class _SynchroEtat extends State<SynchroEcran> with WidgetsBindingObserver {
  bool _toutes = true;
  final Set<int> _choisies = {};
  Estimation? _estimation;
  String? _erreur;
  bool _confirme = false;
  bool _lancement = false;
  Synchro? _synchro;
  int _jeton = 0; // ignore les estimations périmées
  late final Sondage _sondage = Sondage(widget.periodeSondage, _lire);
  final TextEditingController _plafond = TextEditingController();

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
    _plafond.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    if (etat == AppLifecycleState.resumed) {
      if (_synchro?.estActive == true) _sondage.demarrer();
    } else {
      _sondage.arreter();
    }
  }

  /// Une synchro déjà en cours sur cette ligue (lancée avant, ou 409) : on la suit.
  Future<void> _reprendre() async {
    try {
      final toutes = await widget.client.synchros();
      final active = toutes.where((s) => s.ligue == widget.ligue.ligue && s.estActive).toList();
      if (active.isNotEmpty && mounted) _suivre(active.first);
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = '$e');
    }
  }

  void _suivre(Synchro s) {
    setState(() => _synchro = s);
    if (s.estActive) {
      _sondage.demarrer();
    } else {
      _sondage.arreter();
    }
  }

  Future<void> _lire() async {
    final s = _synchro;
    if (s == null) return;
    final n = await widget.client.synchro(s.id);
    if (mounted) _suivre(n);
  }

  Object get _saisons => _toutes ? 'toutes' : (_choisies.toList()..sort());

  Future<void> _estimer() async {
    final mon = ++_jeton;
    if (!_toutes && _choisies.isEmpty) {
      setState(() => _estimation = null);
      return;
    }
    try {
      final e = await widget.client.estimer(widget.ligue.ligue, _saisons);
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
    if (_lancement) return;
    setState(() {
      _lancement = true;
      _erreur = null;
    });
    try {
      final s = await widget.client.lancerSynchro(widget.ligue.ligue, _saisons, confirmer: true);
      if (mounted) {
        setState(() => _confirme = false);
        _suivre(s);
      }
    } on ErreurAdmin catch (e) {
      if (e.genre == GenreErreur.conflit) await _reprendre();
      if (mounted) setState(() => _erreur = '$e');
    } finally {
      if (mounted) setState(() => _lancement = false);
    }
  }

  Future<void> _annuler() async {
    final s = _synchro;
    if (s == null) return;
    try {
      await widget.client.annuler(s.id);
      await _lire();
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = '$e');
    }
  }

  Future<void> _regler() async {
    final n = int.tryParse(_plafond.text.trim());
    if (n == null || n < 1 || n > 100000) {
      setState(() => _erreur = 'Plafond : un nombre de 1 à 100000.');
      return;
    }
    try {
      await widget.client.reglerPlafond(n);
      await _estimer();
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = '$e');
    }
  }

  Widget _avancement(Synchro s) {
    final fini = !s.estActive;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Synchronisation n° ${s.id} — ${s.etat}', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: s.total > 0 ? s.fait / s.total : null),
          Text('${s.fait} / ${s.total} travaux · ${s.appels} appel(s) consommé(s)'),
          if (s.attente != null) Text('En attente : ${s.attente}'),
          if (s.erreur != null) Text('Cause : ${s.erreur}', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (!fini) Align(alignment: Alignment.centerRight, child: OutlinedButton(onPressed: _annuler, child: const Text('Annuler la synchronisation'))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.ligue;
    final e = _estimation;
    final active = _synchro?.estActive == true;
    final peutLancer = e != null && !e.depasse && _confirme && !_lancement && !active;
    return Scaffold(
      appBar: AppBar(title: Text('Synchroniser ${l.nom}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (_synchro != null) _avancement(_synchro!),
        const SizedBox(height: 8),
        SwitchListTile(title: const Text('Toutes les saisons'), value: _toutes, onChanged: active ? null : (v) {
          setState(() => _toutes = v);
          _estimer();
        }),
        if (!_toutes)
          Wrap(spacing: 8, children: [
            for (final s in (l.saisonsConnues.toList()..sort((a, b) => b.compareTo(a))))
              FilterChip(label: Text('$s'), selected: _choisies.contains(s), onSelected: active ? null : (v) {
                setState(() => v ? _choisies.add(s) : _choisies.remove(s));
                _estimer();
              }),
          ]),
        const SizedBox(height: 12),
        if (e != null) ...[
          Text('Estimation : de ${e.appelsMin} à ${e.appelsMax} appels API-Football (plafond ${e.plafond}).', style: Theme.of(context).textTheme.titleMedium),
          const Text('Fourchette indicative ; le plafond est appliqué par le service.'),
          if (e.depasse) ...[
            const SizedBox(height: 8),
            Text('Au-delà du plafond : lancement refusé.', style: TextStyle(color: Theme.of(context).colorScheme.error)),
            Row(children: [
              Expanded(child: TextField(controller: _plafond, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nouveau plafond (1 à 100000)'))),
              TextButton(onPressed: _regler, child: const Text('Régler')),
            ]),
          ],
        ],
        if (_erreur != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_erreur!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        CheckboxListTile(
          value: _confirme,
          onChanged: e == null || e.depasse || active ? null : (v) => setState(() => _confirme = v == true),
          title: const Text('Je confirme ce lancement et sa consommation d’appels'),
        ),
        FilledButton(onPressed: peutLancer ? _lancer : null, child: Text(_lancement ? 'Lancement…' : 'Lancer la synchronisation')),
      ]),
    );
  }
}
