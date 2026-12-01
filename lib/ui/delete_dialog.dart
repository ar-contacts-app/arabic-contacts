import 'package:flutter/material.dart';
import 'glass.dart';
import 'icons.dart';

/// Glass confirm card for deleting a contact. Returns true when confirmed.
Future<bool?> showDeleteDialog(BuildContext context, String name) =>
    showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'إغلاق',
      barrierColor: const Color(0x47283C5A),
      transitionDuration: const Duration(milliseconds: 180),
      transitionBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
            scale: Tween(begin: .94, end: 1.0).animate(a), child: child),
      ),
      pageBuilder: (_, __, ___) => _DeleteCard(name: name),
    );

class _DeleteCard extends StatelessWidget {
  final String name;
  const _DeleteCard({required this.name});

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 34),
              child: Glass(
                radius: 34,
                opacity: .5,
                frost: true,
                blur: 24,
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 54,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                        color: Color(0xFFFBE0E0), shape: BoxShape.circle),
                    child: svg(trashSvg, 25),
                  ),
                  const SizedBox(height: 14),
                  const Text('حذف جهة الاتصال؟',
                      style: TextStyle(fontSize: 19, color: ink)),
                  const SizedBox(height: 6),
                  Text(name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, color: muted)),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.pop(context, true),
                        child: Container(
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE2453C),
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: const [
                              BoxShadow(
                                  color: Color(0x33E2453C),
                                  blurRadius: 12,
                                  offset: Offset(0, 4)),
                            ],
                          ),
                          child: const Text('حذف',
                              style: TextStyle(fontSize: 16, color: Colors.white)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.pop(context, false),
                        child: Container(
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .65),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: const Text('إلغاء',
                              style: TextStyle(fontSize: 16, color: ink)),
                        ),
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      );
}
