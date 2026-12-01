import 'package:flutter/material.dart';
import 'glass.dart';
import 'icons.dart';

/// One contact read from the phone.
class DeviceContact {
  final String name;
  final String phone;
  const DeviceContact(this.name, this.phone);
}

/// Multi-select picker over the phone's contacts. Returns the chosen contacts,
/// or null when it is dismissed.
Future<List<DeviceContact>?> showImportPicker(
        BuildContext context, List<DeviceContact> all) =>
    showGeneralDialog<List<DeviceContact>>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'إغلاق',
      barrierColor: const Color(0x47283C5A),
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
            scale: Tween(begin: .96, end: 1.0).animate(a), child: child),
      ),
      pageBuilder: (_, __, ___) => _PickerCard(all: all),
    );

class _PickerCard extends StatefulWidget {
  final List<DeviceContact> all;
  const _PickerCard({required this.all});
  @override
  State<_PickerCard> createState() => _PickerCardState();
}

class _PickerCardState extends State<_PickerCard> {
  final _search = TextEditingController();
  final Set<int> _picked = {};
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<int> get _visible {
    final q = _query.trim().toLowerCase();
    final digits = q.replaceAll(RegExp(r'\s'), '');
    final out = <int>[];
    for (var i = 0; i < widget.all.length; i++) {
      final c = widget.all[i];
      if (q.isEmpty ||
          c.name.toLowerCase().contains(q) ||
          c.phone.replaceAll(RegExp(r'\s'), '').contains(digits)) {
        out.add(i);
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _visible;
    final maxH = MediaQuery.of(context).size.height * .74;
    return Material(
      type: MaterialType.transparency,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxH),
              child: Glass(
                radius: 36,
                opacity: .56,
                blur: 24,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Expanded(
                      child: Text('استيراد من الهاتف (${_picked.length})',
                          style: const TextStyle(fontSize: 19, color: ink)),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .6),
                            shape: BoxShape.circle),
                        child: svg(closeSvg, 17),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Glass(
                    height: 44,
                    radius: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(children: [
                      svg(searchSvg, 17),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _search,
                          onChanged: (v) => setState(() => _query = v),
                          style: const TextStyle(fontSize: 14, color: ink),
                          decoration: const InputDecoration(
                            hintText: 'ابحث في جهات اتصال الهاتف',
                            hintStyle:
                                TextStyle(fontSize: 14, color: Color(0xFF5B6B86)),
                            border: InputBorder.none,
                            isCollapsed: true,
                          ),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: rows.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 40),
                            child: Center(
                              child: Text('لا توجد جهات اتصال',
                                  style: TextStyle(fontSize: 14, color: muted)),
                            ),
                          )
                        : ListView.builder(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            itemCount: rows.length,
                            itemBuilder: (_, k) => _row(rows[k]),
                          ),
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: _picked.isEmpty
                        ? null
                        : () => Navigator.pop(
                            context,
                            (_picked.toList()..sort())
                                .map((i) => widget.all[i])
                                .toList()),
                    child: Container(
                      height: 50,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _picked.isEmpty ? const Color(0xFF9DB4DC) : blue,
                        borderRadius: BorderRadius.circular(25),
                        boxShadow: _picked.isEmpty
                            ? null
                            : const [
                                BoxShadow(
                                    color: Color(0x4D3A70E8),
                                    blurRadius: 14,
                                    offset: Offset(0, 5)),
                              ],
                      ),
                      child: Text(
                        _picked.isEmpty
                            ? 'اختر جهات للاستيراد'
                            : 'استيراد ${_picked.length} جهة',
                        style: const TextStyle(fontSize: 16, color: Colors.white),
                      ),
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

  Widget _row(int i) {
    final c = widget.all[i];
    final on = _picked.contains(i);
    final initial = c.name.trim().isEmpty
        ? '؟'
        : String.fromCharCode(c.name.trim().runes.first);
    return GestureDetector(
      onTap: () => setState(() => on ? _picked.remove(i) : _picked.add(i)),
      child: Container(
        height: 52,
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: on ? const Color(0x59D6E2FB) : Colors.white.withValues(alpha: .28),
          borderRadius: BorderRadius.circular(26),
        ),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: Color(0xFFFAFCFF), shape: BoxShape.circle),
            child: Text(initial, style: const TextStyle(fontSize: 14, color: ink)),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14.5, color: ink)),
                const SizedBox(height: 2),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(c.phone,
                        style: const TextStyle(fontSize: 12, color: muted)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? blue : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(
                  color: on ? blue : const Color(0xFF8FA3C4), width: 1.6),
            ),
            child: on ? svg(checkWhiteSvg, 14) : null,
          ),
        ]),
      ),
    );
  }
}
