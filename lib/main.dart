import 'package:flutter/material.dart';

import 'app.dart';
import 'services/connexion.dart';
import 'services/stockage_securise.dart';
import 'services/verrou.dart';

void main() {
  runApp(MaterialApp(
    title: 'FM_Stats admin',
    theme: themeSombre(),
    debugShowCheckedModeBanner: false,
    home: PorteAdmin(session: Session(StockageKeystore()), porte: PorteVerrou(VerrouAppareil())),
  ));
}
