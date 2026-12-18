// Modified by changan0617. See docs/campus-flow.md.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flying_kxz/ui/ui.dart';

class BackCurWeekButton extends StatelessWidget {
  final int weekOffset;
  final VoidCallback onTap;

  const BackCurWeekButton({
    Key? key,
    required this.weekOffset,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final visible = weekOffset != 0;
    final radius = BorderRadius.circular(100);
    return Positioned(
      left: 0,
      right: 0,
      bottom: 4,
      child: Center(
        child: IgnorePointer(
          ignoring: !visible,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: !visible
                ? const SizedBox.shrink()
                : GestureDetector(
                    onTap: onTap,
                    behavior: HitTestBehavior.opaque,
                    child: ClipRRect(
                      borderRadius: radius,
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          decoration: BoxDecoration(
                            color: const Color(0x1AFFFFFF),
                            borderRadius: radius,
                            border: Border.all(color: Colors.white24, width: 0.5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FlyText.mini30('回到本周', color: Colors.white),
                              const SizedBox(width: 9),
                              Icon(
                                weekOffset > 0 ? Icons.arrow_upward : Icons.arrow_downward,
                                size: 10,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
