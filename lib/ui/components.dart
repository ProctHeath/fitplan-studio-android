import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../logic/stats.dart';
import '../logic/store.dart';
import '../logic/workout.dart';
import 'theme.dart';

abstract final class Format {
  static final _whole = NumberFormat.decimalPattern('fr');
  static final _decimal = NumberFormat('#,##0.#', 'fr');

  static String whole(num value) => _whole.format(value.round());

  /// Une décimale au plus.
  static String decimal(num value) => _decimal.format(value);

  static String duration(int minutes) {
    if (minutes < 60) return '$minutes min';
    final rest = minutes % 60;
    return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h ${rest.toString().padLeft(2, '0')}';
  }

  static String count(int n, String word) => '${whole(n)} $word${n > 1 ? 's' : ''}';

  static String clock(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  static final _dates = <String, DateFormat>{};

  static String date(String pattern, DateTime date) => (_dates[pattern] ??= DateFormat(pattern, 'fr')).format(date);
}

extension ProgramFacts on WorkoutProgram {
  String facts(double weight) => exercises.isEmpty
      ? "Aucun exercice pour l'instant"
      : '${Format.duration(plannedMinutes)} · ${plannedCalories(weight)} kcal · $difficulty';
}

void open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// Un onglet caché, ou recouvert par un autre écran, ne se redessine pas à chaque changement :
/// il se met à jour quand il réapparaît.
class StoreTab extends StatefulWidget {
  const StoreTab({super.key, required this.isActive, required this.builder});

  final bool isActive;
  final Widget Function(Store store) builder;

  @override
  State<StoreTab> createState() => _StoreTabState();
}

class _StoreTabState extends State<StoreTab> {
  late final Store _store = context.read<Store>()..addListener(_onChange);
  Widget? _page;
  var _isStale = false;
  var _isVisible = false;

  void _onChange() {
    _isStale = true;
    if (_isVisible) setState(() {});
  }

  @override
  void dispose() {
    _store.removeListener(_onChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _isVisible = widget.isActive && (ModalRoute.isCurrentOf(context) ?? true);
    if (_page == null || _isStale && _isVisible) {
      _page = widget.builder(_store);
      _isStale = false;
    }
    return _page!;
  }
}

/// Page à grand titre qui se replie au défilement.
class LargeTitlePage extends StatelessWidget {
  const LargeTitlePage({super.key, required this.title, this.actions, required this.children});

  final String title;
  final List<Widget>? actions;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverAppBar(
        pinned: true,
        expandedHeight: 116,
        actions: actions,
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        flexibleSpace: FlexibleSpaceBar(
          expandedTitleScale: 1.55,
          titlePadding: const EdgeInsetsDirectional.only(start: 18, end: 64, bottom: 14),
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        sliver: SliverList.list(children: children),
      ),
    ],
  );
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, this.title, this.onTap, this.padding = const EdgeInsets.all(18), required this.child});

  final String? title;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: padding,
        child: title == null
            ? child
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title!, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(height: 14),
                  child,
                ],
              ),
      ),
    ),
  );
}

/// Groupe de lignes dans une carte, avec titre et note facultatifs.
class Section extends StatelessWidget {
  const Section({super.key, this.title, this.header, this.footer, this.spacing = 20, required this.children});

  final String? title;
  final Widget? header;
  final String? footer;
  final double spacing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (title != null || header != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
          child:
              header ??
              Semantics(
                header: true,
                child: Text(
                  title!,
                  style: const TextStyle(color: AppColors.secondary, fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
        ),
      Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: Column(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const Divider(indent: 18, endIndent: 18),
              Semantics(container: true, child: child),
            ],
          ],
        ),
      ),
      if (footer != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
          child: Text(footer!, style: const TextStyle(color: AppColors.secondary, fontSize: 13)),
        ),
      SizedBox(height: spacing),
    ],
  );
}

class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, required this.color, this.size = 44});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.27),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(color, Colors.white, 0.18)!, color],
      ),
    ),
    child: Icon(icon, color: Colors.white, size: size * 0.56),
  );
}

class Ring extends StatelessWidget {
  const Ring({super.key, required this.progress, required this.color, this.width = 14, this.duration});

  final double progress;
  final Color color;
  final double width;
  final Duration? duration;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: progress.isFinite ? progress.clamp(0.0, 1.0) : 0),
    duration: duration ?? const Duration(milliseconds: 600),
    curve: duration == null ? Curves.easeOutCubic : Curves.linear,
    builder: (_, value, _) => CustomPaint(painter: _RingPainter(value, color, width), child: const SizedBox.expand()),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.progress, this.color, this.width);

  final double progress;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - width / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color.withValues(alpha: 0.22);
    canvas.drawCircle(center, radius, paint);
    if (progress <= 0) return;
    paint
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -math.pi / 2, 2 * math.pi * progress, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color || old.width != width;
}

class Metric extends StatelessWidget {
  const Metric({super.key, required this.label, required this.value, this.unit = '', this.color});

  final String label;
  final String value;
  final String unit;
  final Color? color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(color: AppColors.secondary, fontSize: 14)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              text: value,
              children: [if (unit.isNotEmpty) TextSpan(text: ' $unit', style: const TextStyle(fontSize: 15))],
            ),
            maxLines: 1,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: color),
          ),
        ),
      ],
    ),
  );
}

class MacroBar extends StatelessWidget {
  const MacroBar({super.key, required this.label, required this.value, required this.target, required this.color});

  final String label;
  final double value;
  final double target;
  final Color color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppColors.secondary, fontSize: 13)),
        const SizedBox(height: 7),
        ExcludeSemantics(
          child: ProgressLine(value: target <= 0 ? 0 : value / target, color: color),
        ),
        const SizedBox(height: 7),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${Format.whole(value)} / ${Format.whole(target)} g',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value.clamp(0, 1),
    color: color,
    backgroundColor: AppColors.divider,
    minHeight: 5,
    borderRadius: BorderRadius.circular(3),
  );
}

class SessionRow extends StatelessWidget {
  const SessionRow({super.key, required this.session, this.padding = EdgeInsets.zero});

  final WorkoutSession session;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    // Une séance supprimée depuis reprend l'apparence par défaut.
    final style = context.read<Store>().program(session.programId)?.style ?? const ProgramStyle();
    return MergeSemantics(
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            IconTile(icon: style.iconData, color: style.color, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(session.programName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                  Text(
                    Format.date('EEE d MMM, HH:mm', session.date),
                    style: const TextStyle(color: AppColors.secondary, fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${Format.whole(session.caloriesBurned)} kcal',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.burned),
                ),
                Text(
                  Format.duration(session.durationMinutes),
                  style: const TextStyle(color: AppColors.secondary, fontSize: 14),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Barres par jour, sur une semaine (7) ou un mois (30).
class DayChart extends StatelessWidget {
  const DayChart({super.key, required this.days, required this.value, required this.color, this.target});

  final List<DayTotal> days;
  final double Function(DayTotal) value;
  final Color color;
  final double? target;

  @override
  Widget build(BuildContext context) {
    final values = [for (final d in days) value(d)];
    final isWeek = days.length <= 7;
    return Semantics(
      label:
          'Graphique : ${[for (final (i, d) in days.indexed)
            if (values[i] > 0) '${Format.date('d MMMM', d.date)}, ${Format.whole(values[i])} kcal'].join(' ; ')}',
      child: CustomPaint(
        painter: _ChartPainter(
          values: values,
          labels: {
            for (var i = 0; i < days.length; i += isWeek ? 1 : 7)
              i: isWeek ? 'LMMJVSD'[days[i].date.weekday - 1] : Format.date('d MMM', days[i].date),
          },
          color: color,
          target: target,
          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.values,
    required this.labels,
    required this.color,
    required this.target,
    required this.textScaler,
  });

  final List<double> values;
  final Map<int, String> labels;
  final Color color;
  final double? target;
  final TextScaler textScaler;

  TextPainter _text(String text) => TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(color: AppColors.secondary, fontSize: 11.5),
    ),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  /// Pas « rond » (1, 2, 5 × 10ⁿ) pour deux à quatre graduations.
  static double _step(double maximum) {
    final raw = maximum / 3;
    final power = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    return [1, 2, 5, 10].map((m) => m * power).firstWhere((s) => s >= raw);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final highest = math.max(values.reduce(math.max), target ?? 0);
    final maximum = highest > 0 ? highest * 1.08 : 100.0;
    final step = _step(maximum);
    final ticks = [for (var t = 0.0; t <= maximum; t += step) (t, _text(Format.whole(t)))];
    final right = size.width - ticks.map((t) => t.$2.width).reduce(math.max) - 8;
    final bottom = size.height - _text('0').height - 6;
    double y(double v) => bottom - v / maximum * (bottom - 6);

    final line = Paint()
      ..color = AppColors.divider
      ..strokeWidth = 1;
    for (final (value, label) in ticks) {
      canvas.drawLine(Offset(0, y(value)), Offset(right, y(value)), line);
      label.paint(canvas, Offset(right + 8, y(value) - label.height / 2));
    }

    final slot = right / values.length;
    final isWeek = values.length <= 7;
    final width = slot * (isWeek ? 0.55 : 0.7);
    for (final (i, v) in values.indexed) {
      final x = slot * i;
      if (v > 0) {
        final radius = Radius.circular(isWeek ? 6 : 2);
        final rect = Rect.fromLTRB(x + (slot - width) / 2, y(v), x + (slot + width) / 2, bottom);
        canvas.drawRRect(
          RRect.fromRectAndCorners(rect, topLeft: radius, topRight: radius),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(color, Colors.white, 0.18)!, color],
            ).createShader(rect),
        );
      }
      if (labels[i] case final text?) {
        final label = _text(text);
        final dx = isWeek ? x + (slot - label.width) / 2 : x;
        if (dx + label.width <= right + 4) label.paint(canvas, Offset(dx, bottom + 6));
      }
    }

    if (target case final target?) {
      final dash = Paint()
        ..color = AppColors.secondary
        ..strokeWidth = 1.2;
      for (var x = 0.0; x < right; x += 9) {
        canvas.drawLine(Offset(x, y(target)), Offset(math.min(x + 5, right), y(target)), dash);
      }
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      !listEquals(old.values, values) ||
      old.target != target ||
      old.color != color ||
      old.textScaler != textScaler ||
      !mapEquals(old.labels, labels);
}

/// Champ numérique qui accepte la virgule. Toucher le champ sélectionne la valeur.
class NumberField extends StatefulWidget {
  const NumberField({
    super.key,
    required this.title,
    required this.unit,
    required this.value,
    required this.range,
    required this.onChanged,
    this.decimals = false,
    this.action = TextInputAction.next,
  });

  final String title;
  final String unit;
  final double? value;
  final (double, double) range;
  final ValueChanged<double?> onChanged;
  final bool decimals;
  final TextInputAction action;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final _controller = TextEditingController(
    text: widget.value == null ? '' : Format.decimal(widget.value!).replaceAll(RegExp(r'\s'), ''),
  );
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus) {
        _controller.selection = TextSelection(baseOffset: 0, extentOffset: _controller.text.length);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  double? _parse(String text) => double.tryParse(text.replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    final value = _parse(_controller.text);
    final invalid =
        _controller.text.isNotEmpty && (value == null || value < widget.range.$1 || value > widget.range.$2);
    return ListTile(
      onTap: _focus.requestFocus,
      title: Text(widget.title),
      trailing: SizedBox(
        width: 160,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                label: widget.title,
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  textAlign: TextAlign.end,
                  keyboardType: TextInputType.numberWithOptions(decimal: widget.decimals),
                  textInputAction: widget.action,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(widget.decimals ? r'[0-9.,]' : r'[0-9]'))],
                  style: TextStyle(fontSize: 17, color: invalid ? Theme.of(context).colorScheme.error : null),
                  decoration: const InputDecoration(border: InputBorder.none, hintText: '0'),
                  onChanged: (text) => setState(() => widget.onChanged(_parse(text))),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(widget.unit, style: const TextStyle(fontSize: 17, color: AppColors.secondary)),
          ],
        ),
      ),
    );
  }
}

/// Ligne qui ouvre un menu de choix.
class ChoiceTile<T> extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.title,
    required this.value,
    required this.options,
    required this.label,
    required this.onChanged,
    this.placeholder = 'Choisir',
  });

  final String title;
  final T? value;
  final List<T> options;
  final String Function(T) label;
  final ValueChanged<T> onChanged;
  final String placeholder;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
    tooltip: title,
    initialValue: value,
    onSelected: onChanged,
    position: PopupMenuPosition.under,
    // Ouvre le menu à droite, sous la valeur.
    offset: const Offset(1000, 0),
    itemBuilder: (_) => [for (final o in options) PopupMenuItem(value: o, child: Text(label(o)))],
    child: ListTile(
      title: Text(title),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value == null ? placeholder : label(value as T),
            style: const TextStyle(fontSize: 16, color: AppColors.secondary),
          ),
          const Icon(Icons.arrow_drop_down, color: AppColors.secondary),
        ],
      ),
    ),
  );
}

final _stepperStyle = IconButton.styleFrom(
  backgroundColor: AppColors.raised,
  foregroundColor: Colors.white,
  disabledForegroundColor: AppColors.secondary,
);

class StepperTile extends StatelessWidget {
  const StepperTile({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    this.step = 1,
    required this.onChanged,
  });

  final String title;
  final int value;
  final int min;
  final int max;
  final int step;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          style: _stepperStyle,
          tooltip: 'Moins',
          onPressed: value > min ? () => onChanged(math.max(min, value - step)) : null,
          icon: const Icon(Icons.remove),
        ),
        const SizedBox(width: 4),
        IconButton.filledTonal(
          style: _stepperStyle,
          tooltip: 'Plus',
          onPressed: value < max ? () => onChanged(math.min(max, value + step)) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    ),
  );
}

class ValueTile extends StatelessWidget {
  const ValueTile({super.key, required this.title, required this.value, this.color, this.dot});

  final String title;
  final String value;
  final Color? color;
  final Color? dot;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ListTile(
      leading: dot == null ? null : Icon(Icons.circle, size: 12, color: dot),
      minLeadingWidth: 12,
      title: Text(title),
      trailing: Text(
        value,
        style: TextStyle(
          fontSize: 16,
          color: color ?? AppColors.secondary,
          fontWeight: color == null ? FontWeight.w400 : FontWeight.w600,
        ),
      ),
    ),
  );
}

/// Bouton principal fixé en bas de l'écran.
class BottomButton extends StatelessWidget {
  const BottomButton({super.key, required this.label, required this.onPressed, this.color});

  final String label;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: color == null ? null : FilledButton.styleFrom(backgroundColor: color),
          onPressed: onPressed,
          child: Text(label),
        ),
      ),
    ),
  );
}

/// Supprime en balayant vers la gauche.
class DeletableRow extends StatelessWidget {
  const DeletableRow({super.key, required this.id, required this.onDelete, required this.child});

  final String id;
  final VoidCallback onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) => Dismissible(
    key: ValueKey(id),
    direction: DismissDirection.endToStart,
    background: Container(
      color: Theme.of(context).colorScheme.errorContainer,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 24),
      child: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.onErrorContainer),
    ),
    onDismissed: (_) => onDelete(),
    child: child,
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String text,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        ],
      ),
    ) ??
    false;
