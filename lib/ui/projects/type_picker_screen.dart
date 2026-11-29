import 'package:material_ui/material_ui.dart';

import '../../data/type_store.dart';
import '../../services.dart';

/// Gibt die gewählte Typ-ID zurück.
class TypePickerScreen extends StatelessWidget {
  const TypePickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final types = AppServices.of(context).types;
    return Scaffold(
      appBar: AppBar(title: const Text('Projekttyp wählen')),
      body: StreamBuilder<List<TypeEntry>>(
        stream: types.watchTypes(),
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final t = Theme.of(context).textTheme;
          return ListView(
            padding: const EdgeInsets.all(8),
            children: [
              for (final e in list)
                Card(
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    title: Row(children: [
                      Flexible(child: Text(e.def.name, style: t.titleLarge)),
                      if (!e.builtin) ...[
                        const SizedBox(width: 8),
                        const Chip(label: Text('Eigener Typ')),
                      ],
                    ]),
                    subtitle: e.def.description.isEmpty
                        ? null
                        : Text(e.def.description),
                    onTap: () => Navigator.of(context).pop(e.def.id),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
