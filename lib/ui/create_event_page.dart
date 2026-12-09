import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'scope.dart';
import 'widgets.dart';

class CreateEventPage extends StatefulWidget {
  const CreateEventPage({super.key});

  @override
  State<CreateEventPage> createState() => _CreateEventPageState();
}

class _CreateEventPageState extends State<CreateEventPage> {
  final _name = TextEditingController();
  DateTime? _startsAt;
  var _durationDays = 1;
  var _presenceToggleEnabled = false;
  var _saving = false;
  String? _nameError;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startsAt ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: CciColors.orange,
              surface: CciColors.card,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked != null) setState(() => _startsAt = picked);
  }

  Future<void> _save() async {
    final text = _name.text.trim();
    if (text.length < 2) {
      setState(() => _nameError = 'Escribe el nombre del evento.');
      return;
    }
    setState(() {
      _saving = true;
      _nameError = null;
    });
    try {
      final event = await AttendeesScope.of(context).createEvent(
        name: text,
        startsAt: _startsAt,
        durationDays: _durationDays,
        presenceToggleEnabled: _presenceToggleEnabled,
      );
      if (!mounted) return;
      Navigator.of(context).pop(event);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showCciMessage(context, 'No se pudo crear el evento.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Crear evento')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const Text(
            'Cada evento tiene su lista, QR e ingresos. Si dura varios días, el mismo QR se registra un ingreso por día.',
            style: TextStyle(color: CciColors.muted, height: 1.35),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Nombre del evento',
              hintText: 'Ej. Cumbre Global CCI 2027',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 14),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Fecha de inicio (opcional)'),
            subtitle: Text(
              _startsAt == null
                  ? 'Sin fecha · el staff elige el día al escanear'
                  : '${_startsAt!.day}/${_startsAt!.month}/${_startsAt!.year}',
              style: const TextStyle(color: CciColors.muted),
            ),
            trailing: TextButton(
              onPressed: _pickDate,
              child: Text(_startsAt == null ? 'Elegir' : 'Cambiar'),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Duración del evento',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            _durationDays == 1
                ? '1 día · un solo ingreso por persona'
                : '$_durationDays días · un ingreso por día con el mismo QR',
            style: const TextStyle(color: CciColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final days in const [1, 2, 3, 4, 5, 7])
                ChoiceChip(
                  label: Text(days == 1 ? '1 día' : '$days días'),
                  selected: _durationDays == days,
                  showCheckmark: false,
                  selectedColor: CciColors.orange,
                  backgroundColor: CciColors.card,
                  labelStyle: TextStyle(
                    color: CciColors.white,
                    fontWeight: _durationDays == days
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                  side: const BorderSide(color: CciColors.line),
                  onSelected: (_) => setState(() => _durationDays = days),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Control de salida/reingreso'),
            subtitle: Text(
              _presenceToggleEnabled
                  ? 'Tras el primer ingreso, cada escaneo alterna dentro ↔ fuera.'
                  : 'Un ingreso por día; re-escaneo = ya usado.',
              style: const TextStyle(color: CciColors.muted, fontSize: 13),
            ),
            value: _presenceToggleEnabled,
            activeThumbColor: CciColors.orange,
            onChanged: (value) =>
                setState(() => _presenceToggleEnabled = value),
          ),
          const SizedBox(height: 24),
          CciButton(
            label: _saving ? 'Creando...' : 'Crear evento',
            icon: Icons.event_available,
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}
