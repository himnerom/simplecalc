import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:simple_calculator/services/screen_service.dart';
import 'package:simple_calculator/services/themes_service.dart';

class ClipboardService {
  /// Copies [text] and confirms it with the copy snackbar
  static void copy(BuildContext context, String text) {
    final theme = context.read<ThemesService>().theme;
    final screen = ScreenService(context);

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: theme.btn2BackgroundColor,
        duration: const Duration(seconds: 2),
        content: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(
            Icons.assignment_turned_in_rounded,
            color: theme.btn2TextColor,
            size: screen.baseFontSize * 1.25,
          ),
        ),
      ),
    );
  }
}
