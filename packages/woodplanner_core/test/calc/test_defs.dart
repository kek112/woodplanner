import 'package:woodplanner_core/woodplanner_core.dart';

ProjectTypeDef testDef({
  required String params,
  String joinTypes = '["schrauben","taschenloch","duebel"]',
  String derived = '{}',
  String parts = '',
  String joints = '',
  String consumables = '',
  String tools = '',
  String warnings = '',
  String notes = '',
}) {
  final json = '''{"format":1,"id":"t","name":"T","version":1,
        "parameters":[$params],"joinTypes":$joinTypes,"derived":$derived,
        "parts":[$parts],"joints":[$joints],"consumables":[$consumables],"tools":[$tools],
        "warnings":[$warnings],"notes":[$notes]}''';
  final r = DefinitionParser.parse(json);
  return switch (r) {
    ParseOk() => r.def,
    ParseFailed() => throw StateError('Parser: ${r.errors}'),
  };
}
