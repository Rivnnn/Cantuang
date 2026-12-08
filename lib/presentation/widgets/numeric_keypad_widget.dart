import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class NumericKeypadWidget extends StatelessWidget {
  final ValueChanged<String> onDigitPressed;
  final VoidCallback onBackspacePressed;
  final VoidCallback onClearLongPressed;

  const NumericKeypadWidget({
    super.key,
    required this.onDigitPressed,
    required this.onBackspacePressed,
    required this.onClearLongPressed,
  });

  static const List<List<String>> _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['000', '0', 'BACKSPACE'],
  ];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(
          top: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: _rows.map((row) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: row.map((keyLabel) {
                final isBackspace = keyLabel == 'BACKSPACE';
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: SizedBox(
                      height: 46,
                      child: Material(
                        color: isBackspace
                            ? colorScheme.secondaryContainer
                            : colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            HapticFeedback.lightImpact();
                            if (isBackspace) {
                              onBackspacePressed();
                            } else {
                              onDigitPressed(keyLabel);
                            }
                          },
                          onLongPress: isBackspace
                              ? () {
                            HapticFeedback.mediumImpact();
                            onClearLongPressed();
                          }
                              : null,
                          child: Center(
                            child: isBackspace
                                ? Icon(
                              Icons.backspace_outlined,
                              size: 22,
                              color: colorScheme.onSecondaryContainer,
                            )
                                : Text(
                              keyLabel,
                              style: TextStyle(
                                fontSize: keyLabel == '000' ? 18 : 21,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }
}