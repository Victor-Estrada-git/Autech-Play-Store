// lib/models/unit_assignment.dart
//
// Modelo rico de asignación de unidad. Reemplaza el simple List<int>
// enabled_units del grupo por una entidad con estado, deadline y temas.

// ─── Estado de asignación ─────────────────────────────────────────────────────

enum AssignmentStatus {
  /// Visible y activa para el alumno.
  active,

  /// Expirada automáticamente al superar el deadline.
  expired,

  /// Deshabilitada manualmente por el profesor.
  disabled,

  /// Eliminación lógica (historial conservado).
  archived;

  static AssignmentStatus fromString(String s) =>
      AssignmentStatus.values.firstWhere(
        (e) => e.name == s,
        orElse: () => AssignmentStatus.active,
      );

  String get label => switch (this) {
        active   => 'Activa',
        expired  => 'Expirada',
        disabled => 'Deshabilitada',
        archived => 'Archivada',
      };

  bool get isVisible => this == AssignmentStatus.active;
}

// ─── Modelo ───────────────────────────────────────────────────────────────────

class UnitAssignment {
  final String id;
  final String groupId;

  /// Índice de la unidad (0-8, siendo 0 la unidad introductoria).
  final int unitIndex;

  /// Índices de los temas habilitados. Null = todos los temas habilitados.
  final List<int>? enabledTopics;

  final AssignmentStatus status;

  /// Fecha y hora límite. Null = sin límite.
  final DateTime? deadline;

  final String? assignedBy;
  final DateTime assignedAt;
  final DateTime updatedAt;
  final String? notes;

  const UnitAssignment({
    required this.id,
    required this.groupId,
    required this.unitIndex,
    this.enabledTopics,
    required this.status,
    this.deadline,
    this.assignedBy,
    required this.assignedAt,
    required this.updatedAt,
    this.notes,
  });

  // ── Propiedades derivadas ─────────────────────────────────────────────────

  bool get isActive   => status == AssignmentStatus.active;
  bool get isVisible  => status.isVisible;
  bool get hasDeadline => deadline != null;
  bool get allTopicsEnabled => enabledTopics == null;

  /// Tiempo restante hasta el deadline. Null si no tiene deadline o ya expiró.
  Duration? get timeRemaining {
    if (deadline == null) return null;
    final rem = deadline!.difference(DateTime.now());
    return rem.isNegative ? null : rem;
  }

  bool get isExpiredLocally =>
      deadline != null && DateTime.now().isAfter(deadline!);

  // ── Serialización ─────────────────────────────────────────────────────────

  factory UnitAssignment.fromMap(Map<String, dynamic> d) => UnitAssignment(
        id:             d['id']           as String,
        groupId:        d['group_id']     as String,
        unitIndex:      d['unit_index']   as int,
        enabledTopics:  d['enabled_topics'] != null
            ? List<int>.from(d['enabled_topics'] as List)
            : null,
        status:         AssignmentStatus.fromString(d['status'] as String? ?? 'active'),
        deadline:       d['deadline'] != null
            ? DateTime.parse(d['deadline'] as String)
            : null,
        assignedBy:     d['assigned_by'] as String?,
        assignedAt:     DateTime.parse(d['assigned_at'] as String),
        updatedAt:      DateTime.parse(d['updated_at'] as String),
        notes:          d['notes'] as String?,
      );

  Map<String, dynamic> toInsertMap() => {
        'group_id':       groupId,
        'unit_index':     unitIndex,
        'enabled_topics': enabledTopics,
        'status':         status.name,
        'deadline':       deadline?.toIso8601String(),
        'assigned_by':    assignedBy,
        'notes':          notes,
      };

  UnitAssignment copyWith({
    AssignmentStatus? status,
    DateTime? deadline,
    List<int>? enabledTopics,
    String? notes,
    bool clearDeadline = false,
    bool clearTopics = false,
  }) =>
      UnitAssignment(
        id:             id,
        groupId:        groupId,
        unitIndex:      unitIndex,
        enabledTopics:  clearTopics ? null : (enabledTopics ?? this.enabledTopics),
        status:         status ?? this.status,
        deadline:       clearDeadline ? null : (deadline ?? this.deadline),
        assignedBy:     assignedBy,
        assignedAt:     assignedAt,
        updatedAt:      DateTime.now(),
        notes:          notes ?? this.notes,
      );

  @override
  String toString() =>
      'UnitAssignment(unit: $unitIndex, status: ${status.name}, deadline: $deadline)';
}
