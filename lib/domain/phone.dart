part 'dial_countries.dart';

class DialCountry {
  const DialCountry({
    required this.name,
    required this.dialCode,
    required this.iso,
    required this.localLength,
  });

  final String name;
  final String dialCode;

  /// Código ISO corto (HN, MX…). Las banderas emoji no se ven bien en simulador iOS.
  final String iso;
  final int localLength;

  String get label => '$iso +$dialCode';
}

const defaultDialCountry = DialCountry(
  name: 'Honduras',
  dialCode: '504',
  iso: 'HN',
  localLength: 8,
);

DialCountry dialCountryByCode(String dialCode) {
  for (final country in dialCountries) {
    if (country.dialCode == dialCode) return country;
  }
  return defaultDialCountry;
}

DialCountry? dialCountryByIso(String iso) {
  final code = iso.toUpperCase();
  for (final country in dialCountries) {
    if (country.iso == code) return country;
  }
  return null;
}

String digitsOnly(String raw) => raw.replaceAll(RegExp(r'\D'), '');

String _fold(String value) {
  return value
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ñ', 'n');
}

/// Filtra países por nombre, ISO o lada (como el buscador de iOS).
List<DialCountry> filterDialCountries(String query) {
  final raw = query.trim();
  if (raw.isEmpty) return dialCountries;
  final needle = _fold(raw);
  final digits = digitsOnly(raw);
  return dialCountries
      .where((country) {
        if (digits.isNotEmpty && country.dialCode.contains(digits)) return true;
        if (_fold(country.name).contains(needle)) return true;
        if (country.iso.toLowerCase().contains(needle)) return true;
        if ('+${country.dialCode}'.contains(raw)) return true;
        return false;
      })
      .toList(growable: false);
}

/// Guarda el celular con lada internacional (solo dígitos).
/// Sin [dialCode]: 8 dígitos → Honduras, 10 dígitos → México.
String normalizePhone(String raw, {String? dialCode}) {
  final digits = digitsOnly(raw);
  if (dialCode != null && dialCode.isNotEmpty) {
    if (digits.startsWith(dialCode)) return digits;
    return '$dialCode$digits';
  }
  if (digits.length == 8) return '504$digits';
  if (digits.length == 10) return '52$digits';
  return digits;
}

String? phoneError(String raw, {DialCountry? country}) {
  final digits = digitsOnly(raw);
  if (digits.isEmpty) return 'Escribe el celular.';

  if (country != null) {
    final local = digits.startsWith(country.dialCode)
        ? digits.substring(country.dialCode.length)
        : digits;
    // Exacto en países de longitud fija conocida; margen en el resto (como iOS).
    final strict =
        country.localLength <= 10 &&
        const {
          'HN',
          'SV',
          'GT',
          'NI',
          'CR',
          'MX',
          'US',
          'CA',
          'ES',
        }.contains(country.iso);
    if (strict) {
      if (local.length != country.localLength) {
        return 'En ${country.name} el celular lleva ${country.localLength} dígitos.';
      }
    } else {
      final minLen = (country.localLength - 2).clamp(4, 12);
      final maxLen = (country.localLength + 2).clamp(6, 15);
      if (local.length < minLen || local.length > maxLen) {
        return 'Revisa el número de ${country.name}.';
      }
    }
    return null;
  }

  if (digits.length < 8) return 'El celular necesita al menos 8 dígitos.';
  if (digits.length > 15) return 'El celular tiene demasiados dígitos.';
  return null;
}

String formatPhone(String digits) {
  final value = digitsOnly(digits);
  if (value.length == 11 && value.startsWith('504')) {
    final local = value.substring(3);
    return '+504 ${local.substring(0, 4)} ${local.substring(4)}';
  }
  if (value.length == 12 && value.startsWith('52')) {
    final local = value.substring(2);
    return '+52 ${local.substring(0, 2)} ${local.substring(2, 6)} ${local.substring(6)}';
  }
  if (value.length == 10) {
    return '${value.substring(0, 2)} ${value.substring(2, 6)} ${value.substring(6)}';
  }
  if (value.isEmpty) return '';
  return '+$value';
}

String formatWhen(DateTime date) {
  const months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];
  final local = date.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day} ${months[local.month - 1]} ${local.year}, $hour:$minute';
}
