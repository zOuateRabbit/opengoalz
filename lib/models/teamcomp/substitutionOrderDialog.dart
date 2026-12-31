import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:opengoalz/models/subs.dart';

/// What the manager chose in [SubstitutionOrderDialog]
typedef SubstitutionOrder = ({int idPlayerIn, int minute, int? condition});

/// Asks who replaces a player during the game, and when. Returns a
/// [SubstitutionOrder], or null if the manager cancels
class SubstitutionOrderDialog extends StatefulWidget {
  final String playerOutName;

  /// The players on the bench: id and name
  final Map<int, String> bench;

  const SubstitutionOrderDialog({
    super.key,
    required this.playerOutName,
    required this.bench,
  });

  @override
  State<SubstitutionOrderDialog> createState() =>
      _SubstitutionOrderDialogState();
}

class _SubstitutionOrderDialogState extends State<SubstitutionOrderDialog> {
  final _formKey = GlobalKey<FormState>();
  final _minuteController = TextEditingController(text: '60');
  int? _idPlayerIn;
  int? _condition;

  @override
  void dispose() {
    _minuteController.dispose();
    super.dispose();
  }

  String? _checkMinute(String? value) {
    final minute = int.tryParse(value ?? '');
    return minute == null || minute < 1 || minute > 120
        ? 'A minute from 1 to 120'
        : null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final SubstitutionOrder order = (
      idPlayerIn: _idPlayerIn!,
      minute: int.parse(_minuteController.text),
      condition: _condition,
    );
    Navigator.of(context).pop(order);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Replace ${widget.playerOutName}'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'By'),
                items: [
                  for (final MapEntry(key: id, value: name)
                      in widget.bench.entries)
                    DropdownMenuItem(value: id, child: Text(name)),
                ],
                onChanged: (id) => _idPlayerIn = id,
                validator: (id) =>
                    id == null ? 'Choose a player of the bench' : null,
              ),
              TextFormField(
                controller: _minuteController,
                decoration: const InputDecoration(
                  labelText: 'From minute',
                  helperText: 'Extra time of a cup game: 91 to 120',
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: _checkMinute,
              ),
              DropdownButtonFormField<int?>(
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'If'),
                initialValue: _condition,
                items: [
                  for (final condition in [null, 3, 2, 1, 0, -1, -2, -3])
                    DropdownMenuItem(
                      value: condition,
                      child: Text(GameSub.describeCondition(condition)),
                    ),
                ],
                onChanged: (condition) => _condition = condition,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _save, child: const Text('Save the order')),
      ],
    );
  }
}
