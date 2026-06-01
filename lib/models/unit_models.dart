// lib/panels/alumno/unit_models.dart
//
// Modelos compartidos entre learning_path_screen, exercise_player_screen,
// unit_nodes_screen y theory_lesson_screen.
// Al tener una sola definición, Dart nunca genera el error de tipos duplicados.

import 'package:flutter/material.dart';

// ─── Modelo de grupo ──────────────────────────────────────────────────────────

class GroupInfo {
  final String? groupId;
  final String? groupName;
  final String? groupCode;
  final List<int> enabledUnits;

  const GroupInfo({
    this.groupId,
    this.groupName,
    this.groupCode,
    this.enabledUnits = const [],
  });

  bool get hasGroup => groupId != null;
}

// ─── Modelo de unidad ─────────────────────────────────────────────────────────

class UnitDef {
  final int index;
  final String unitNum, title, subtitle;
  final IconData icon;
  final Color color;
  final double progress;
  final int streak; // nodos completados de 16

  const UnitDef({
    required this.index,
    required this.unitNum,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.progress,
    required this.streak,
  });
}