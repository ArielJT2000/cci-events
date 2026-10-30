import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../domain/phone.dart';

/// Selector de país estilo iOS: hoja alta, buscador y lista completa.
Future<DialCountry?> showCountryPickerSheet(
  BuildContext context, {
  required DialCountry selected,
}) {
  return showModalBottomSheet<DialCountry>(
    context: context,
    backgroundColor: CciColors.card,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => CountryPickerSheet(selected: selected),
  );
}

class CountryPickerSheet extends StatefulWidget {
  const CountryPickerSheet({super.key, required this.selected});

  final DialCountry selected;

  @override
  State<CountryPickerSheet> createState() => _CountryPickerSheetState();
}

class _CountryPickerSheetState extends State<CountryPickerSheet> {
  final _search = TextEditingController();
  late List<DialCountry> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered = dialCountries;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _onQuery(String value) {
    setState(() => _filtered = filterDialCountries(value));
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.92;

    return SizedBox(
      height: height,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Código de país',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _search,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: (value) {
                _onQuery(value);
                setState(() {});
              },
              decoration: InputDecoration(
                hintText: 'Buscar país o código',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar',
                        onPressed: () {
                          _search.clear();
                          _onQuery('');
                          setState(() {});
                        },
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${_filtered.length} países',
                style: const TextStyle(color: CciColors.muted, fontSize: 13),
              ),
            ),
          ),
          const Divider(height: 1, color: CciColors.line),
          Expanded(
            child: _filtered.isEmpty
                ? const Center(
                    child: Text(
                      'Sin resultados',
                      style: TextStyle(color: CciColors.muted),
                    ),
                  )
                : ListView.separated(
                    itemCount: _filtered.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: CciColors.line),
                    itemBuilder: (context, index) {
                      final country = _filtered[index];
                      final selected =
                          country.iso == widget.selected.iso &&
                          country.dialCode == widget.selected.dialCode;
                      return ListTile(
                        leading: _CountryBadge(
                          iso: country.iso,
                          selected: selected,
                        ),
                        title: Text(country.name),
                        trailing: Text(
                          '+${country.dialCode}',
                          style: TextStyle(
                            color: selected
                                ? CciColors.orange
                                : CciColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        selected: selected,
                        selectedColor: CciColors.orange,
                        onTap: () => Navigator.pop(context, country),
                      );
                    },
                  ),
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
