import 'package:flutter/material.dart';

import '../core/calendar.dart';
import '../core/ledger.dart';
import '../core/money.dart';
import '../core/store.dart';
import 'l10n.dart';

const ink = Color(0xFF17181C), soft = Color(0xFF5A5C66), moneyIn = Color(0xFF17693F), moneyOut = Color(0xFFB92518);
const _colors = {
  'home': Color(0xFFFF8F6B),
  'food': Color(0xFFF6C02D),
  'family': Color(0xFFC3A6FF),
  'shopping': Color(0xFFFF9FC6),
  'phone': Color(0xFF79C4F2),
  'transport': Color(0xFF5FCF9A),
  'health': Color(0xFFC9DC55),
  'other': Color(0xFFCFD3DA),
  'transfer': Color(0xFFE3E1D8),
};
const customColors = [0xFFFFB38A, 0xFF9FE0D0, 0xFFB7C9FF, 0xFFE8B4F0, 0xFFE6D08A, 0xFFA9D98C];

/// The yellow ground and white paper of the approved receipt design.
class Look extends ThemeExtension<Look> {
  const Look(this.ground, this.onGround, this.paper);
  final Color ground, onGround, paper;
  static const light = Look(Color(0xFFFFCF24), ink, Colors.white);
  static const dark = Look(Color(0xFF2A2612), Color(0xFFFFE58A), Color(0xFFF3F1EA));
  static Look of(BuildContext c) => Theme.of(c).extension<Look>()!;
  @override
  Look copyWith() => this;
  @override
  Look lerp(Look? o, double t) => o == null ? this : Look(Color.lerp(ground, o.ground, t)!, Color.lerp(onGround, o.onGround, t)!, Color.lerp(paper, o.paper, t)!);
}

ThemeData theme(Look l, Brightness b) => ThemeData(
  brightness: b,
  fontFamily: 'Instrument',
  fontFamilyFallback: const ['Ethiopic'],
  scaffoldBackgroundColor: l.ground,
  colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFFCF24), brightness: b, primary: b == Brightness.light ? ink : l.onGround, surface: l.ground),
  extensions: [l],
  splashFactory: InkSparkle.splashFactory,
  snackBarTheme: const SnackBarThemeData(
    backgroundColor: ink,
    contentTextStyle: TextStyle(color: Colors.white, fontFamily: 'Instrument', fontFamilyFallback: ['Ethiopic'], fontSize: 15),
    behavior: SnackBarBehavior.floating,
  ),
  dialogTheme: DialogThemeData(
    backgroundColor: l.paper,
    shape: const RoundedRectangleBorder(),
    titleTextStyle: const TextStyle(color: ink, fontSize: 19, fontWeight: FontWeight.w700, fontFamily: 'Instrument', fontFamilyFallback: ['Ethiopic']),
    contentTextStyle: const TextStyle(color: ink, fontSize: 16, height: 1.45, fontFamily: 'Instrument', fontFamilyFallback: ['Ethiopic']),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    filled: false,
    labelStyle: TextStyle(color: soft),
    hintStyle: TextStyle(color: soft),
    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: ink, width: 1.5)),
    focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: ink, width: 3)),
  ),
  textSelectionTheme: const TextSelectionThemeData(cursorColor: ink, selectionHandleColor: ink, selectionColor: Color(0x55FFCF24)),
);

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child}) : super(notifier: store);
  static Store of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
  static Store read(BuildContext c) => c.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

extension StoreText on Store {
  String t(String k) => tr(k, am);
  String cat(String? id) => id == null ? t('unsorted') : customCats.where((c) => c.id == id).firstOrNull?.name ?? t(id);
  Color catColor(String? id) => _colors[id] ?? (incomeCats.contains(id) ? const Color(0xFFBFE5CC) : Color(customCats.where((c) => c.id == id).firstOrNull?.color ?? 0xFFFFFFFF));
  String title(Tx x) => x.party ?? (x.cat != null ? cat(x.cat) : t(x.isIn ? 'gotNew' : 'spentNew'));
  String accountName(Account a) => a.name ?? (a.bank == null ? t('cash') : a.bank!.label);
  String day(DateTime d) {
    final n = now(), k = DateTime(n.year, n.month, n.day).difference(DateTime(d.year, d.month, d.day)).inHours;
    if (k.abs() < 2) return t('today');
    if (k > 20 && k < 27) return t('yesterday');
    return dayLabel(d, am: am, ethiopian: ethiopian) + (d.year == n.year ? '' : ' ${ethiopian ? toEthiopian(d).year : d.year}');
  }
}

/// Figures set like a till receipt, in a narrow cut so long amounts fit on one line.
TextStyle figures(double size, {FontWeight weight = FontWeight.w500, Color? color}) => TextStyle(
  fontFamily: 'Martian',
  fontFamilyFallback: const ['Instrument', 'Ethiopic'],
  fontSize: size,
  height: 1.25,
  color: color,
  letterSpacing: size > 24 ? -size * .04 : 0,
  fontWeight: weight,
);

/// An amount with its direction shown three ways: arrow, sign and colour.
class Money extends StatelessWidget {
  const Money(this.santim, {super.key, required this.isIn, this.size = 14, this.light = false});
  final int santim;
  final bool isIn, light;
  final double size;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    final color = light ? (isIn ? const Color(0xFFA6F0C2) : const Color(0xFFFFC2B8)) : (isIn ? moneyIn : moneyOut);
    final text = s.hideMoney
        ? '••••'
        : '${santim == 0
              ? ''
              : isIn
              ? '+'
              : '−'}${fmt(santim)}';
    return Semantics(
      label: '${s.t(isIn ? 'in' : 'out')} ${s.hideMoney ? '' : '${fmt(santim)} ${s.t('birr')}'}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isIn ? Icons.south_west : Icons.north_east, size: size * 1.05, color: color, weight: 700),
          SizedBox(width: size * .25),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                text,
                maxLines: 1,
                style: figures(size, weight: FontWeight.w700, color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Torn extends CustomClipper<Path> {
  @override
  Path getClip(Size s) {
    const d = 7.0;
    final n = (s.width / 14).round();
    final p = Path()
      ..lineTo(s.width, 0)
      ..lineTo(s.width, s.height - d);
    for (var i = 1; i <= n * 2; i++) {
      p.lineTo(s.width * (1 - i / (n * 2)), i.isOdd ? s.height : s.height - d);
    }
    return p..close();
  }

  @override
  bool shouldReclip(_) => false;
}

/// One receipt.
class Paper extends StatelessWidget {
  const Paper({super.key, this.title, this.trailing, required this.children, this.margin = const EdgeInsets.fromLTRB(20, 0, 20, 16), this.onTap});
  final String? title;
  final Widget? trailing;
  final List<Widget> children;
  final EdgeInsets margin;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext c) => Padding(
    padding: margin,
    child: ClipPath(
      clipper: _Torn(),
      child: Material(
        color: Look.of(c).paper,
        child: InkWell(
          onTap: onTap,
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: ink, fontSize: 16),
            child: IconTheme.merge(
              data: const IconThemeData(color: ink),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (title != null) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(header: true, child: Text(title!, style: figures(14))),
                          ),
                          ?trailing,
                        ],
                      ),
                      const Padding(padding: EdgeInsets.only(top: 10, bottom: 6), child: Dashes()),
                    ],
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class Dashes extends StatelessWidget {
  const Dashes({super.key, this.dot = false});
  final bool dot;
  @override
  Widget build(BuildContext c) => CustomPaint(size: const Size(double.infinity, 1.5), painter: _Dash(dot ? 1.5 : 6, dot ? 3 : 4));
}

class _Dash extends CustomPainter {
  _Dash(this.on, this.off);
  final double on, off;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0x6617181C);
    for (var x = 0.0; x < s.width; x += on + off) {
      c.drawRect(Rect.fromLTWH(x, 0, on, s.height), p);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

/// A receipt line: label, dots, value.
class Line extends StatelessWidget {
  const Line(this.label, this.value, {super.key, this.strong = false, this.child});
  final String label, value;
  final bool strong;
  final Widget? child;
  @override
  Widget build(BuildContext c) {
    final st = figures(strong ? 16 : 14, weight: strong ? FontWeight.w800 : FontWeight.w500);
    return MergeSemantics(
      child: Padding(
        padding: EdgeInsets.only(top: strong ? 12 : 8),
        child: LayoutBuilder(
          builder: (_, b) => Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: b.maxWidth * .46),
                child: Text(label, style: st),
              ),
              const Expanded(
                child: Padding(padding: EdgeInsets.fromLTRB(6, 0, 6, 4), child: Dashes(dot: true)),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: b.maxWidth * .5),
                child: child ?? Text(value, textAlign: TextAlign.right, style: st),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Category marks are inked stamps, filled with the colour used on the budget map.
class Stamp extends StatelessWidget {
  const Stamp(this.cat, {super.key, this.isIn = false});
  final String? cat;
  final bool isIn;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    final none = cat == null;
    return Transform.rotate(
      angle: none ? 0 : -.045,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: none ? null : s.catColor(cat),
          border: Border.all(color: none ? soft : ink, width: 1.5),
        ),
        child: Text(
          none ? (isIn ? s.t('in') : '?') : s.cat(cat),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: none ? soft : ink, fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class StampPicker extends StatelessWidget {
  const StampPicker({super.key, required this.isIn, required this.value, required this.onPick});
  final bool isIn;
  final String? value;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final id in [...isIn ? incomeCats : s.catIds, 'transfer'])
          Semantics(
            button: true,
            selected: value == id,
            child: Material(
              color: s.catColor(id),
              shape: Border.all(color: ink, width: value == id ? 4 : 1.5),
              child: InkWell(
                onTap: () => onPick(id),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48, minWidth: 74),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Text(
                        s.cat(id),
                        style: const TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class Big extends StatelessWidget {
  const Big(this.text, this.onTap, {super.key, this.quiet = false, this.onGround = false, this.icon});
  final String text;
  final VoidCallback? onTap;
  final bool quiet, onGround;
  final IconData? icon;
  @override
  Widget build(BuildContext c) {
    final g = Look.of(c).onGround;
    final fg = quiet ? (onGround ? g : ink) : (onGround && g != ink ? ink : Colors.white);
    return Opacity(
      opacity: onTap == null ? .4 : 1,
      child: Material(
        color: quiet ? Colors.transparent : (onGround ? g : ink),
        shape: quiet ? Border.all(color: fg, width: 1.5) : null,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Icon(icon, color: fg, size: 20),
                    ),
                  Flexible(
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w700),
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
}

class Seg<T> extends StatelessWidget {
  const Seg(this.options, this.value, this.onPick, {super.key});
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onPick;
  @override
  Widget build(BuildContext c) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: ink, width: 1.5),
      color: Look.of(c).paper,
    ),
    child: Row(
      children: [
        for (final e in options.entries)
          Expanded(
            child: Semantics(
              button: true,
              selected: e.key == value,
              child: Material(
                color: e.key == value ? ink : Colors.transparent,
                child: InkWell(
                  onTap: () => onPick(e.key),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      heightFactor: 1,
                      child: Text(
                        e.value,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: e.key == value ? Colors.white : ink, fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A second-level page with a plain back button.
class SubPage extends StatelessWidget {
  const SubPage({super.key, required this.title, required this.children, this.bottom});
  final String title;
  final List<Widget> children;
  final Widget? bottom;
  @override
  Widget build(BuildContext c) {
    final g = Look.of(c).onGround;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 20, 10),
              child: Row(
                children: [
                  IconButton(
                    tooltip: StoreScope.of(c).t('back'),
                    onPressed: () => Navigator.maybePop(c),
                    icon: Icon(Icons.arrow_back, color: g),
                  ),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: TextStyle(color: g, fontSize: 24, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.only(bottom: 20), children: children),
            ),
            if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: bottom),
          ],
        ),
      ),
    );
  }
}

void go(BuildContext c, Widget page) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page));

void say(BuildContext c, String text) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

Future<bool> confirmBox(BuildContext c, String title, String body, String yes) async {
  final s = StoreScope.read(c);
  return await showDialog<bool>(
        context: c,
        builder: (d) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: Text(s.t('cancel'), style: const TextStyle(color: ink)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(
                yes,
                style: const TextStyle(color: moneyOut, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ) ??
      false;
}

/// Asks for one line of text. An empty answer is allowed; null means cancelled.
Future<String?> askText(BuildContext c, String title, {String initial = '', bool number = false, String? help, String? other}) =>
    showDialog<String>(context: c, builder: (_) => _Ask(title, initial, number, help, other));

/// Asks for an amount in birr. Returns santim, -1 for the [other] button, or null.
Future<int?> askAmount(BuildContext c, String title, {int? initial, String? help, String? other, bool zero = false}) async {
  final r = await askText(c, title, initial: initial == null || initial == 0 && !zero ? '' : fmt(initial), number: true, help: help, other: other);
  if (r == null) return null;
  if (r == '\u0000') return -1;
  final v = parseSantim(r);
  return v == null || (v == 0 && !zero) ? null : v;
}

class _Ask extends StatefulWidget {
  const _Ask(this.title, this.initial, this.number, this.help, this.other);
  final String title, initial;
  final bool number;
  final String? help, other;
  @override
  State<_Ask> createState() => _AskState();
}

class _AskState extends State<_Ask> {
  late final ctl = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  bool get ok => !widget.number || parseSantim(ctl.text) != null;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: ctl,
            autofocus: true,
            maxLength: widget.number ? null : 80,
            keyboardType: widget.number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            onSubmitted: (v) => ok ? Navigator.pop(c, v) : null,
            style: widget.number ? figures(26, color: ink) : const TextStyle(color: ink, fontSize: 18),
            decoration: InputDecoration(
              suffixText: widget.number ? s.t('birr') : null,
              suffixStyle: const TextStyle(color: soft, fontSize: 16),
              counterText: '',
            ),
          ),
          if (widget.help != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(widget.help!, style: const TextStyle(color: soft, fontSize: 14)),
            ),
        ],
      ),
      actions: [
        if (widget.other != null)
          TextButton(
            onPressed: () => Navigator.pop(c, '\u0000'),
            child: Text(widget.other!, style: const TextStyle(color: moneyOut)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: Text(s.t('cancel'), style: const TextStyle(color: ink)),
        ),
        TextButton(
          onPressed: ok ? () => Navigator.pop(c, ctl.text) : null,
          child: Text(
            s.t('save'),
            style: TextStyle(color: ok ? ink : soft, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
