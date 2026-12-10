import 'package:flutter/material.dart';

import '../models/partida.dart';

class PartidaStatusBadge extends StatelessWidget {
  const PartidaStatusBadge({
    super.key,
    required this.status,
  });

  final PartidaStatus status;

  @override
  Widget build(BuildContext context) {
    final (bgColor, textColor, icon) = switch (status) {
      PartidaStatus.aberta => (
          const Color(0xFFE6F6EC),
          const Color(0xFF136F3A),
          Icons.lock_open_rounded,
        ),
      PartidaStatus.fechada => (
          const Color(0xFFFFF3E0),
          const Color(0xFFB25E09),
          Icons.lock_rounded,
        ),
      PartidaStatus.finalizada => (
          const Color(0xFFECEFF1),
          const Color(0xFF455A64),
          Icons.flag_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: textColor),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
