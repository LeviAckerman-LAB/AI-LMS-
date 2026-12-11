import 'package:flutter/material.dart';

import '../core/file_type_utils.dart';
import '../theme/app_theme.dart';

class FileTypeBadge extends StatelessWidget {
  const FileTypeBadge({
    super.key,
    required this.fileType,
    this.fileName,
    this.compact = false,
  });

  final String? fileType;
  final String? fileName;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final String label = FileTypeHelper.badgeFor(fileType, fileName);
    final IconData icon = FileTypeHelper.iconFor(fileType, fileName);

    if (compact) {
      return Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: palette.subtleFill,
          borderRadius: BorderRadius.circular(AppRadii.small),
          border: Border.all(color: palette.border),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 17, color: palette.textPrimary),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: palette.subtleFill,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: palette.textPrimary),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}
