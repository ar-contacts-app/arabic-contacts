import 'dart:io';

import 'package:flutter/material.dart';
import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/contact.dart';
import '../data/contact_db.dart';
import 'delete_dialog.dart';
import 'glass.dart';
import 'icons.dart';

/// What the edit sheet hands back to the page.
class EditOutcome {
  final Contact contact;
  final bool deleted;
  const EditOutcome.saved(this.contact) : deleted = false;
  const EditOutcome.deleted(this.contact) : deleted = true;
}

/// Centered floating glass card (not a bottom sheet). Returns the saved
/// contact, so the page can add it to the list it already has.
Future<Contact?> showAddContactDialog(BuildContext context) =>
    showGeneralDialog<Contact>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'إغلاق',
      barrierColor: const Color(0x47283C5A),
      transitionDuration: const Duration(milliseconds: 180),
      transitionBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
            scale: Tween(begin: .96, end: 1.0).animate(a), child: child),
      ),
      pageBuilder: (_, __, ___) => const _ContactForm(),
    );

/// Same card, prefilled, with a delete button. Long-press opens this.
Future<EditOutcome?> showEditContactDialog(
        BuildContext context, Contact contact) =>
    showGeneralDialog<EditOutcome>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'إغلاق',
      barrierColor: const Color(0x47283C5A),
      transitionDuration: const Duration(milliseconds: 180),
      transitionBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
            scale: Tween(begin: .96, end: 1.0).animate(a), child: child),
      ),
      pageBuilder: (_, __, ___) => _ContactForm(existing: contact),
    );

class _ContactForm extends StatefulWidget {
  final Contact? existing;
  const _ContactForm({this.existing});

  @override
  State<_ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<_ContactForm> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  String? _photo;
  bool _busy = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.existing?.name ?? '');
    _phone = TextEditingController(text: widget.existing?.phone ?? '');
    _photo = widget.existing?.photoPath;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// Opens the gallery directly (no camera choice, no crop screen), then
  /// center-crops to a square and resizes to exactly 512x512 so every saved
  /// avatar is a true square image.
  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (x == null) return;
      final bytes = await File(x.path).readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return;
      final upright = img.bakeOrientation(decoded);
      final side = math.min(upright.width, upright.height);
      final square = img.copyResize(
        img.copyCrop(
          upright,
          x: (upright.width - side) ~/ 2,
          y: (upright.height - side) ~/ 2,
          width: side,
          height: side,
        ),
        width: 512,
        height: 512,
      );
      final jpg = img.encodeJpg(square, quality: 90);
      final dir = await getApplicationDocumentsDirectory();
      final dest = p.join(dir.path, 'photo_${DateTime.now().microsecondsSinceEpoch}.jpg');
      await File(dest).writeAsBytes(jpg, flush: true);
      if (mounted) setState(() => _photo = dest);
    } catch (_) {}
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    if (name.isEmpty || phone.isEmpty || _busy) return;
    _busy = true;
    final old = widget.existing;
    var saved = old == null
        ? Contact(
            name: name,
            phone: phone,
            photoPath: _photo,
            createdAt: DateTime.now().millisecondsSinceEpoch,
          )
        : old.copyWith(name: name, phone: phone, photoPath: _photo);
    try {
      if (old == null) {
        final id = await ContactDb.instance.insert(saved);
        saved = Contact(
          id: id,
          name: saved.name,
          phone: saved.phone,
          photoPath: saved.photoPath,
          favorite: saved.favorite,
          createdAt: saved.createdAt,
        );
      } else {
        await ContactDb.instance.update(saved);
      }
    } catch (_) {
      _busy = false;
      return;
    }
    if (!mounted) return;
    Navigator.pop(context, _isEdit ? EditOutcome.saved(saved) : saved);
  }

  Future<void> _delete() async {
    final old = widget.existing;
    if (old == null) return;
    final ok = await showDeleteDialog(context, _name.text.trim());
    if (ok != true || !mounted) return;
    try {
      if (old.id != null) await ContactDb.instance.delete(old.id!);
    } catch (_) {}
    if (!mounted) return;
    Navigator.pop(context, EditOutcome.deleted(old));
  }

  Widget _field(TextEditingController c, String hint,
          {TextInputType? type, bool ltr = false}) =>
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
    // Plain padding, not an animation: v1.0.2 animated this over 150ms, so
    // every frame of the keyboard slide rebuilt a full-screen blurred card.
    final kb = MediaQuery.viewInsetsOf(context).bottom;
    return Material(
      type: MaterialType.transparency,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(bottom: kb),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Glass(
                radius: 40,
                opacity: .4,
                frost: true,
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
                              color: Colors.white.withOpacity(.6),
                              shape: BoxShape.circle),
                          child: svg(closeSvg, 18),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                          _isEdit ? 'تعديل جهة الاتصال' : 'إضافة جهة اتصال',
                          style: const TextStyle(fontSize: 22, color: ink)),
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
                            ? DecorationImage(
                                image: ResizeImage(FileImage(File(_photo!)),
                                    width: 260, height: 260),
                                fit: BoxFit.cover)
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
                          BoxShadow(
                              color: Color(0x4D3A70E8),
                              blurRadius: 14,
                              offset: Offset(0, 5)),
                        ],
                      ),
                      child: const Text('حفظ على الجهاز',
                          style: TextStyle(fontSize: 17, color: Colors.white)),
                    ),
                  ),
                  if (_isEdit) ...[
                    const SizedBox(height: 10),
                    GestureDetector(
                      key: const Key('editDelete'),
                      onTap: _delete,
                      child: Container(
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0x1FE2453C),
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            svg(trashSvg, 17),
                            const SizedBox(width: 7),
                            const Text('حذف جهة الاتصال',
                                style: TextStyle(
                                    fontSize: 15.5,
                                    color: Color(0xFFE2453C))),
                          ],
                        ),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
