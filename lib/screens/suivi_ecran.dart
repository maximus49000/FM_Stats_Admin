import 'package:flutter/material.dart';

import '../models/erreur_admin.dart';
import '../models/suivi.dart';
import '../services/admin_client.dart';
import '../services/sondage.dart';
import '../widgets/charge.dart';
import '../widgets/json_vue.dart';
import 'liste_noire_ecran.dart';

class SuiviEcran extends StatefulWidget {
  final AdminClient client;
  final Duration periodeFlux;
  const SuiviEcran({super.key, required this.client, this.periodeFlux = const Duration(seconds: 3)});

  @override
  State<SuiviEcran> createState() => _SuiviEtat();
}

class _SuiviEtat extends State<SuiviEcran> with WidgetsBindingObserver {
  String _vue = 'direct';
  String _periode = '24h';
  Object? _donnees;
  Object? _erreur;
  bool _charge = false;
  late final Sondage _flux = Sondage(widget.periodeFlux, _lire);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lire();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flux.arreter();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    if (etat == AppLifecycleState.resumed) {
      if (_vue == 'flux') _flux.demarrer();
    } else {
      _flux.arreter();
    }
  }

  Future<void> _lire() async {
    if (_charge) return;
    _charge = true;
    try {
      final d = await widget.client.suivi(_vue, _vue == 'flux' ? {'limite': '100'} : {'periode': _periode});
      if (mounted) {
        setState(() {
          _donnees = d;
          _erreur = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _erreur = e);
    } finally {
      _charge = false;
    }
  }

  void _choisir(String v) {
    setState(() {
      _vue = v;
      _donnees = null;
      _erreur = null;
    });
    if (v == 'flux') {
      _flux.demarrer();
    } else {
      _flux.arreter();
    }
    _lire();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SizedBox(
        height: 52,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
          for (final v in vuesSuivi)
            Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: Text(v), selected: _vue == v, onSelected: (_) => _choisir(v))),
        ]),
      ),
      Row(children: [
        const SizedBox(width: 16),
        const Text('Période'),
        const SizedBox(width: 12),
        DropdownButton<String>(
          value: _periode,
          items: [for (final p in periodesSuivi) DropdownMenuItem(value: p, child: Text(p))],
          onChanged: _vue == 'flux' ? null : (p) {
            setState(() => _periode = p!);
            _lire();
          },
        ),
        const Spacer(),
        TextButton.icon(
          icon: const Icon(Icons.block),
          label: const Text('Liste noire'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ListeNoireEcran(client: widget.client))),
        ),
      ]),
      Expanded(
        child: _erreur != null
            ? BlocErreur(erreur: _erreur!, surReessayer: _lire)
            : _donnees == null
                ? const Center(child: CircularProgressIndicator())
                : (_vue == 'suspects' && _donnees is Map && (_donnees as Map)['suspects'] is List)
                    ? _Suspects(client: widget.client, suspects: List<Map<String, dynamic>>.from(((_donnees as Map)['suspects'] as List).whereType<Map>().map((e) => e.cast<String, dynamic>())))
                    : JsonVue(_donnees),
      ),
    ]);
  }
}

/// Erreur d'un blocage dite à l'écran.
String texteErreur(Object e) => e is ErreurAdmin ? '$e' : 'Erreur inattendue.';

/// Visiteurs à l'usage inhabituel : le Directeur décide, rien n'est bloqué sans son accord.
class _Suspects extends StatefulWidget {
  final AdminClient client;
  final List<Map<String, dynamic>> suspects;
  const _Suspects({required this.client, required this.suspects});

  @override
  State<_Suspects> createState() => _SuspectsEtat();
}

class _SuspectsEtat extends State<_Suspects> {
  late final List<Map<String, dynamic>> _liste = [...widget.suspects];

  Future<void> _bloquer(Map<String, dynamic> s) async {
    final raisons = ((s['raisons'] as List?) ?? const []).map((e) => '$e').toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Bloquer ${s['visiteur']} ?'),
        content: Text(raisons.join('\n')),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Bloquer'))],
      ),
    );
    if (ok != true) return;
    try {
      final raison = 'suspect validé : ${raisons.isEmpty ? '' : raisons.first}';
      await widget.client.bloquer('visiteur', '${s['visiteur']}', raison.length > 80 ? raison.substring(0, 80) : raison);
      if (mounted) setState(() => _liste.remove(s));
    } catch (e) {
      if (mounted) messageBas(context, texteErreur(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_liste.isEmpty) return const Center(child: Text('Aucun suspect sur la période.'));
    return ListView(children: [
      for (final s in _liste)
        ListTile(
          title: Text('${s['visiteur']} — ${s['famille'] ?? ''}${(s['agent'] ?? '') == '' ? '' : ' : ${s['agent']}'}'),
          subtitle: Text('${s['requetes']} requêtes · ${s['urls']} pages · pic ${s['pic_10s']}/10 s · ${s['erreurs']} erreurs\n'
              '${((s['raisons'] as List?) ?? const []).join(' ; ')}'),
          isThreeLine: true,
          trailing: TextButton(onPressed: () => _bloquer(s), child: const Text('Bloquer')),
        ),
    ]);
  }
}
