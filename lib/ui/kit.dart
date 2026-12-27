import 'dart:math';
import 'dart:ui';

import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';

import '../core/calendar.dart';
import '../core/ledger.dart';
import '../core/money.dart';
import '../core/sms_parser.dart';
import '../core/store.dart';
import 'l10n.dart';

const ink = Color(0xFF17181C);
const _colors = {
  'home': Color(0xFFFF8F6B),
  'food': Color(0xFFF6B92D),
  'family': Color(0xFFB794FF),
  'shopping': Color(0xFFFF8DBB),
  'phone': Color(0xFF62B8F0),
  'transport': Color(0xFF4FC98F),
  'health': Color(0xFFFF7F87),
  'other': Color(0xFFB4BAC6),
  'transfer': Color(0xFFC8C3B4),
};
const _icons = {
  'home': Icons.home_rounded,
  'food': Icons.restaurant_rounded,
  'family': Icons.group_rounded,
  'shopping': Icons.shopping_bag_rounded,
  'phone': Icons.phone_iphone_rounded,
  'transport': Icons.directions_bus_rounded,
  'health': Icons.favorite_rounded,
  'other': Icons.more_horiz_rounded,
  'transfer': Icons.swap_horiz_rounded,
  'salary': Icons.payments_rounded,
  'business': Icons.storefront_rounded,
  'gift': Icons.card_giftcard_rounded,
  'otherIn': Icons.add_rounded,
};
const customColors = [0xFFFFB38A, 0xFF8FDCCB, 0xFFA9BEFF, 0xFFE0A0EC, 0xFFE0C66E, 0xFF9AD27B];
const accents = {'sun': Color(0xFFFFCF24), 'mint': Color(0xFF45D6A0), 'sky': Color(0xFF5DB6FF), 'grape': Color(0xFFB597FF), 'rose': Color(0xFFFF8FB5)};

/// Frosted panes over a soft coloured light. The accent is the person's choice.
class Look extends ThemeExtension<Look> {
  const Look(this.accent, {required this.dark, this.clear = true});
  final Color accent;
  final bool dark, clear;
  static Look of(BuildContext c) => Theme.of(c).extension<Look>()!;

  Color get ground => Color.lerp(dark ? const Color(0xFF0E0F14) : const Color(0xFFF7F6F2), accent, dark ? .05 : .14)!;
  Color get ink => dark ? const Color(0xFFF6F6F8) : const Color(0xFF17181C);
  Color get soft => dark ? const Color(0xFFB9BBC6) : const Color(0xFF565862);
  Color get pane => clear ? (dark ? const Color(0x1FFFFFFF) : const Color(0xB3FFFFFF)) : solid;
  Color get solid => dark ? const Color(0xFF23242C) : const Color(0xFFFDFCFA);
  Color get edge => dark ? const Color(0x33FFFFFF) : const Color(0xF2FFFFFF);
  Color get line => dark ? const Color(0x26FFFFFF) : const Color(0x1417181C);
  Color get moneyIn => dark ? const Color(0xFF78E5A6) : const Color(0xFF14683C);
  Color get moneyOut => dark ? const Color(0xFFFF9D90) : const Color(0xFFB92518);
  @override
  Look copyWith() => this;
  @override
  Look lerp(Look? o, double t) => o == null || t < .5 ? this : o;
}

ThemeData theme(Look l) {
  final b = l.dark ? Brightness.dark : Brightness.light;
  final base = ThemeData(brightness: b, fontFamily: 'Instrument', fontFamilyFallback: const ['Ethiopic']);
  final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(28));
  InputBorder field(double w) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: w == 0 ? BorderSide.none : BorderSide(color: l.ink, width: w),
  );
  return base.copyWith(
    scaffoldBackgroundColor: l.ground,
    textTheme: base.textTheme.apply(bodyColor: l.ink, displayColor: l.ink),
    colorScheme: ColorScheme.fromSeed(seedColor: l.accent, brightness: b, primary: l.ink, onPrimary: l.solid, surface: l.solid, onSurface: l.ink),
    extensions: [l],
    iconTheme: IconThemeData(color: l.ink),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: CupertinoPageTransitionsBuilder()}),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      contentTextStyle: const TextStyle(color: Colors.white, fontFamily: 'Instrument', fontFamilyFallback: ['Ethiopic'], fontSize: 15),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: l.solid,
      surfaceTintColor: Colors.transparent,
      shape: round,
      titleTextStyle: TextStyle(color: l.ink, fontSize: 20, fontWeight: FontWeight.w700, fontFamily: 'Instrument', fontFamilyFallback: const ['Ethiopic']),
      contentTextStyle: TextStyle(color: l.ink, fontSize: 16, height: 1.45, fontFamily: 'Instrument', fontFamilyFallback: const ['Ethiopic']),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: l.solid,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: l.ink, disabledForegroundColor: l.soft.withValues(alpha: .5)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: l.line,
      labelStyle: TextStyle(color: l.soft),
      hintStyle: TextStyle(color: l.soft),
      border: field(0),
      enabledBorder: field(0),
      focusedBorder: field(1.5),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: l.ink, selectionHandleColor: l.ink, selectionColor: l.accent.withValues(alpha: .4)),
  );
}

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child}) : super(notifier: store);
  static Store of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
  static Store read(BuildContext c) => c.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

extension StoreText on Store {
  String t(String k) => tr(k, am);
  String cat(String? id) => id == null ? t('unsorted') : customCats.where((c) => c.id == id).firstOrNull?.name ?? t(id);
  Color catColor(String? id) => _colors[id] ?? (incomeCats.contains(id) ? const Color(0xFF7ED9A2) : Color(customCats.where((c) => c.id == id).firstOrNull?.color ?? 0xFFC9CBD3));
  IconData catIcon(String? id) => _icons[id] ?? (id == null ? Icons.question_mark_rounded : Icons.sell_rounded);
  String hid(String v, bool hidden) => hidden ? '••••' : v;
  String title(Tx x) => x.party ?? (x.cat != null ? cat(x.cat) : t(x.isIn ? 'gotNew' : 'spentNew'));
  String accountName(Account a) => a.name ?? (a.bank == null ? t('cash') : a.bank!.label);
  String day(DateTime d) {
    final n = now(), k = DateTime(n.year, n.month, n.day).difference(DateTime(d.year, d.month, d.day)).inHours;
    int year(DateTime x) => ethiopian ? toEthiopian(x).year : x.year;
    if (k.abs() < 2) return t('today');
    if (k > 20 && k < 27) return t('yesterday');
    return dayLabel(d, am: am, ethiopian: ethiopian) + (year(d) == year(n) ? '' : ' ${year(d)}');
  }
}

/// Figures with even widths, so amounts line up.
TextStyle figures(double size, {FontWeight weight = FontWeight.w500, Color? color}) =>
    TextStyle(fontSize: size, height: 1.2, color: color, letterSpacing: size > 24 ? -size * .03 : 0, fontWeight: weight, fontFeatures: const [FontFeature.tabularFigures()]);

/// The coloured light behind the glass. Painted once, so panes need no costly blur.
class Ground extends StatelessWidget {
  const Ground({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext c) => Stack(
    children: [
      Positioned.fill(
        child: RepaintBoundary(child: CustomPaint(painter: _Light(Look.of(c)))),
      ),
      child,
    ],
  );
}

class _Light extends CustomPainter {
  _Light(this.l);
  final Look l;
  @override
  void paint(Canvas c, Size s) {
    final all = Offset.zero & s;
    c.drawRect(all, Paint()..color = l.ground);
    void glow(Offset at, double r, Color color) =>
        c.drawRect(all, Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: at, radius: r)));
    final turn = HSLColor.fromColor(l.accent), near = turn.withHue((turn.hue + 330) % 360).toColor();
    glow(Offset(s.width * .1, s.height * .04), s.width * 1.05, l.accent.withValues(alpha: l.dark ? .22 : .40));
    glow(Offset(s.width * 1.05, s.height * .42), s.width * .85, near.withValues(alpha: l.dark ? .10 : .14));
    glow(Offset(s.width * .05, s.height * .95), s.width * .9, l.accent.withValues(alpha: l.dark ? .08 : .16));
  }

  @override
  bool shouldRepaint(_Light o) => o.l.accent != l.accent || o.l.dark != l.dark;
}

BoxDecoration glassBox(Look l, double r) => BoxDecoration(
  color: l.pane,
  borderRadius: BorderRadius.circular(r),
  border: Border.all(color: l.edge),
  boxShadow: l.dark || !l.clear ? null : const [BoxShadow(color: Color(0x0F000000), blurRadius: 18, offset: Offset(0, 6), blurStyle: BlurStyle.outer)],
);

/// Real frost, for the few things that float over moving content.
class Frost extends StatelessWidget {
  const Frost({super.key, required this.child, this.radius = const BorderRadius.all(Radius.circular(34)), this.color});
  final Widget child;
  final BorderRadius radius;
  final Color? color;
  @override
  Widget build(BuildContext c) {
    final l = Look.of(c);
    final box = DecoratedBox(
      decoration: BoxDecoration(
        color: l.clear ? (color ?? l.solid.withValues(alpha: l.dark ? .62 : .66)) : l.solid,
        borderRadius: radius,
        border: Border.all(color: l.edge),
      ),
      child: child,
    );
    return ClipRRect(
      borderRadius: radius,
      child: l.clear ? BackdropFilter(filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22), child: box) : box,
    );
  }
}

/// An amount with its direction shown three ways: arrow, sign and colour.
class Money extends StatelessWidget {
  const Money(this.santim, {super.key, required this.isIn, required this.hidden, this.size = 16});
  final int santim;

  /// Asked for every time, so that no page can forget about hidden amounts.
  final bool isIn, hidden;
  final double size;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c);
    final color = isIn ? l.moneyIn : l.moneyOut;
    final sign = santim == 0 ? '' : (isIn ? '+' : '−');
    return Semantics(
      label: '${s.t(isIn ? 'in' : 'out')} ${hidden ? s.t('hidden') : '${fmt(santim)} ${s.t('birr')}'}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isIn ? Icons.south_west_rounded : Icons.north_east_rounded, size: size * .95, color: color),
          SizedBox(width: size * .2),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                hidden ? '••••' : '$sign${fmt(santim)}',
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

/// One glass card.
class Paper extends StatelessWidget {
  const Paper({super.key, this.title, this.trailing, required this.children, this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 14), this.onTap});
  final String? title;
  final Widget? trailing;
  final List<Widget> children;
  final EdgeInsets margin;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext c) {
    final l = Look.of(c);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: glassBox(l, 26),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: DefaultTextStyle.merge(
              style: TextStyle(color: l.ink, fontSize: 16),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (title != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                header: true,
                                child: Text(title!, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                              ),
                            ),
                            ?trailing,
                          ],
                        ),
                      ),
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Hair extends StatelessWidget {
  const Hair({super.key});
  @override
  Widget build(BuildContext c) => Divider(height: 17, thickness: 1, color: Look.of(c).line);
}

/// Keeps a value at the right edge without pushing its label out.
class Tail extends StatelessWidget {
  const Tail({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext c) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(c).width * .38),
    child: child,
  );
}

/// True when text is so large that two things side by side would break words.
bool largeText(BuildContext c) => MediaQuery.textScalerOf(c).scale(10) > 13;

/// [label] on the left and [child] on the right, or below with large text.
class LabelRow extends StatelessWidget {
  const LabelRow({super.key, required this.label, required this.child});
  final Widget label, child;
  @override
  Widget build(BuildContext c) => largeText(c)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            label,
            Align(alignment: Alignment.centerRight, child: child),
          ],
        )
      : Row(
          children: [
            Expanded(flex: 9, child: label),
            const SizedBox(width: 10),
            Flexible(
              flex: 11,
              child: Align(alignment: Alignment.centerRight, child: child),
            ),
          ],
        );
}

/// Label on the left, value on the right.
class Line extends StatelessWidget {
  const Line(this.label, this.value, {super.key, this.strong = false, this.child});
  final String label, value;
  final bool strong;
  final Widget? child;

  Widget _value() {
    final text = Text(
      value,
      textAlign: TextAlign.right,
      style: figures(strong ? 18 : 15, weight: strong ? FontWeight.w700 : FontWeight.w600),
    );
    // An amount must never break in two. A name may.
    return RegExp(r'^[\d+−•]').hasMatch(value) ? FittedBox(fit: BoxFit.scaleDown, child: text) : text;
  }

  @override
  Widget build(BuildContext c) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: LabelRow(
        label: Text(
          label,
          style: TextStyle(fontSize: strong ? 17 : 15, color: strong ? null : Look.of(c).soft, fontWeight: strong ? FontWeight.w700 : FontWeight.w500),
        ),
        child: child ?? _value(),
      ),
    ),
  );
}

/// Money in and money out side by side.
class InOut extends StatelessWidget {
  const InOut(this.sums, {super.key, required this.hidden, this.size = 19});
  final Sums sums;
  final bool hidden;
  final double size;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c);
    Widget side(int v, bool isIn) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.t(isIn ? 'in' : 'out'),
            style: TextStyle(color: l.soft, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Money(v, isIn: isIn, size: size, hidden: hidden),
        ],
      ),
    );
    return Row(children: [side(sums.income, true), const SizedBox(width: 12), side(sums.spent, false)]);
  }
}

/// A rounded progress line.
class Bar extends StatelessWidget {
  const Bar(this.part, this.color, {super.key, this.height = 8});
  final double part, height;
  final Color color;
  @override
  Widget build(BuildContext c) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: Container(
      height: height,
      color: Look.of(c).line,
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: part.clamp(0, 1).toDouble(),
        child: Container(
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height)),
        ),
      ),
    ),
  );
}

/// The round mark of a category.
class CatDot extends StatelessWidget {
  const CatDot(this.cat, {super.key, this.isIn = false, this.size = 42});
  final String? cat;
  final bool isIn;
  final double size;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c), plain = cat == null || cat == 'unsorted';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: plain ? l.line : s.catColor(cat), shape: BoxShape.circle),
      child: Icon(plain && isIn ? Icons.south_west_rounded : s.catIcon(plain ? null : cat), size: size * .5, color: plain ? l.soft : ink),
    );
  }
}

/// The bank's own app icon, so an account is known at a glance. Cash has a note.
class BankLogo extends StatelessWidget {
  const BankLogo(this.bank, {super.key, this.size = 42});
  final Bank? bank;
  final double size;
  @override
  Widget build(BuildContext c) {
    final l = Look.of(c), b = bank;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .28),
          border: Border.all(color: l.dark ? const Color(0x33FFFFFF) : const Color(0x1F17181C)),
        ),
        decoration: BoxDecoration(color: b == null ? const Color(0xFF14523A) : Colors.white, borderRadius: BorderRadius.circular(size * .28)),
        child: b == null
            ? Icon(Icons.payments_rounded, color: Colors.white, size: size * .56)
            : Image.asset('assets/banks/${b.name}.png', fit: BoxFit.cover, filterQuality: FilterQuality.medium),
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
        for (final id in [...isIn ? incomeCats : s.catIds, 'transfer']) Pill(s.cat(id), icon: s.catIcon(id), dot: s.catColor(id), on: value == id, onTap: () => onPick(id)),
      ],
    );
  }
}

/// A small rounded choice.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.icon, this.lead, this.dot, this.on = false, required this.onTap});
  final String text;
  final IconData? icon;
  final Widget? lead;
  final Color? dot;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext c) {
    final l = Look.of(c);
    final fg = on ? l.solid : l.ink;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? l.ink : l.pane,
        shape: StadiumBorder(side: BorderSide(color: on ? l.ink : l.edge)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: EdgeInsets.fromLTRB(icon == null && lead == null ? 16 : 8, 6, 16, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (lead != null) Padding(padding: const EdgeInsets.only(right: 8), child: lead),
                  if (icon != null) ...[
                    dot == null
                        ? Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Icon(icon, size: 19, color: fg),
                          )
                        : CircleAvatar(
                            radius: 16,
                            backgroundColor: dot,
                            child: Icon(icon, size: 17, color: const Color(0xFF17181C)),
                          ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      text,
                      style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 15),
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

/// The main button of a page, or a quieter second one.
class Big extends StatelessWidget {
  const Big(this.text, this.onTap, {super.key, this.quiet = false, this.icon});
  final String text;
  final VoidCallback? onTap;
  final bool quiet;
  final IconData? icon;
  @override
  Widget build(BuildContext c) {
    final l = Look.of(c), fg = quiet ? l.ink : ink;
    return Opacity(
      opacity: onTap == null ? .45 : 1,
      child: Material(
        color: quiet ? l.line : l.accent,
        borderRadius: BorderRadius.circular(27),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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

/// A segmented control with a sliding thumb.
class Seg<T> extends StatelessWidget {
  const Seg(this.options, this.value, this.onPick, {super.key});
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onPick;
  @override
  Widget build(BuildContext c) {
    final l = Look.of(c), keys = options.keys.toList(), n = keys.length, i = max(0, keys.indexOf(value));
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: l.line, borderRadius: BorderRadius.circular(25)),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: MediaQuery.disableAnimationsOf(c) ? Duration.zero : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment(n == 1 ? 0 : -1 + 2 * i / (n - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: l.dark ? const Color(0xFF5A5C68) : Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 6, offset: Offset(0, 2))],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final e in options.entries)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: e.key == value,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => onPick(e.key),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(e.value, style: TextStyle(fontWeight: e.key == value ? FontWeight.w700 : FontWeight.w500, fontSize: 15)),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A round glass button.
class GlassButton extends StatelessWidget {
  const GlassButton(this.icon, this.tip, this.onTap, {super.key});
  final IconData icon;
  final String tip;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext c) {
    final l = Look.of(c);
    return Tooltip(
      message: tip,
      child: Semantics(
        button: true,
        child: Material(
          color: l.pane,
          shape: CircleBorder(side: BorderSide(color: l.edge)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox.square(dimension: 48, child: Icon(icon, size: 22, color: onTap == null ? l.soft.withValues(alpha: .4) : l.ink)),
          ),
        ),
      ),
    );
  }
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.size = 28});
  final String text;
  final double size;
  @override
  Widget build(BuildContext c) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.only(right: 10),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          maxLines: 1,
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, letterSpacing: -.4),
        ),
      ),
    ),
  );
}

/// One settings line: icon, name, small help, and a value or switch.
class Item extends StatelessWidget {
  const Item(this.icon, this.title, {super.key, this.help, this.value, this.on, this.onSwitch, this.onTap, this.lead});
  final IconData? icon;
  final Widget? lead;
  final String title;
  final String? help, value;
  final bool? on;
  final ValueChanged<bool>? onSwitch;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext c) {
    final l = Look.of(c);
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: on == null ? onTap : () => onSwitch?.call(!on!),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                if (lead != null) Padding(padding: const EdgeInsets.only(right: 12), child: lead),
                if (icon != null)
                  Container(
                    width: 32,
                    height: 32,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      color: l.accent.withValues(alpha: l.dark ? .22 : .5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 18, color: l.ink),
                  ),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      if (help != null) Text(help!, style: TextStyle(color: l.soft, fontSize: 13, height: 1.3)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (on != null)
                  CupertinoSwitch(value: on!, onChanged: onSwitch, activeTrackColor: l.dark ? const Color(0xFF30B566) : const Color(0xFF2E9F5B))
                else ...[
                  if (value != null)
                    Tail(
                      child: Text(
                        value!,
                        textAlign: TextAlign.right,
                        style: TextStyle(color: l.soft, fontSize: 15),
                      ),
                    ),
                  Icon(Icons.chevron_right_rounded, size: 21, color: l.soft),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A second-level page with a round back button.
class SubPage extends StatelessWidget {
  const SubPage({super.key, required this.title, required this.children, this.bottom, this.action});
  final String title;
  final Widget? action;
  final List<Widget> children;
  final Widget? bottom;
  @override
  Widget build(BuildContext c) => Scaffold(
    body: Ground(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  GlassButton(Icons.arrow_back_ios_new_rounded, StoreScope.of(c).t('back'), () => Navigator.maybePop(c)),
                  const SizedBox(width: 14),
                  Expanded(child: Heading(title, size: 24)),
                  ?action,
                ],
              ),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.only(bottom: 24), children: children),
            ),
            if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 14), child: bottom),
          ],
        ),
      ),
    ),
  );
}

/// Shows or hides some amounts. While the switch for all accounts hides
/// everything, one eye alone cannot show its amounts, so it says why.
class Eye extends StatelessWidget {
  const Eye({super.key, required this.shut, required this.onTap, this.name, this.round = false, this.color, this.all = false});

  /// True when the amounts are hidden.
  final bool shut;
  final VoidCallback onTap;

  /// What it belongs to, for a screen reader: "CBE", "This week".
  final String? name;

  /// True for the switch for all accounts itself.
  final bool all;
  final bool round;
  final Color? color;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), off = shut || s.hideMoney;
    final tip = '${s.t(off ? 'show' : 'hide')}${name == null ? '' : ': $name'}', icon = off ? Icons.visibility_off_rounded : Icons.visibility_rounded;
    void tap() {
      if (all || !s.hideMoney) return onTap();
      ScaffoldMessenger.of(c)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(s.t('allHidden')),
            action: SnackBarAction(label: s.t('showAllNow'), textColor: const Color(0xFFFFCF24), onPressed: () => s.set('hide', '0')),
          ),
        );
    }

    // The words are a label, not only a tooltip, so that every screen reader says them.
    return Semantics(
      container: true,
      button: true,
      label: tip,
      onTap: tap,
      excludeSemantics: true,
      child: round
          ? GlassButton(icon, tip, tap)
          : IconButton(
              tooltip: tip,
              onPressed: tap,
              icon: Icon(icon, size: 21, color: color ?? Look.of(c).ink),
            ),
    );
  }
}

/// Room kept free under a list for the floating tab bar.
double barRoom(BuildContext c) => 92 + MediaQuery.viewPaddingOf(c).bottom;

void go(BuildContext c, Widget page) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page));

void say(BuildContext c, String text) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// A sheet of frosted glass from the bottom of the screen.
Future<T?> sheet<T>(BuildContext c, WidgetBuilder build) => showModalBottomSheet<T>(
  context: c,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  elevation: 0,
  barrierColor: Colors.black38,
  builder: (x) => Frost(
    radius: const BorderRadius.vertical(top: Radius.circular(32)),
    color: Look.of(x).solid.withValues(alpha: .86),
    child: Material(
      color: Colors.transparent,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 5,
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              decoration: BoxDecoration(color: Look.of(x).soft.withValues(alpha: .4), borderRadius: BorderRadius.circular(3)),
            ),
            Flexible(child: build(x)),
          ],
        ),
      ),
    ),
  ),
);

/// Picks one of a few named things.
Future<T?> choose<T>(BuildContext c, String title, Map<T, String> options, {T? value, Widget Function(T)? lead}) => sheet<T>(
  c,
  (d) => ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
    children: [
      Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (options.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(StoreScope.read(d).t('nothing'))),
      for (final e in options.entries)
        Semantics(
          selected: e.key == value,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.pop(d, e.key),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: Row(
                children: [
                  if (lead != null) Padding(padding: const EdgeInsets.fromLTRB(0, 6, 14, 6), child: lead(e.key)),
                  Expanded(
                    child: Text(e.value, style: TextStyle(fontSize: 17, fontWeight: e.key == value ? FontWeight.w700 : FontWeight.w500)),
                  ),
                  if (e.key == value) const Icon(Icons.check_rounded),
                ],
              ),
            ),
          ),
        ),
    ],
  ),
);

Future<bool> confirmBox(BuildContext c, String title, String body, String yes) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(StoreScope.read(c).t('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(
              yes,
              style: TextStyle(color: Look.of(c).moneyOut, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ) ??
    false;

/// Asks for one line of text. An empty answer is allowed; null means cancelled.
Future<String?> askText(BuildContext c, String title, {String initial = ''}) => showDialog<String>(context: c, builder: (_) => _Ask(title, initial, false, null, null));

/// Asks for an amount in birr. Returns santim, -1 for the [other] button, or null.
Future<int?> askAmount(BuildContext c, String title, {int? initial, String? help, String? other, bool zero = false}) async {
  final r = await showDialog<String>(
    context: c,
    builder: (_) => _Ask(title, initial == null || initial == 0 && !zero ? '' : fmt(initial), true, help, other, zero: zero),
  );
  if (r == null) return null;
  if (r == '\u0000') return -1;
  final v = parseSantim(r);
  return v;
}

class _Ask extends StatefulWidget {
  const _Ask(this.title, this.initial, this.number, this.help, this.other, {this.zero = false});
  final String title, initial;
  final bool number, zero;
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

  bool get ok {
    if (!widget.number) return true;
    final v = parseSantim(ctl.text);
    return v != null && (v > 0 || widget.zero);
  }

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
            style: widget.number ? figures(28) : const TextStyle(fontSize: 18),
            decoration: InputDecoration(
              suffixText: widget.number ? s.t('birr') : null,
              suffixStyle: TextStyle(color: Look.of(c).soft, fontSize: 16),
              counterText: '',
            ),
          ),
          if (widget.help != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(widget.help!, style: TextStyle(color: Look.of(c).soft, fontSize: 14)),
            ),
        ],
      ),
      actions: [
        if (widget.other != null)
          TextButton(
            onPressed: () => Navigator.pop(c, '\u0000'),
            child: Text(widget.other!, style: TextStyle(color: Look.of(c).moneyOut)),
          ),
        TextButton(onPressed: () => Navigator.pop(c), child: Text(s.t('cancel'))),
        TextButton(
          onPressed: ok ? () => Navigator.pop(c, ctl.text) : null,
          child: Text(s.t('save'), style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}

/// A day in the calendar and the language the person chose. Android's own picker
/// knows neither the Ethiopian calendar nor our words.
Future<DateTime?> pickDay(BuildContext c, DateTime start, {required DateTime last}) => showDialog<DateTime>(context: c, builder: (_) => _Days(start, last));

class _Days extends StatefulWidget {
  const _Days(this.start, this.last);
  final DateTime start, last;
  @override
  State<_Days> createState() => _DaysState();
}

class _DaysState extends State<_Days> {
  Period? shown;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c), eth = s.ethiopian;
    final p = shown ??= Period.of(widget.start, ethiopian: eth), next = p.step(1, ethiopian: eth);
    final lead = s.sunday ? p.start.weekday % 7 : p.start.weekday - 1;
    final n = DateTime.utc(p.end.year, p.end.month, p.end.day).difference(DateTime.utc(p.start.year, p.start.month, p.start.day)).inDays;
    Widget day(int i) {
      final d = DateTime(p.start.year, p.start.month, p.start.day + i), on = DateUtils.isSameDay(d, widget.start), off = d.isAfter(widget.last);
      return Semantics(
        button: true,
        enabled: !off,
        selected: on,
        label: dayLabel(d, am: s.am, ethiopian: eth),
        excludeSemantics: true,
        onTap: off ? null : () => Navigator.pop(c, d),
        child: InkResponse(
          onTap: off ? null : () => Navigator.pop(c, d),
          child: Container(
            alignment: Alignment.center,
            decoration: on ? BoxDecoration(color: l.accent, shape: BoxShape.circle) : null,
            child: Text(
              '${eth ? toEthiopian(d).day : d.day}',
              textScaler: MediaQuery.textScalerOf(c).clamp(maxScaleFactor: 1.4),
              style: TextStyle(
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                color: on
                    ? ink
                    : off
                    ? l.soft.withValues(alpha: .4)
                    : l.ink,
              ),
            ),
          ),
        ),
      );
    }

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  GlassButton(
                    Icons.chevron_left_rounded,
                    monthLabel(
                      p.step(-1, ethiopian: eth),
                      am: s.am,
                      ethiopian: eth,
                    ),
                    () => setState(() => shown = p.step(-1, ethiopian: eth)),
                  ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        monthLabel(p, am: s.am, ethiopian: eth),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  GlassButton(Icons.chevron_right_rounded, monthLabel(next, am: s.am, ethiopian: eth), next.start.isAfter(widget.last) ? null : () => setState(() => shown = next)),
                ],
              ),
              const SizedBox(height: 8),
              ExcludeSemantics(
                child: Row(
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: Text(
                          s.t('weekLetters').split(' ')[(i + (s.sunday ? 6 : 0)) % 7],
                          textAlign: TextAlign.center,
                          textScaler: MediaQuery.textScalerOf(c).clamp(maxScaleFactor: 1.4),
                          style: TextStyle(color: l.soft, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
              ),
              for (var w = 0; w * 7 < lead + n; w++)
                Row(
                  children: [for (var i = w * 7 - lead; i < w * 7 - lead + 7; i++) Expanded(child: SizedBox(height: 48, child: i < 0 || i >= n ? null : day(i)))],
                ),
              TextButton(onPressed: () => Navigator.pop(c), child: Text(s.t('cancel'))),
            ],
          ),
        ),
      ),
    );
  }
}
