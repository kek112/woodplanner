import 'package:sembast_web/sembast_web.dart';

/// Öffnet die App-Datenbank in IndexedDB.
Future<Database> openAppDatabase() =>
    databaseFactoryWeb.openDatabase('woodplanner');
