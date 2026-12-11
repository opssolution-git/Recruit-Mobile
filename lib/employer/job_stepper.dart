import 'package:flutter/material.dart';

import '../i18n.dart';
import '../theme.dart';

class JobStepper extends StatelessWidget {
  const JobStepper({super.key, required this.step, required this.onStep, this.enabled = true});
  final int step;
  final ValueChanged<int> onStep;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final labels = [t('Details'), t('Description'), t('Interview questions')];
    final icons = [Icons.work_outline_rounded, Icons.description_outlined, Icons.chat_bubble_outline_rounded];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: XC.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                label: t('Step {n} of 3: {label}', {'n': i + 1, 'label': labels[i]}),
                selected: i == step,
                button: i < step && enabled,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: i < step && enabled ? () => onStep(i) : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 34,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      height: 2,
                                      color: i == 0
                                          ? Colors.transparent
                                          : i <= step
                                          ? XC.primary
                                          : XC.line,
                                    ),
                                  ),
                                  Expanded(
                                    child: Container(
                                      height: 2,
                                      color: i == labels.length - 1
                                          ? Colors.transparent
                                          : i < step
                                          ? XC.primary
                                          : XC.line,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i == step
                                      ? XC.primary
                                      : i < step
                                      ? XC.primarySoft
                                      : XC.bg,
                                  border: Border.all(color: i <= step ? XC.primary : XC.line, width: i == step ? 2 : 1),
                                ),
                                child: Icon(
                                  i < step ? Icons.check_rounded : icons[i],
                                  size: 17,
                                  color: i == step
                                      ? Colors.white
                                      : i < step
                                      ? XC.primary
                                      : XC.ink3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          labels[i],
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, height: 1.25, fontWeight: i == step ? FontWeight.w700 : FontWeight.w500, color: i == step ? XC.primaryDark : XC.ink2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
