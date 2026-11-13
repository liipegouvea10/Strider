class DadosFisicos {
  const DadosFisicos({
    required this.pesoKg,
    required this.alturaCm,
    required this.idade,
    required this.genero,
  });
  final double pesoKg, alturaCm;
  final int idade;
  final String genero;
  static const generos = {
    'feminino': 'Feminino',
    'masculino': 'Masculino',
    'nao_binario': 'Não binário',
    'nao_informado': 'Prefiro não informar',
  };
  bool get valido =>
      pesoKg.isFinite &&
      pesoKg >= 20 &&
      pesoKg <= 400 &&
      alturaCm.isFinite &&
      alturaCm >= 80 &&
      alturaCm <= 250 &&
      idade >= 13 &&
      idade <= 120 &&
      generos.containsKey(genero);
  Map<String, dynamic> toMap() => {
    'weight_kg': pesoKg,
    'height_cm': alturaCm,
    'age_years': idade,
    'gender': genero,
  };
  static DadosFisicos? fromMap(dynamic map) {
    if (map is! Map ||
        map['weight_kg'] is! num ||
        map['height_cm'] is! num ||
        map['age_years'] is! num ||
        map['gender'] is! String) {
      return null;
    }
    final age = (map['age_years'] as num).toDouble();
    if (!age.isFinite || age != age.roundToDouble()) return null;
    final p = DadosFisicos(
      pesoKg: (map['weight_kg'] as num).toDouble(),
      alturaCm: (map['height_cm'] as num).toDouble(),
      idade: (map['age_years'] as num).toInt(),
      genero: map['gender'] as String,
    );
    return p.valido ? p : null;
  }
}
