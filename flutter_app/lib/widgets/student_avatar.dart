import 'dart:io';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/media_storage_service.dart';

/// Avatar reutilizable para estudiantes: muestra su foto local si existe o un
/// círculo con iniciales y color estable derivado de su ID.
class StudentAvatar extends StatelessWidget {
  final Student student;
  final double radius;

  const StudentAvatar({
    super.key,
    required this.student,
    this.radius = 16,
  });

  static const _palette = [
    Color(0xFF1F4E8C),
    Color(0xFF0B6B55),
    Color(0xFF7C3AED),
    Color(0xFFB45309),
    Color(0xFF0E7490),
    Color(0xFFBE185D),
    Color(0xFF4338CA),
    Color(0xFF15803D),
  ];

  Color _colorFor(String seed) {
    var hash = 0;
    for (final code in seed.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return _palette[hash % _palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final path = MediaStorageService.cachedAvatarPath(student.photoFile);
    if (path != null) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: FileImage(File(path)),
      );
    }
    final bg = _colorFor(student.id);
    return CircleAvatar(
      radius: radius,
      backgroundColor: bg.withValues(alpha: 0.16),
      child: Text(
        student.initials,
        style: TextStyle(
          color: bg,
          fontWeight: FontWeight.w800,
          fontSize: (radius * 0.72).clamp(9.0, 22.0),
        ),
      ),
    );
  }
}
