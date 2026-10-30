import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../domain/email.dart';
import '../domain/phone.dart';
import '../domain/registration.dart';
import 'attendee_page.dart';
import 'cci_nav.dart';
import 'country_picker_sheet.dart';
import 'scope.dart';
import 'widgets.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _shirtSize = TextEditingController();
  final _ministry = TextEditingController();
  final _notes = TextEditingController();
  var _country = defaultDialCountry;
  var _needsRefreshment = false;
  var _boughtShirt = false;
  var _paymentMethod = 'Transferencia';
  var _saving = false;
  String? _nameError;
  String? _phoneError;
  String? _emailError;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _shirtSize.dispose();
    _ministry.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickCountry() async {
    final selected = await showCountryPickerSheet(context, selected: _country);
    if (selected != null) setState(() => _country = selected);
  }

  Future<void> _save() async {
    final nameMessage = nameError(_name.text);
    final phoneMessage = phoneError(_phone.text, country: _country);
    final mailMessage = emailError(_email.text);
    setState(() {
      _nameError = nameMessage;
      _phoneError = phoneMessage;
      _emailError = mailMessage;
    });
    if (nameMessage != null || phoneMessage != null || mailMessage != null) {
      return;
    }

    setState(() => _saving = true);
    final store = AttendeesScope.of(context);
    final result = await store.register(
      name: _name.text,
      phone: normalizePhone(_phone.text, dialCode: _country.dialCode),
      email: cleanEmail(_email.text),
      needsRefreshment: _needsRefreshment,
      boughtShirt: _boughtShirt || _shirtSize.text.trim().isNotEmpty,
      shirtSize: _shirtSize.text.trim().toUpperCase(),
      ministry: _ministry.text,
      notes: _notes.text,
      paymentMethod: _paymentMethod,
    );
    if (!mounted) return;
    setState(() => _saving = false);

    final duplicate = result.duplicate;
    final created = result.attendee;
    if (duplicate != null) {
      final eventLabel = store.eventNameFor(duplicate.eventId) ?? 'este evento';
      final open = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: CciColors.card,
          title: const Text('Ya está registrado'),
          content: Text(
            '${duplicate.name} ya tiene pase en “$eventLabel” con este correo. '
            'Mismo nombre o celular sí se permiten si el correo es distinto.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cerrar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Ver pase'),
            ),
          ],
        ),
      );
      if (open == true && mounted) {
        await cciPushReplacement<void, void>(
          context,
          AttendeePage(id: duplicate.id),
        );
      }
      return;
    }

    if (created == null || !mounted) return;
    await cciPushReplacement<void, void>(
      context,
      AttendeePage(id: created.id, autoDeliver: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final eventName = AttendeesScope.of(context).selectedEvent?.name;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Registrar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (eventName != null) ...[
            Text(
              'Evento: $eventName',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: CciColors.orange,
              ),
            ),
            const SizedBox(height: 8),
          ],
          const Text(
            'Nombre, celular y correo. El correo no se puede repetir en el mismo evento (mismo nombre o celular sí). Al guardar se crea el QR y se envía el pase por email.',
            style: TextStyle(color: CciColors.muted, height: 1.35),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Nombre',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Correo',
              hintText: 'nombre@correo.com',
              errorText: _emailError,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(_country.localLength),
            ],
            decoration: InputDecoration(
              labelText: 'Celular',
              hintText: '${_country.localLength} dígitos',
              errorText: _phoneError,
              prefixIcon: InkWell(
                onTap: _pickCountry,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CountryBadge(iso: _country.iso, selected: true),
                      const SizedBox(width: 8),
                      Text(
                        '+${_country.dialCode}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const Icon(
                        Icons.expand_more,
                        size: 18,
                        color: CciColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Container(width: 1, height: 22, color: CciColors.line),
                    ],
                  ),
                ),
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 0,
                minHeight: 0,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Toca HN / +504 para cambiar el país. Honduras usa 8 dígitos.',
            style: TextStyle(
              color: CciColors.muted.withValues(alpha: 0.9),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 18),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Necesita refrigerio'),
            value: _needsRefreshment,
            activeThumbColor: CciColors.orange,
            onChanged: _saving
                ? null
                : (value) => setState(() => _needsRefreshment = value),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Pagó camisa'),
            value: _boughtShirt,
            activeThumbColor: CciColors.orange,
            onChanged: _saving
                ? null
                : (value) => setState(() => _boughtShirt = value),
          ),
          if (_boughtShirt) ...[
            TextField(
              controller: _shirtSize,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Talla',
                hintText: 'S / M / L / XL',
              ),
            ),
            const SizedBox(height: 14),
          ],
          DropdownButtonFormField<String>(
            initialValue: _paymentMethod,
            decoration: const InputDecoration(labelText: 'Método de pago'),
            items: const [
              DropdownMenuItem(
                value: 'Transferencia',
                child: Text('Transferencia'),
              ),
              DropdownMenuItem(value: 'Efectivo', child: Text('Efectivo')),
              DropdownMenuItem(value: 'Otro', child: Text('Otro')),
            ],
            onChanged: _saving
                ? null
                : (value) {
                    if (value == null) return;
                    setState(() => _paymentMethod = value);
                  },
          ),
          if (_paymentMethod == 'Efectivo') ...[
            const SizedBox(height: 8),
            const Text(
              'Con efectivo no se envía correo: confirma el cobro y envía el pase a mano.',
              style: TextStyle(color: CciColors.warn, height: 1.35),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _ministry,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Ministerio / área (opcional)',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _notes,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Notas (opcional)'),
          ),
          const SizedBox(height: 24),
          CciButton(
            label: _saving
                ? 'Guardando...'
                : _paymentMethod == 'Efectivo'
                ? 'Crear pase (sin correo)'
                : 'Crear y enviar pase',
            icon: Icons.mark_email_read_outlined,
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}

class _CountryBadge extends StatelessWidget {
  const _CountryBadge({required this.iso, required this.selected});

  final String iso;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected
            ? CciColors.orange.withValues(alpha: 0.2)
            : const Color(0xFF1C1C1C),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: selected ? CciColors.orange : CciColors.line),
      ),
      child: Text(
        iso,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: selected ? CciColors.orange : CciColors.white,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
