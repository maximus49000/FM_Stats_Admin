import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stockage des secrets (Keystore Android). Interface injectable : les tests utilisent la version mémoire.
abstract class StockageSecurise {
  Future<String?> lire(String cle);
  Future<void> ecrire(String cle, String valeur);
  Future<void> effacer(String cle);
}

class StockageKeystore implements StockageSecurise {
  final FlutterSecureStorage _s = const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  @override
  Future<String?> lire(String cle) => _s.read(key: cle);
  @override
  Future<void> ecrire(String cle, String valeur) => _s.write(key: cle, value: valeur);
  @override
  Future<void> effacer(String cle) => _s.delete(key: cle);
}

class StockageMemoire implements StockageSecurise {
  final Map<String, String> valeurs = {};
  @override
  Future<String?> lire(String cle) async => valeurs[cle];
  @override
  Future<void> ecrire(String cle, String valeur) async => valeurs[cle] = valeur;
  @override
  Future<void> effacer(String cle) async => valeurs.remove(cle);
}
