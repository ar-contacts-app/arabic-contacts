import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:url_launcher/url_launcher.dart';
import '../data/contact.dart';
import '../data/contact_db.dart';
import 'add_contact_dialog.dart';
import 'glass.dart';
import 'icons.dart';

enum SortMode { alpha, newest, oldest }

const _sortLabels = {
  SortMode.alpha: 'أبجديًا',
  SortMode.newest: 'الأحدث أولاً',
  SortMode.oldest: 'الأقدم أولاً',
};

class ContactsPage extends StatefulWidget {
  /// Only for tests/screenshots: skips the database when set.
  final List<Contact>? seed;
  const ContactsPage({super.key, this.seed});
  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  final _db = ContactDb.instance;
  List<Contact> _contacts = [];
  String _query = '';
  SortMode _sort = SortMode.alpha;
  bool _menuOpen = false;
  final _sortLink = LayerLink();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<Contact> list = [];
    try {
      list = widget.seed ?? await _db.all();
    } catch (_) {}
    if (mounted) setState(() => _contacts = list);
  }

  List<Contact> get _visible {
    final q = _query.trim().toLowerCase();
    final digits = q.replaceAll(RegExp(r'\s'), '');
    final list = _contacts.where((c) {
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.phone.replaceAll(RegExp(r'\s'), '').contains(digits);
    }).toList();
    switch (_sort) {
      case SortMode.alpha:
        list.sort((a, b) => a.name.compareTo(b.name));
      case SortMode.newest:
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case SortMode.oldest:
        list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
    return list;
  }

  Future<void> _toggleFav(Contact c) async {
    if (widget.seed != null) return;
    await _db.setFavorite(c.id!, !c.favorite);
    _load();
  }

  Future<void> _call(Contact c) async {
    final num = c.phone.replaceAll(RegExp(r'[^\d+]'), '');
    try {
      await launchUrl(Uri(scheme: 'tel', path: num));
    } catch (_) {}
  }

  /// Egyptian local numbers (01x...) become 20 1x... for wa.me.
  static String waNumber(String raw) {
    var d = raw.replaceAll(RegExp(r'[^\d+]'), '');
    if (d.startsWith('+')) return d.substring(1);
    if (d.startsWith('00')) return d.substring(2);
    if (d.startsWith('0')) return '20${d.substring(1)}';
    return d;
  }

  Future<void> _whatsapp(Contact c) async {
    try {
      await launchUrl(Uri.parse('https://wa.me/${waNumber(c.phone)}'),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _confirmDelete(Contact c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFEAF0FA),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        title: Text('حذف ${c.name}؟', style: const TextStyle(color: ink, fontSize: 18)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok == true) {
      await _db.delete(c.id!);
      _load();
    }
  }

  bool _importing = false;

  Future<void> _import() async {
    if (_importing) return;
    _importing = true;
    String msg;
    try {
      final st = await fc.FlutterContacts.permissions.request(fc.PermissionType.read);
      final ok = st == fc.PermissionStatus.granted || st == fc.PermissionStatus.limited;
      if (!ok) {
        msg = 'لم يتم السماح بالوصول إلى جهات الاتصال';
      } else {
        final dev = await fc.FlutterContacts.getAll(properties: {fc.ContactProperty.phone});
        String norm(String x) => x.replaceAll(RegExp(r'[^\d+]'), '');
        final have = _contacts.map((c) => norm(c.phone)).toSet();
        var n = 0;
        var t = DateTime.now().millisecondsSinceEpoch;
        for (final d in dev) {
          if (d.phones.isEmpty) continue;
          final phone = d.phones.first.number.trim();
          final key = norm(phone);
          if (key.isEmpty || have.contains(key)) continue;
          final name = (d.displayName ?? '').trim().isEmpty ? phone : d.displayName!.trim();
          await _db.insert(Contact(name: name, phone: phone, createdAt: t++));
          have.add(key);
          n++;
        }
        msg = n == 0 ? 'لا توجد جهات جديدة للاستيراد' : 'تم استيراد $n جهة اتصال';
      }
    } catch (_) {
      msg = 'تعذر استيراد جهات الاتصال';
    }
    _importing = false;
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg, textAlign: TextAlign.center),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ));
    }
  }

  Future<void> _add() async {
    final added = await showAddContactDialog(context);
    if (added == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final list = _visible;
    final favs = list.where((c) => c.favorite).toList();
    final others = list.where((c) => !c.favorite).toList();
    final top = MediaQuery.of(context).padding.top;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: AppBackground(
        child: Stack(children: [
          ListView(
            padding: EdgeInsets.only(top: top + 30, bottom: 120),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(22, 24, 22, 16),
                child: Text('جهات الاتصال',
                    style: TextStyle(fontSize: 30, color: ink, height: 1.2)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(children: [
                  Expanded(
                    child: Glass(
                      height: 50,
                      radius: 25,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Row(children: [
                        svg(searchSvg, 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            onChanged: (v) => setState(() => _query = v),
                            style: const TextStyle(fontSize: 15, color: ink),
                            decoration: const InputDecoration(
                              hintText: 'ابحث بالاسم أو الرقم',
                              hintStyle: TextStyle(fontSize: 15, color: Color(0xFF5B6B86)),
                              border: InputBorder.none,
                              isCollapsed: true,
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 10),
                  CompositedTransformTarget(
                    link: _sortLink,
                    child: const SizedBox(width: 50, height: 50), // slot for the sort button
                  ),
                ]),
              ),
              if (favs.isNotEmpty) _label('المفضلة'),
              for (final c in favs) _card(c),
              if (others.isNotEmpty) ...[
                if (favs.isNotEmpty) _label('كل جهات الاتصال', top: 16),
                for (final c in others) _card(c),
              ],
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(
                    child: Text('لا توجد جهات اتصال',
                        style: TextStyle(color: muted, fontSize: 16)),
                  ),
                ),
            ],
          ),
          if (_menuOpen)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _menuOpen = false),
              ),
            ),
          // Sort button that expands into the menu (anchored at the left).
          Positioned(
            left: 0,
            top: 0,
            child: CompositedTransformFollower(
              link: _sortLink,
              targetAnchor: Alignment.topLeft,
              followerAnchor: Alignment.topLeft,
              child: _sortMenu(),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 30 + MediaQuery.of(context).padding.bottom,
            child: GestureDetector(
              onTap: _import,
              child: Glass(
                height: 50,
                radius: 25,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.download_rounded, size: 20, color: ink),
                  SizedBox(width: 8),
                  Text('استيراد من الهاتف', style: TextStyle(fontSize: 15, color: ink)),
                ]),
              ),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 30 + MediaQuery.of(context).padding.bottom,
            child: GestureDetector(
              onTap: _add,
              child: Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: blue,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Color(0x263A70E8), blurRadius: 3, offset: Offset(0, 1))],
                ),
                child: svg(plusSvg, 28),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _label(String t, {double top = 12}) => Padding(
        padding: EdgeInsets.fromLTRB(22, top, 22, 8),
        child: Text(t, style: const TextStyle(color: muted, fontSize: 14)),
      );

  Widget _sortMenu() {
    const dur = Duration(milliseconds: 220);
    return GestureDetector(
      onTap: () => setState(() => _menuOpen = !_menuOpen),
      child: AnimatedContainer(
        duration: dur,
        curve: Curves.easeOutCubic,
        width: _menuOpen ? 196 : 50,
        height: _menuOpen ? 50 + 44 * 3 + 8.0 : 50,
        child: Glass(
          radius: _menuOpen ? 28 : 25,
          opacity: _menuOpen ? .5 : .34,
          blur: _menuOpen ? 24 : 20,
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: SizedBox(
              width: _menuOpen ? 196 : 50,
              child: Column(children: [
                SizedBox(
                  height: 50,
                  child: _menuOpen
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(9, 0, 16, 0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('الترتيب حسب',
                                  style: TextStyle(fontSize: 15, color: muted)),
                              svg(sortSvg, 20),
                            ],
                          ),
                        )
                      : Center(child: svg(sortSvg, 20)),
                ),
                if (_menuOpen)
                  for (final m in SortMode.values)
                    GestureDetector(
                      onTap: () => setState(() {
                        _sort = m;
                        _menuOpen = false;
                      }),
                      child: Container(
                        height: 44,
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: m == _sort ? const Color(0xD9D6E2FB) : null,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_sortLabels[m]!,
                                style: TextStyle(
                                    fontSize: 15,
                                    color: m == _sort ? const Color(0xFF1F4FC4) : ink)),
                            if (m == _sort) svg(checkSvg, 18),
                          ],
                        ),
                      ),
                    ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _circle(Color bg, Widget icon, VoidCallback onTap, double size) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: icon,
        ),
      );

  Widget _card(Contact c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: GestureDetector(
        onLongPress: () => _confirmDelete(c),
        child: Glass(
          height: 72,
          radius: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFFAFCFF),
                shape: BoxShape.circle,
                image: c.photoPath != null && File(c.photoPath!).existsSync()
                    ? DecorationImage(image: FileImage(File(c.photoPath!)), fit: BoxFit.cover)
                    : null,
              ),
              child: c.photoPath != null && File(c.photoPath!).existsSync()
                  ? null
                  : Text(c.initial, style: const TextStyle(fontSize: 18, color: ink)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 19, color: ink, height: 1.25)),
                  const SizedBox(height: 6),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(c.phone,
                          style: const TextStyle(fontSize: 14.5, color: muted, height: 1.25)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            _circle(const Color(0xFFCBD9F7), svg(phoneSvg, 20), () => _call(c), 42),
            const SizedBox(width: 10),
            _circle(const Color(0xFFC5E5D3), svg(whatsappSvg, 22), () => _whatsapp(c), 42),
            const SizedBox(width: 10),
            _circle(
              c.favorite ? const Color(0xFFF5DE9C) : const Color(0xFFF4EFDD),
              svg(c.favorite ? starOnSvg : starOffSvg, 22),
              () => _toggleFav(c),
              42,
            ),
          ]),
        ),
      ),
    );
  }
}

/// Exposed for tests.
String waNumberForTest(String raw) => _ContactsPageState.waNumber(raw);
