// lib/models/ejercicio.dart

enum TipoPregunta {
  opcionMultiple,
  casillasVerif,
  respuestaCorta,
  verdaderoFalso,
  respuestaLarga,
}

class Pregunta {
  final String id;
  final String texto;
  final TipoPregunta tipo;
  final List<String> opciones;
  final List<int> respuestasCorrectas;
  final bool requerida;
  final int puntos;

  const Pregunta({
    required this.id,
    required this.texto,
    required this.tipo,
    this.opciones = const [],
    this.respuestasCorrectas = const [],
    this.requerida = true,
    this.puntos = 1,
  });

  factory Pregunta.fromMap(Map<String, dynamic> m) => Pregunta(
        id:                  m['id']      ?? '',
        texto:               m['texto']   ?? '',
        tipo:                _tipoFromString(m['tipo'] ?? 'opcionMultiple'),
        opciones:            List<String>.from(m['opciones'] ?? []),
        respuestasCorrectas: List<int>.from(m['respuestasCorrectas'] ?? []),
        requerida:           m['requerida'] ?? true,
        puntos:              m['puntos']    ?? 1,
      );

  Map<String, dynamic> toMap() => {
        'id':                  id,
        'texto':               texto,
        'tipo':                tipo.name,
        'opciones':            opciones,
        'respuestasCorrectas': respuestasCorrectas,
        'requerida':           requerida,
        'puntos':              puntos,
      };

  static TipoPregunta _tipoFromString(String s) {
    switch (s) {
      case 'casillasVerif':  return TipoPregunta.casillasVerif;
      case 'respuestaCorta': return TipoPregunta.respuestaCorta;
      case 'verdaderoFalso': return TipoPregunta.verdaderoFalso;
      case 'respuestaLarga': return TipoPregunta.respuestaLarga;
      default:               return TipoPregunta.opcionMultiple;
    }
  }
}

class Ejercicio {
  final String id;
  final String titulo;
  final String? descripcion;
  final String? grupoId;
  final String? grupoNombre;
  final String creadoPor;
  final List<Pregunta> preguntas;
  final DateTime? fechaLimite;
  final bool publicado;
  final int tiempoLimiteMin;
  final DateTime createdAt;

  const Ejercicio({
    required this.id,
    required this.titulo,
    this.descripcion,
    this.grupoId,
    this.grupoNombre,
    required this.creadoPor,
    this.preguntas = const [],
    this.fechaLimite,
    this.publicado = false,
    this.tiempoLimiteMin = 0,
    required this.createdAt,
  });

  int get puntajeTotal => preguntas.fold(0, (sum, p) => sum + p.puntos);

  factory Ejercicio.fromMap(Map<String, dynamic> d) => Ejercicio(
        id:              d['id']               ?? '',
        titulo:          d['titulo']           ?? '',
        descripcion:     d['descripcion'],
        grupoId:         d['grupo_id'],
        grupoNombre:     d['grupo_nombre'],
        creadoPor:       d['creado_por']       ?? '',
        preguntas:       (d['preguntas'] as List? ?? [])
                             .map((p) => Pregunta.fromMap(p as Map<String, dynamic>))
                             .toList(),
        fechaLimite:     d['fecha_limite'] != null
            ? DateTime.parse(d['fecha_limite'] as String)
            : null,
        publicado:       d['publicado']        ?? false,
        tiempoLimiteMin: d['tiempo_limite_min'] ?? 0,
        createdAt:       d['created_at'] != null
            ? DateTime.parse(d['created_at'] as String)
            : DateTime.now(),
      );

  Map<String, dynamic> toMap() => {
        'titulo':            titulo,
        'descripcion':       descripcion,
        'grupo_id':          grupoId,
        'grupo_nombre':      grupoNombre,
        'creado_por':        creadoPor,
        'preguntas':         preguntas.map((p) => p.toMap()).toList(),
        'fecha_limite':      fechaLimite?.toIso8601String(),
        'publicado':         publicado,
        'tiempo_limite_min': tiempoLimiteMin,
      };
}