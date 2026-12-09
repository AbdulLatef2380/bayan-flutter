import 'dart:math' as math;
import 'errors.dart';

const Map<String, Map<String, double>> unitFactors = {
  'Length': {
    'm': 1,
    'km': 1000,
    'cm': 0.01,
    'mm': 0.001,
    'mi': 1609.344,
    'yd': 0.9144,
    'ft': 0.3048,
    'in': 0.0254
  },
  'Weight': {
    'kg': 1,
    'g': 0.001,
    'mg': 1e-6,
    't': 1000,
    'lb': 0.45359237,
    'oz': 0.028349523125
  },
  'Temperature': {'°C': 0, '°F': 0, 'K': 0},
  'Area': {
    'm2': 1,
    'km2': 1e6,
    'ha': 1e4,
    'ft2': 0.09290304,
    'acre': 4046.8564224
  },
  'Volume': {
    'L': 1,
    'mL': 0.001,
    'm3': 1000,
    'gal': 3.785411784,
    'qt': 0.946352946,
    'cup': 0.2365882365,
    'fl oz': 0.0295735295625
  },
  'Data': {
    'B': 1,
    'KB': 1024,
    'MB': 1048576,
    'GB': 1073741824,
    'TB': 1099511627776
  },
  'Time': {'s': 1, 'min': 60, 'h': 3600, 'day': 86400, 'week': 604800},
  'Speed': {'m/s': 1, 'km/h': 1 / 3.6, 'mph': 0.44704, 'knot': 0.514444},
  'Pressure': {
    'Pa': 1,
    'kPa': 1000,
    'bar': 1e5,
    'atm': 101325,
    'psi': 6894.757293168,
    'mmHg': 133.322387415
  },
  'Energy': {
    'J': 1,
    'kJ': 1000,
    'cal': 4.184,
    'kcal': 4184,
    'Wh': 3600,
    'kWh': 3.6e6
  },
  'Power': {'W': 1, 'kW': 1000, 'hp': 745.69987158227},
  'Angle': {'deg': 1, 'rad': 180 / math.pi, 'grad': 0.9},
};

double convertUnit(
    String category, double value, String fromUnit, String toUnit) {
  final table = unitFactors[category];
  if (table == null ||
      !table.containsKey(fromUnit) ||
      !table.containsKey(toUnit)) {
    throw const CalcException(CalcError.invalid, 'Unknown unit or category');
  }
  if (category == 'Temperature') {
    final c = fromUnit == '°C'
        ? value
        : fromUnit == '°F'
            ? (value - 32.0) * 5.0 / 9.0
            : value - 273.15;
    return toUnit == '°C'
        ? c
        : toUnit == '°F'
            ? c * 9.0 / 5.0 + 32.0
            : c + 273.15;
  }
  return value * table[fromUnit]! / table[toUnit]!;
}
