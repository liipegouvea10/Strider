import 'package:flutter/material.dart';
import 'strider_ui.dart';

Future<void> ampliarAvatar(
  BuildContext context, {
  required String avatar,
  String? frame,
  int prestige = 0,
  bool seloPrestigio3D = false,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Fechar foto',
  barrierColor: Colors.black.withValues(alpha: .92),
  pageBuilder: (context, _, _) => SafeArea(
    child: Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            minScale: .7,
            maxScale: 4,
            child: Center(
              child: StriderAvatar(
                avatar: avatar,
                frameId: frame,
                prestigio: prestige,
                seloPrestigio3D: seloPrestigio3D,
                radius: (MediaQuery.sizeOf(context).shortestSide * .36).clamp(
                  60,
                  240,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 8,
          right: 12,
          child: IconButton(
            tooltip: 'Fechar foto',
            icon: const Icon(Icons.close, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ],
    ),
  ),
);
