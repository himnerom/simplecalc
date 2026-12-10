import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:provider/provider.dart';

import 'package:simple_calculator/services/calculator_service.dart';
import 'package:simple_calculator/services/clipboard_service.dart';
import 'package:simple_calculator/services/screen_service.dart';
import 'package:simple_calculator/services/shape_service.dart';
import 'package:simple_calculator/services/themes_service.dart';

class CalcDrawerHistory extends StatelessWidget {
  const CalcDrawerHistory({super.key});

  static const double maxWidth = 310;

  /// Same symbols as the on-screen buttons
  static String operatorSymbol(String operator) => switch (operator) {
    '*' => '✕',
    '/' => '÷',
    _ => operator,
  };

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemesService>().theme;
    final double borderRadius = context.watch<ShapeService>().borderRadius;
    final List<HistoryEntry> history = context
        .watch<CalculatorService>()
        .history;
    final screen = ScreenService(context);
    final double factor = screen.width < (maxWidth + 80)
        ? screen.width / (maxWidth + 80)
        : 1;

    final double dialogWidth = maxWidth * factor;

    return Dialog(
      clipBehavior: Clip.antiAlias,
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: 40 * factor,
        vertical: 24 * factor,
      ),
      constraints: BoxConstraints(maxWidth: dialogWidth),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius * factor),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double contentFactor = constraints.maxWidth < maxWidth
              ? constraints.maxWidth / maxWidth
              : 1;

          return Card(
            color: theme.resBackgroundColor,
            elevation: 0,
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius * factor),
              side: BorderSide(
                color: theme.btn2BackgroundColor,
                width: 6 * contentFactor,
              ),
            ),
            child: SizedBox(
              width: double.infinity,
              height: screen.height * 0.45,
              child: Column(
                children: [
                  Container(
                    height: screen.height * 0.025 * contentFactor,
                    width: double.infinity,
                    color: theme.btn2BackgroundColor,
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      itemCount: history.length,
                      itemBuilder: (context, idx) {
                        final HistoryEntry entry = history[idx];
                        final TextStyle calcStyle = TextStyle(
                          color: theme.resTextColor.withOpacity(0.6),
                          fontSize: 14 * contentFactor,
                          fontWeight: FontWeight.w600,
                        );

                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Slidable(
                              key: ObjectKey(entry),
                              endActionPane: ActionPane(
                                motion: const ScrollMotion(),
                                children: [
                                  /// Copy result
                                  SlidableAction(
                                    onPressed: (_) => ClipboardService.copy(
                                      context,
                                      entry.result,
                                    ),
                                    backgroundColor: theme.btn1BackgroundColor,
                                    foregroundColor: theme.btn1TextColor,
                                    icon: Icons.copy_rounded,
                                  ),

                                  /// Remove row
                                  CustomSlidableAction(
                                    onPressed: (_) {
                                      context
                                          .read<CalculatorService>()
                                          .removeFromHistory(idx);
                                      if (history.length <= 1) {
                                        Navigator.of(context).pop();
                                      }
                                    },
                                    backgroundColor: theme.btn2BackgroundColor,
                                    foregroundColor: theme.btn2TextColor,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        const Icon(Icons.content_paste_rounded),
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 4,
                                          ),
                                          child: Icon(
                                            Icons.close_rounded,
                                            size: 12,
                                            color: theme.btn2TextColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              child: InkWell(
                                splashFactory: NoSplash.splashFactory,
                                highlightColor: theme.secondaryColor
                                    .withOpacity(0.1),
                                onLongPress: () => ClipboardService.copy(
                                  context,
                                  entry.result,
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 24 * contentFactor,
                                    vertical: 10 * contentFactor,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      /// Calculation
                                      Flexible(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              ' ${entry.nb1}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: calcStyle,
                                            ),
                                            Text(
                                              '${operatorSymbol(entry.operator)}${entry.nb2}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: calcStyle,
                                            ),
                                          ],
                                        ),
                                      ),
                                      SizedBox(width: 16 * contentFactor),

                                      /// Result
                                      Expanded(
                                        flex: 2,
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerRight,
                                            child: Text(
                                              entry.result,
                                              maxLines: 1,
                                              style: TextStyle(
                                                color: theme.resTextColor,
                                                fontSize: 28 * contentFactor,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            /// Underline, also below the last row
                            Container(
                              height: 1.5 * contentFactor,
                              width: double.infinity,
                              color: theme.resBorderColor,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Container(
                    height: screen.height * 0.025 * contentFactor,
                    width: double.infinity,
                    color: theme.btn2BackgroundColor,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
