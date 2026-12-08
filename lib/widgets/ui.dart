import 'package:flutter/material.dart';

import '../services/traductions.dart';

const vert = Color(0xFF00C88C);
const orange = Color(0xFFF5A524);
const rouge = Color(0xFFF0524F);

Color couleurNiveau(Niveau n) => switch (n) {
      Niveau.ok => vert,
      Niveau.attention => orange,
      Niveau.probleme => rouge,
      Niveau.neutre => const Color(0xFF8A9A92),
    };

ThemeData themeAdmin() {
  final base = ColorScheme.fromSeed(seedColor: vert, brightness: Brightness.dark).copyWith(surface: const Color(0xFF0E1512), primary: vert);
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    scaffoldBackgroundColor: const Color(0xFF0E1512),
    appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF0E1512), surfaceTintColor: Colors.transparent, centerTitle: false, titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: const Color(0xFF121C17), indicatorColor: vert.withValues(alpha: 0.22), labelTextStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
    cardTheme: CardThemeData(color: const Color(0xFF16211C), elevation: 0, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: const Color(0xFF16211C), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
  );
}

/// Un bloc arrondi qui regroupe une idée.
class Carte extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const Carte({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});

  @override
  Widget build(BuildContext context) => Card(child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: Padding(padding: padding, child: child)));
}

class Titre extends StatelessWidget {
  final String texte;
  final String? aide;
  const Titre(this.texte, {super.key, this.aide});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(texte, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          if (aide != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(aide!, style: TextStyle(color: Theme.of(context).hintColor))),
        ]),
      );
}

/// Pastille colorée : un état en un mot.
class Pastille extends StatelessWidget {
  final String texte;
  final Niveau niveau;
  const Pastille(this.texte, this.niveau, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = couleurNiveau(niveau);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
      child: Text(texte, style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 13)),
    );
  }
}

/// Le grand message du haut d'un écran : tout va bien, ou voilà le souci.
class Bandeau extends StatelessWidget {
  final Niveau niveau;
  final String titre;
  final String? detail;
  const Bandeau({super.key, required this.niveau, required this.titre, this.detail});

  @override
  Widget build(BuildContext context) {
    final c = couleurNiveau(niveau);
    final icone = switch (niveau) { Niveau.ok => Icons.check_circle, Niveau.attention => Icons.warning_amber_rounded, Niveau.probleme => Icons.error, Niveau.neutre => Icons.info };
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20), border: Border.all(color: c.withValues(alpha: 0.5))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icone, color: c, size: 32),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titre, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          if (detail != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(detail!, style: const TextStyle(fontSize: 15, height: 1.35))),
        ])),
      ]),
    );
  }
}

/// Un chiffre important avec son explication.
class Chiffre extends StatelessWidget {
  final String valeur;
  final String legende;
  final Color? couleur;
  const Chiffre(this.valeur, this.legende, {super.key, this.couleur});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(valeur, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: couleur)),
        Text(legende, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13)),
      ]);
}

/// Jauge : une valeur sur un maximum, en couleur selon le remplissage.
class Jauge extends StatelessWidget {
  final String titre;
  final String texte;
  final double part;
  const Jauge({super.key, required this.titre, required this.texte, required this.part});

  @override
  Widget build(BuildContext context) {
    final p = part.clamp(0.0, 1.0);
    final c = p > 0.9 ? rouge : (p > 0.75 ? orange : vert);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(titre, style: const TextStyle(fontWeight: FontWeight.w600)), Text(texte)]),
        const SizedBox(height: 6),
        ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: p, minHeight: 10, color: c, backgroundColor: Colors.white12)),
      ]),
    );
  }
}

/// Un classement : libellé, valeur, barre proportionnelle au premier.
class Classement extends StatelessWidget {
  final List<(String, num)> lignes;
  final String unite;
  const Classement(this.lignes, {super.key, this.unite = ''});

  @override
  Widget build(BuildContext context) {
    if (lignes.isEmpty) return const Padding(padding: EdgeInsets.all(8), child: Text('Rien à montrer sur cette période.'));
    final max = lignes.map((l) => l.$2).reduce((a, b) => a > b ? a : b);
    return Column(children: [
      for (final l in lignes)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(l.$1, overflow: TextOverflow.ellipsis)), Text('${l.$2}${unite.isEmpty ? '' : ' $unite'}', style: const TextStyle(fontWeight: FontWeight.w700))]),
            const SizedBox(height: 4),
            ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: max == 0 ? 0 : l.$2 / max, minHeight: 6, color: vert, backgroundColor: Colors.white10)),
          ]),
        ),
    ]);
  }
}

class Vide extends StatelessWidget {
  final IconData icone;
  final String texte;
  const Vide(this.icone, this.texte, {super.key});

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.all(32), child: Column(children: [Icon(icone, size: 44, color: Theme.of(context).hintColor), const SizedBox(height: 12), Text(texte, textAlign: TextAlign.center)]));
}
