import 'package:flutter/cupertino.dart';

import '../theme/sprout_theme.dart';

Future<bool> confirmDeletion(
  BuildContext context, {
  required String title,
  String? message,
}) async =>
    await showCupertinoDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (context) => CupertinoTheme(
        data: const CupertinoThemeData(primaryColor: SproutColors.green),
        child: CupertinoAlertDialog(
          title: Text(title),
          content: message == null ? null : Text(message),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    ) ??
    false;
