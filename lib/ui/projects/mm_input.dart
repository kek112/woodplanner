import 'package:material_ui/material_ui.dart';

/// Liest ganze Millimeter (nur Ziffern). Alles andere ergibt `null`.
int? parseMm(String text) {
  final t = text.trim();
  if (!RegExp(r'^\d{1,9}$').hasMatch(t)) return null;
  return int.parse(t);
}

/// Zahlenfeld mit eigenem Controller; Fehlertext kommt von außen.
class NumberField extends StatefulWidget {
  final String label;
  final String initialText;
  final String? suffix;
  final String? errorText;
  final ValueChanged<String> onChanged;

  const NumberField({
    super.key,
    required this.label,
    required this.initialText,
    required this.onChanged,
    this.suffix,
    this.errorText,
  });

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      keyboardType: TextInputType.number,
      style: Theme.of(context).textTheme.titleLarge,
      decoration: InputDecoration(
        labelText: widget.label,
        suffixText: widget.suffix,
        errorText: widget.errorText,
        border: const OutlineInputBorder(),
      ),
      onChanged: widget.onChanged,
    );
  }
}
