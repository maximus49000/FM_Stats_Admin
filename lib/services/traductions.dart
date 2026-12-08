/// Tout ce qui vient du service en vocabulaire technique, dit en clair.
enum Niveau { ok, attention, probleme, neutre }

String nomTache(String nom) {
  final synchro = RegExp(r'^synchro\s+(\d+)$').firstMatch(nom);
  if (synchro != null) return 'Synchronisation de la ligue ${synchro.group(1)}';
  return switch (nom) {
    'direct' => 'Matchs en direct',
    'rattrapage' => 'Rattrapage de l’historique',
    'effectifs' => 'Effectifs et blessures',
    'fiches' => 'Fiches des joueurs',
    _ => nom,
  };
}

(String, Niveau) etatTache(String etat) => switch (etat) {
      'en_cours' => ('En cours', Niveau.ok),
      'en_attente' => ('En attente', Niveau.neutre),
      'erreur' => ('En panne', Niveau.probleme),
      'arret' => ('À l’arrêt', Niveau.neutre),
      'terminee' => ('Terminée', Niveau.ok),
      'annulee' => ('Annulée', Niveau.neutre),
      'interrompue' => ('Interrompue', Niveau.attention),
      _ => (etat, Niveau.neutre),
    };

/// Message d'erreur technique du service -> phrase compréhensible.
String erreurLisible(String brut) {
  final b = brut.toLowerCase();
  if (b.contains('database is locked')) {
    return 'La base de données est occupée par une autre opération. Le service réessaie tout seul ; si cela dure, il faut le redémarrer.';
  }
  if (b.contains('quota')) return 'Le quota d’appels API-Football est atteint.';
  if (b.contains('timeout') || b.contains('timed out')) return 'Le service distant a mis trop de temps à répondre.';
  final t = brut.replaceFirst(RegExp(r'^migration du registre des ligues\s*:\s*'), '');
  return t.length > 160 ? '${t.substring(0, 160)}…' : t;
}

String incident(String type) => switch (type) {
      'page_lente' => 'Page lente',
      'verrou_long' => 'Base de données occupée longtemps',
      'verrou_base' => 'Base de données occupée (administration)',
      'erreur_5xx' => 'Erreur du service',
      'robot_bloque' => 'Robot bloqué',
      'rafale_limitee' => 'Rafale de requêtes freinée',
      _ => type.replaceAll('_', ' '),
    };

String joli(String cle) {
  final t = cle.replaceAll('_', ' ');
  return t.isEmpty ? t : '${t[0].toUpperCase()}${t.substring(1)}';
}

String etatSynchro(String etat) => switch (etat) {
      'en_attente' => 'En attente de son tour',
      'en_cours' => 'En cours',
      'terminee' => 'Terminée',
      'annulee' => 'Annulée',
      'interrompue' => 'Interrompue (le service a redémarré)',
      'erreur' => 'Arrêtée sur une erreur',
      _ => etat,
    };

String familleClient(String f) => switch (f) {
      'navigateur' => 'Navigateurs',
      'application' => 'Application FM_Stats',
      'forum' => 'Forum',
      'robot' => 'Robots',
      'outil' => 'Outils',
      'interne' => 'Trafic interne',
      'inconnu' => 'Inconnus',
      _ => f,
    };

String megaOctets(num mo) => mo >= 1024 ? '${(mo / 1024).toStringAsFixed(1)} Go' : '${mo.round()} Mo';

String duree(num secondes) {
  final s = secondes.round();
  if (s < 90) return '$s s';
  if (s < 5400) return '${(s / 60).round()} min';
  if (s < 172800) return '${(s / 3600).round()} h';
  return '${(s / 86400).round()} j';
}
