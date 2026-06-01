// lib/models/grupo.dart

class Grupo {
  final String id;
  final String nombre;
  final String? codigo;
  final String? docenteId;
  final String? docenteName;
  final String? carrera;
  final int capacidad;
  final List<String> asignaciones;
  final String? periodo;
  final String? logoUrl;
  final int alumnosCount;
  final List<int> enabledUnits;

  const Grupo({
    required this.id,
    required this.nombre,
    this.codigo,
    this.docenteId,
    this.docenteName,
    this.carrera,
    this.capacidad = 40,
    this.asignaciones = const [],
    this.periodo,
    this.logoUrl,
    this.alumnosCount = 0,
    this.enabledUnits = const [],
  });

  factory Grupo.fromMap(Map<String, dynamic> d) => Grupo(
        id:           d['id']           ?? '',
        nombre:       d['nombre']       ?? '',
        codigo:       d['codigo'],
        docenteId:    d['docente_id'],
        docenteName:  d['docente_name'],
        carrera:      d['carrera'],
        capacidad:    d['capacidad']     ?? 40,
        asignaciones: List<String>.from(d['asignaciones'] ?? []),
        periodo:      d['periodo'],
        logoUrl:      d['logo_url'],
        alumnosCount: d['alumnos_count'] ?? 0,
        enabledUnits: List<int>.from(d['enabled_units'] ?? []),
      );

  Map<String, dynamic> toMap() => {
        'nombre':        nombre,
        'codigo':        codigo,
        'docente_id':    docenteId,
        'docente_name':  docenteName,
        'carrera':       carrera,
        'capacidad':     capacidad,
        'asignaciones':  asignaciones,
        'periodo':       periodo,
        'logo_url':      logoUrl,
        'alumnos_count': alumnosCount,
        'enabled_units': enabledUnits,
      };
}