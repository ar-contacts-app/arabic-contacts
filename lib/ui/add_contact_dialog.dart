import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../data/contact.dart';
import '../data/contact_db.dart';
import 'glass.dart';
import 'icons.dart';

/// Centered floating glass card (not a bottom sheet). Returns true if saved.
Future<bool?> showAddContactDialog(BuildContext context) =>
    showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'إغلاق',
      barrierColor: const Color(0x47283C5A),
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: .95, end: 1.0).animate(a), child: child),
      ),
      pageBuilder: (_, __, ___) => const _AddCard(),
    );

class _AddCard extends StatefulWidget {
  const _AddCard();
  @override
  State<_AddCard> createState() => _AddCardState();
}

class _AddCardState extends State<_AddCard> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _photo;
  bool _saving = false;

  Future<void> _pickPhoto() async {
    final src = await showDialog<ImageSource>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: const Color(0xFFEAF0FA),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        children: [
          SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, ImageSource.gallery),
              child: const Text('من المعرض', style: TextStyle(fontSize: 16, color: ink))),
          SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, ImageSource.camera),
              child: const Text('الكاميرا', style: TextStyle(fontSize: 16, color: ink))),
        ],
      ),
    );
    if (src == null) return;
    try {
      final x = await ImagePicker().pickImage(source: src, maxWidth: 800, imageQuality: 85);
      if (x == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final dest = p.join(dir.path, 'photo_${DateTime.now().microsecondsSinceEpoch}.jpg');
      await File(x.path).copy(dest);
      if (mounted) setState(() => _photo = dest);
    } catch (_) {}
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    if (name.isEmpty || phone.isEmpty || _saving) return;
    _saving = true;
    try {
      await ContactDb.instance.insert(Contact(
        name: name,
        phone: phone,
        photoPath: _photo,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ));
    } catch (_) {
      _saving = false;
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  Widget _field(TextEditingController c, String hint, {TextInputType? type, bool ltr = false}) =>
      Container(
        height: 58,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.6),
          borderRadius: BorderRadius.circular(29),
        ),
        alignment: Alignment.center,
        child: TextField(
          controller: c,
          keyboardType: type,
          textDirection: ltr ? TextDirection.ltr : null,
          textAlign: TextAlign.start,
          style: const TextStyle(fontSize: 16, color: ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 16, color: Color(0xFF667085)),
            border: InputBorder.none,
            isCollapsed: true,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final kb = MediaQuery.of(context).viewInsets.bottom;
    return Material(
      type: MaterialType.transparency,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          padding: EdgeInsets.only(bottom: kb),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Glass(
                radius: 40,
                opacity: .4,
                blur: 22,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Stack(alignment: Alignment.center, children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: Colors.white.withOpacity(.6), shape: BoxShape.circle),
                          child: svg(closeSvg, 18),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text('إضافة جهة اتصال',
                          style: TextStyle(fontSize: 22, color: ink)),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _pickPhoto,
                    child: Container(
                      width: 96,
                      height: 96,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD6E2FB),
                        shape: BoxShape.circle,
                        image: _photo != null
                            ? DecorationImage(image: FileImage(File(_photo!)), fit: BoxFit.cover)
                            : null,
                      ),
                      child: _photo == null ? svg(cameraSvg, 30) : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _pickPhoto,
                    child: const Text('إضافة صورة',
                        style: TextStyle(fontSize: 15, color: Color(0xFF2457D6))),
                  ),
                  const SizedBox(height: 14),
                  _field(_name, 'الاسم'),
                  _field(_phone, 'رقم الهاتف', type: TextInputType.phone),
                  const SizedBox(height: 2),
                  GestureDetector(
                    onTap: _save,
                    child: Container(
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: blue,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: const [
                          BoxShadow(color: Color(0x4D3A70E8), blurRadius: 14, offset: Offset(0, 5)),
                        ],
                      ),
                      child: const Text('حفظ على الجهاز',
                          style: TextStyle(fontSize: 17, color: Colors.white)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
