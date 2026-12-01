import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:url_launcher/url_launcher.dart';
import '../data/contact.dart';
import '../data/contact_db.dart';
import '../data/updater.dart';
import 'add_contact_dialog.dart';
import 'delete_dialog.dart';
import 'glass.dart';
import 'icons.dart';
import 'import_picker.dart';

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

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg,
          textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
      backgroundColor: ink,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      duration: const Duration(seconds: 4),
    ));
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
    final ok = await showDeleteDialog(context, c.name);
    if (ok == true && c.id != null) {
      await _db.delete(c.id!);
      _load();
    }
  }

  bool _importing = false;

  Future<void> _import() async {
    if (_importing) return;
    _importing = true;
    try {
      final st = await fc.FlutterContacts.permissions.request(fc.PermissionType.read);
      final ok = st == fc.PermissionStatus.granted || st == fc.PermissionStatus.limited;
      if (!ok) {
        _toast('لم يتم السماح بالوصول إلى جهات الاتصال');
        return;
      }
      final dev = await fc.FlutterContacts.getAll(properties: {
        fc.ContactProperty.phone,
      });
      final all = <DeviceContact>[];
      for (final d in dev) {
        if (d.phones.isEmpty) continue;
        final phone = d.phones.first.number.trim();
        if (phone.isEmpty) continue;
        final name = (d.displayName ?? '').trim();
        all.add(DeviceContact(name.isEmpty ? phone : name, phone));
      }
      if (all.isEmpty) {
        _toast('لا توجد جهات اتصال على الهاتف');
        return;
      }
      if (!mounted) return;
      final picked = await showImportPicker(context, all);
      if (picked == null || picked.isEmpty) return;
      String norm(String x) => x.replaceAll(RegExp(r'[^\d+]'), '');
      final have = _contacts.map((c) => norm(c.phone)).toSet();
      var n = 0;
      var t = DateTime.now().millisecondsSinceEpoch;
      for (final d in picked) {
        final key = norm(d.phone);
        if (key.isEmpty || have.contains(key)) continue;
        await _db.insert(Contact(name: d.name, phone: d.phone, createdAt: t++));
        have.add(key);
        n++;
      }
      await _load();
      _toast(n == 0 ? 'الجهات المختارة موجودة بالفعل' : 'تم استيراد $n جهة اتصال');
    } catch (_) {
      _toast('تعذر استيراد جهات الاتصال');
    } finally {
      _importing = false;
    }
  }

  bool _checking = false;

  /// Tapping the title checks the releases page for a newer version.
  Future<void> _checkUpdate() async {
    if (_checking) return;
    _checking = true;
    _toast('جارٍ التحقق من التحديثات...');
    try {
      final rel = await fetchLatestRelease();
      if (rel == null) {
        _toast('تعذر الاتصال. تحقق من الإنترنت وحاول تاني');
        return;
      }
      if (compareVersions(rel.version, appVersion) <= 0) {
        _toast('أنت على أحدث إصدار (v$appVersion)');
        return;
      }
      final url = rel.apkUrl;
      if (url == null) {
        _toast('التحديث v${rel.version} غير متاح للتحميل');
        return;
      }
      _toast('جارٍ تنزيل التحديث v${rel.version}...');
      final file = await downloadApk(url);
      final status = await installApk(file.path);
      if (status == 'needPermission') {
        _toast('فعّل «تثبيت تطبيقات غير معروفة» لهذا التطبيق ثم اضغط العنوان مرة أخرى');
      } else if (status == 'installed') {
        _toast('تم تنزيل التحديث، أكمل التثبيت من النافذة');
      } else {
        _toast('تعذر فتح المُثبِّت. جرّب تاني');
      }
    } catch (_) {
      _toast('تعذر إكمال التحديث');
    } finally {
      _checking = false;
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
            padding: EdgeInsets.only(top: top + 6, bottom: 110),
            children: [
              _header(),
              _searchRow(),
              if (favs.isNotEmpty) _label('المفضلة'),
              for (final c in favs) _card(c),
              if (others.isNotEmpty) ...[
                if (favs.isNotEmpty) _label('كل جهات الاتصال', top: 14),
                for (final c in others) _card(c),
              ],
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(
                    child: Text('لا توجد جهات اتصال',
                        style: TextStyle(color: muted, fontSize: 15)),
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
          // Expanded sort menu, anchored on the sort button.
          if (_menuOpen)
            Positioned(
              left: 0,
              top: 0,
              child: CompositedTransformFollower(
                link: _sortLink,
                showWhenUnlinked: false,
                targetAnchor: Alignment.bottomLeft,
                followerAnchor: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: _sortMenu(),
                ),
              ),
            ),
          Positioned(
            left: 16,
            bottom: 24 + MediaQuery.of(context).padding.bottom,
            child: GestureDetector(
              onTap: _add,
              child: Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: blue,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: Color(0x263A70E8),
                        blurRadius: 3,
                        offset: Offset(0, 1)),
                  ],
                ),
                child: svg(plusSvg, 26),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  /// Title (tap to check for updates) with the import pill beside it.
  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
        child: Row(children: [
          Flexible(
            child: GestureDetector(
              key: const Key('titleUpdate'),
              onTap: _checkUpdate,
              behavior: HitTestBehavior.opaque,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text('جهات الاتصال',
                    style: const TextStyle(
                        fontSize: 26, color: ink, height: 1.15)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            key: const Key('importPill'),
            onTap: _import,
            child: Glass(
              height: 36,
              radius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                svg(importSvg, 16),
                const SizedBox(width: 6),
                const Text('استيراد من الهاتف',
                    style: TextStyle(fontSize: 12.5, color: ink)),
              ]),
            ),
          ),
        ]),
      );

  Widget _searchRow() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Row(children: [
          Expanded(
            child: Glass(
              height: 46,
              radius: 23,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                svg(searchSvg, 18),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    style: const TextStyle(fontSize: 14, color: ink),
                    decoration: const InputDecoration(
                      hintText: 'ابحث بالاسم أو الرقم',
                      hintStyle:
                          TextStyle(fontSize: 14, color: Color(0xFF5B6B86)),
                      border: InputBorder.none,
                      isCollapsed: true,
                    ),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          CompositedTransformTarget(
            link: _sortLink,
            child: GestureDetector(
              key: const Key('sortButton'),
              onTap: () => setState(() => _menuOpen = !_menuOpen),
              child: Glass(
                height: 46,
                width: 46,
                radius: 23,
                child: Center(child: svg(sortSvg, 19)),
              ),
            ),
          ),
        ]),
      );

  Widget _label(String t, {double top = 10}) => Padding(
        padding: EdgeInsets.fromLTRB(22, top, 22, 8),
        child: Text(t, style: const TextStyle(color: muted, fontSize: 13)),
      );

  Widget _sortMenu() => GestureDetector(
        onTap: () => setState(() => _menuOpen = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: 196,
          height: 46 + 42 * 3 + 8.0,
          child: Glass(
            radius: 26,
            opacity: .74,
            blur: 24,
            child: Column(children: [
              SizedBox(
                height: 46,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('الترتيب حسب',
                          style: TextStyle(fontSize: 14, color: muted)),
                      svg(sortSvg, 18),
                    ],
                  ),
                ),
              ),
              for (final m in SortMode.values)
                GestureDetector(
                  onTap: () => setState(() {
                    _sort = m;
                    _menuOpen = false;
                  }),
                  child: Container(
                    height: 42,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: m == _sort ? const Color(0xD9D6E2FB) : null,
                      borderRadius: BorderRadius.circular(21),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_sortLabels[m]!,
                            style: TextStyle(
                                fontSize: 14,
                                color: m == _sort
                                    ? const Color(0xFF1F4FC4)
                                    : ink)),
                        if (m == _sort) svg(checkSvg, 16),
                      ],
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );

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
    final hasPhoto = c.photoPath != null && File(c.photoPath!).existsSync();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: GestureDetector(
        onLongPress: () => _confirmDelete(c),
        child: Glass(
          height: 64,
          radius: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFFAFCFF),
                shape: BoxShape.circle,
                image: hasPhoto
                    ? DecorationImage(
                        image: FileImage(File(c.photoPath!)), fit: BoxFit.cover)
                    : null,
              ),
              child: hasPhoto
                  ? null
                  : Text(c.initial, style: const TextStyle(fontSize: 16, color: ink)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15.5, color: ink, height: 1.2)),
                  const SizedBox(height: 3),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(c.phone,
                          style: const TextStyle(
                              fontSize: 12.5, color: muted, height: 1.2)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            _circle(const Color(0xFFCBD9F7), svg(phoneSvg, 16), () => _call(c), 34),
            const SizedBox(width: 7),
            _circle(const Color(0xFFC5E5D3), svg(whatsappSvg, 17), () => _whatsapp(c), 34),
            const SizedBox(width: 7),
            _circle(
              c.favorite ? const Color(0xFFF5DE9C) : const Color(0xFFF4EFDD),
              svg(c.favorite ? starOnSvg : starOffSvg, 17),
              () => _toggleFav(c),
              34,
            ),
          ]),
        ),
      ),
    );
  }
}

/// Exposed for tests.
String waNumberForTest(String raw) => _ContactsPageState.waNumber(raw);
