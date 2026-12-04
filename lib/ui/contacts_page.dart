import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:url_launcher/url_launcher.dart';

import '../data/contact.dart';
import '../data/contact_db.dart';
import '../data/updater.dart';
import 'contact_form_dialog.dart';
import 'glass.dart';
import 'icons.dart';
import 'import_picker.dart';

enum SortMode { alpha, newest, oldest }

const _sortLabels = {
  SortMode.alpha: 'أبجديًا',
  SortMode.newest: 'الأحدث أولاً',
  SortMode.oldest: 'الأقدم أولاً',
};

/// Compiled once. v1.0.2 built a RegExp per contact per keystroke.
final _nonDigit = RegExp(r'[^\d+]');

/// A contact plus everything the row needs, worked out once when the list is
/// loaded instead of on every frame: the lower-cased name and digits for
/// search, the avatar letter, and whether a photo file actually exists
/// (v1.0.2 called File.existsSync() for every row on every build).
class _Entry {
  final Contact contact;
  final String nameLower;
  final String digits;

  /// Digits of every number and the national ID, for search only.
  final String searchDigits;
  final String initial;
  final bool hasPhoto;

  _Entry(this.contact)
    : nameLower = contact.name.toLowerCase(),
      digits = contact.phone.replaceAll(_nonDigit, ''),
      searchDigits = [
        for (final p in contact.phones) p.replaceAll(_nonDigit, ''),
        contact.nationalId,
      ].join(' '),
      initial = contact.initial,
      hasPhoto =
          contact.photoPath != null && File(contact.photoPath!).existsSync();

  /// Decoded at avatar size rather than at full camera resolution.
  ImageProvider? get photo => hasPhoto
      ? ResizeImage(
          FileImage(File(contact.photoPath!)),
          width: 120,
          height: 120,
        )
      : null;
}

int _byName(_Entry a, _Entry b) => a.contact.name.compareTo(b.contact.name);
int _byNewest(_Entry a, _Entry b) =>
    b.contact.createdAt.compareTo(a.contact.createdAt);
int _byOldest(_Entry a, _Entry b) =>
    a.contact.createdAt.compareTo(b.contact.createdAt);

/// One row of the flat list the page scrolls through.
sealed class _Item {
  const _Item();
}

class _HeaderItem extends _Item {
  const _HeaderItem();
}

class _SearchItem extends _Item {
  const _SearchItem();
}

class _LabelItem extends _Item {
  final String text;
  final double top;
  const _LabelItem(this.text, {this.top = 10});
}

class _ContactItem extends _Item {
  final _Entry entry;
  const _ContactItem(this.entry);
}

class _EmptyItem extends _Item {
  const _EmptyItem();
}

class ContactsPage extends StatefulWidget {
  /// Only for tests/screenshots: skips the database when set.
  final List<Contact>? seed;
  const ContactsPage({super.key, this.seed});
  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  final _db = ContactDb.instance;
  final _searchCtrl = TextEditingController();
  List<_Entry> _entries = [];
  List<_Item> _items = const [_HeaderItem(), _SearchItem(), _EmptyItem()];
  String _query = '';
  SortMode _sort = SortMode.alpha;
  bool _menuOpen = false;
  final _sortLink = LayerLink();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    List<Contact> list = [];
    try {
      list = widget.seed ?? await _db.all();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _setData(list));
  }

  /// Replaces the in-memory list and rebuilds the rows. Used after a load, an
  /// import or an add, so a change never needs a second database query.
  void _setData(List<Contact> list) {
    _entries = [for (final c in list) _Entry(c)];
    _refilter();
  }

  /// Filters and sorts in memory. Cheap: every search key is precomputed and
  /// only the visible rows are ever built.
  void _refilter() {
    final q = _query.trim().toLowerCase();
    final digits = q.replaceAll(_nonDigit, '');
    final favs = <_Entry>[];
    final others = <_Entry>[];
    for (final e in _entries) {
      if (q.isNotEmpty &&
          !e.nameLower.contains(q) &&
          !(digits.isNotEmpty && e.searchDigits.contains(digits))) {
        continue;
      }
      if (e.contact.favorite) {
        favs.add(e);
      } else {
        others.add(e);
      }
    }
    final cmp = switch (_sort) {
      SortMode.alpha => _byName,
      SortMode.newest => _byNewest,
      SortMode.oldest => _byOldest,
    };
    favs.sort(cmp);
    others.sort(cmp);

    final items = <_Item>[const _HeaderItem(), const _SearchItem()];
    if (favs.isNotEmpty) items.add(const _LabelItem('المفضلة'));
    for (final e in favs) {
      items.add(_ContactItem(e));
    }
    if (others.isNotEmpty) {
      if (favs.isNotEmpty) {
        items.add(const _LabelItem('كل جهات الاتصال', top: 14));
      }
      for (final e in others) {
        items.add(_ContactItem(e));
      }
    }
    if (favs.isEmpty && others.isEmpty) items.add(const _EmptyItem());
    _items = items;
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14),
        ),
        backgroundColor: ink,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _toggleFav(_Entry e) async {
    if (widget.seed != null) return;
    final i = _entries.indexOf(e);
    if (i < 0 || e.contact.id == null) return;
    final next = e.contact.copyWith(favorite: !e.contact.favorite);
    // Update in place: v1.0.2 reloaded the whole table from SQLite and rebuilt
    // every row just to flip one star.
    setState(() {
      _entries[i] = _Entry(next);
      _refilter();
    });
    try {
      await _db.setFavorite(e.contact.id!, next.favorite);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _entries[i] = e;
        _refilter();
      });
    }
  }

  /// One number: use it. Several: let the user pick which one.
  Future<String?> _pickNumber(Contact c) async {
    if (c.phones.length == 1) return c.phone;
    return showDialog<String>(
      context: context,
      barrierColor: const Color(0x66283C5A),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 28,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * .7,
            ),
            child: Glass(
              radius: 32,
              opacity: .7,
              frost: true,
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 19, color: ink),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'اختار الرقم',
                    style: TextStyle(fontSize: 14, color: muted),
                  ),
                  const SizedBox(height: 16),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: c.phones.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => GestureDetector(
                        onTap: () => Navigator.pop(ctx, c.phones[i]),
                        child: Container(
                          height: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x143C5A8C),
                                blurRadius: 6,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              c.phones[i],
                              style: const TextStyle(fontSize: 17, color: ink),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    key: const Key('chooserCancel'),
                    onTap: () => Navigator.pop(ctx),
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0x1F3A70E8),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Text(
                        'إلغاء',
                        style: TextStyle(fontSize: 16, color: blue),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _call(Contact c) async {
    final chosen = await _pickNumber(c);
    if (chosen == null) return;
    final num = chosen.replaceAll(RegExp(r'[^\d+]'), '');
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
    final chosen = await _pickNumber(c);
    if (chosen == null) return;
    try {
      await launchUrl(
        Uri.parse('https://wa.me/${waNumber(chosen)}'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
  }

  /// Long-press opens the edit sheet; the sheet itself offers delete.
  Future<void> _edit(_Entry e) async {
    final res = await showEditContactDialog(context, e.contact);
    if (res == null || !mounted) return;
    final i = _entries.indexWhere((x) => x.contact.id == res.contact.id);
    if (res.deleted) {
      if (i >= 0) {
        setState(() {
          _entries.removeAt(i);
          _refilter();
        });
      }
      return;
    }
    if (i >= 0) {
      setState(() {
        _entries[i] = _Entry(res.contact);
        _refilter();
      });
    }
  }

  bool _importing = false;

  Future<void> _import() async {
    if (_importing) return;
    _importing = true;
    try {
      final st = await fc.FlutterContacts.permissions.request(
        fc.PermissionType.read,
      );
      final ok =
          st == fc.PermissionStatus.granted ||
          st == fc.PermissionStatus.limited;
      if (!ok) {
        _toast('لم يتم السماح بالوصول إلى جهات الاتصال');
        return;
      }
      final dev = await fc.FlutterContacts.getAll(
        properties: {fc.ContactProperty.phone},
      );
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
      final have = _entries.map((e) => e.digits).toSet();
      final added = <Contact>[];
      var t = DateTime.now().millisecondsSinceEpoch;
      for (final d in picked) {
        final key = d.phone.replaceAll(_nonDigit, '');
        if (key.isEmpty || have.contains(key)) continue;
        final c = Contact(name: d.name, phone: d.phone, createdAt: t++);
        final id = await _db.insert(c);
        added.add(
          Contact(id: id, name: c.name, phone: c.phone, createdAt: c.createdAt),
        );
        have.add(key);
      }
      if (added.isNotEmpty && mounted) {
        setState(() {
          _entries = [..._entries, for (final c in added) _Entry(c)];
          _refilter();
        });
      }
      _toast(
        added.isEmpty
            ? 'الجهات المختارة موجودة بالفعل'
            : 'تم استيراد ${added.length} جهة اتصال',
      );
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
        _toast(
          'فعّل «تثبيت تطبيقات غير معروفة» لهذا التطبيق ثم اضغط العنوان مرة أخرى',
        );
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
    if (added == null || !mounted) return;
    setState(() {
      _entries.add(_Entry(added));
      _refilter();
    });
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: AppBackground(
        child: Stack(
          children: [
            // Lazy: only the rows on screen are built. v1.0.2 built the whole
            // list on every setState, including one blurred card per contact.
            ListView.builder(
              padding: EdgeInsets.only(top: top + 6, bottom: 110),
              itemCount: _items.length,
              itemBuilder: (_, i) => switch (_items[i]) {
                _HeaderItem() => _header(),
                _SearchItem() => _searchRow(),
                _LabelItem(:final text, :final top) => _label(text, top: top),
                _ContactItem(:final entry) => _card(entry),
                _EmptyItem() => const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(
                    child: Text(
                      'لا توجد جهات اتصال',
                      style: TextStyle(color: muted, fontSize: 15),
                    ),
                  ),
                ),
              },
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
              bottom: 24 + MediaQuery.paddingOf(context).bottom,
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
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  child: svg(plusSvg, 26),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Title (tap to check for updates) with the import pill beside it.
  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 18, 12),
    child: Row(
      children: [
        Expanded(
          child: GestureDetector(
            key: const Key('titleUpdate'),
            onTap: _checkUpdate,
            behavior: HitTestBehavior.opaque,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                'سجلني',
                style: const TextStyle(fontSize: 26, color: ink, height: 1.15),
              ),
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                svg(importSvg, 16),
                const SizedBox(width: 6),
                const Text(
                  'استيراد من الهاتف',
                  style: TextStyle(fontSize: 12.5, color: ink),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _searchRow() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: Row(
      children: [
        Expanded(
          child: Glass(
            height: 46,
            radius: 23,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                svg(searchSvg, 18),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() {
                      _query = v;
                      _refilter();
                    }),
                    style: const TextStyle(fontSize: 14, color: ink),
                    decoration: const InputDecoration(
                      hintText: 'ابحث بالاسم أو الرقم',
                      hintStyle: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF5B6B86),
                      ),
                      border: InputBorder.none,
                      isCollapsed: true,
                    ),
                  ),
                ),
              ],
            ),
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
      ],
    ),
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
        frost: true,
        blur: 24,
        child: Column(
          children: [
            SizedBox(
              height: 46,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'الترتيب حسب',
                      style: TextStyle(fontSize: 14, color: muted),
                    ),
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
                  _refilter();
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
                      Text(
                        _sortLabels[m]!,
                        style: TextStyle(
                          fontSize: 14,
                          color: m == _sort ? const Color(0xFF1F4FC4) : ink,
                        ),
                      ),
                      if (m == _sort) svg(checkSvg, 16),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _circle(Color bg, Widget icon, VoidCallback onTap, double size,
          {Key? key}) =>
      GestureDetector(
        key: key,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: icon,
        ),
      );

  Widget _card(_Entry e) {
    final c = e.contact;
    return Padding(
      key: ValueKey('row-${c.id ?? c.createdAt}'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: GestureDetector(
        onLongPress: () => _edit(e),
        child: Glass(
          height: 64,
          radius: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFCFF),
                  shape: BoxShape.circle,
                  image: e.photo == null
                      ? null
                      : DecorationImage(image: e.photo!, fit: BoxFit.cover),
                ),
                child: e.hasPhoto
                    ? null
                    : Text(
                        e.initial,
                        style: const TextStyle(fontSize: 16, color: ink),
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        color: ink,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          c.extraPhones.isEmpty
                              ? c.phone
                              : '${c.phone}   +${c.extraPhones.length}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: muted,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _circle(
                const Color(0xFFCBD9F7),
                svg(phoneSvg, 16),
                () => _call(c),
                34,
                key: Key('call-${c.id}'),
              ),
              const SizedBox(width: 7),
              _circle(
                const Color(0xFFC5E5D3),
                svg(whatsappSvg, 17),
                () => _whatsapp(c),
                34,
              ),
              const SizedBox(width: 7),
              _circle(
                c.favorite ? const Color(0xFFF5DE9C) : const Color(0xFFF4EFDD),
                svg(c.favorite ? starOnSvg : starOffSvg, 17),
                () => _toggleFav(e),
                34,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Exposed for tests.
String waNumberForTest(String raw) => _ContactsPageState.waNumber(raw);
