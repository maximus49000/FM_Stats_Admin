import 'dart:convert';
import 'dart:io';

import 'package:fm_stats_admin/services/admin_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String fixture(String nom) => File('test/fixtures/$nom.json').readAsStringSync();

const jetonEssai = 'jeton-admin-de-test-123';
final adresseEssai = Uri.parse('https://service.exemple.test');

/// Un client dont le serveur est simulé : `routes` associe « METHODE /chemin » à une réponse ; les requêtes vues sont gardées.
class Faux {
  final Map<String, http.Response Function(http.Request)> routes;
  final List<http.Request> vues = [];
  Faux(this.routes);

  AdminClient client({Duration delai = const Duration(seconds: 2)}) => AdminClient(adresseEssai, jetonEssai, delai: delai, http: MockClient((r) async {
        vues.add(r);
        final f = routes['${r.method} ${r.url.path}'];
        if (f == null) return http.Response(jsonEncode({'erreur': 'route inconnue'}), 404);
        return f(r);
      }));
}

http.Response json200(String corps) => http.Response.bytes(utf8.encode(corps), 200, headers: {'content-type': 'application/json; charset=utf-8'});
http.Response erreur(int code, String message) => http.Response.bytes(utf8.encode(jsonEncode({'erreur': message})), code);
