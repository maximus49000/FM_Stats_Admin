class EntreeListeNoire {
  final String type;
  final String valeur;
  final String raison;
  final String depuis;
  const EntreeListeNoire({required this.type, required this.valeur, required this.raison, required this.depuis});

  factory EntreeListeNoire.fromJson(Map<String, dynamic> j) => EntreeListeNoire(
        type: '${j['type'] ?? ''}',
        valeur: '${j['valeur'] ?? ''}',
        raison: '${j['raison'] ?? ''}',
        depuis: '${j['depuis'] ?? ''}',
      );
}

/// Vues de `/api/admin/suivi/{vue}` proposées à l'écran Suivi.
const vuesSuivi = ['direct', 'pages', 'performance', 'erreurs', 'visiteurs', 'origine', 'clients', 'sante', 'suspects', 'flux'];
const periodesSuivi = ['1h', '24h', '7j', '30j', 'tout'];
