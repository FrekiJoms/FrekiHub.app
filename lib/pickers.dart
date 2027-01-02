part of 'screens.dart';

enum _RadialPickerMode { dateOnly, timeOnly, dateAndTime }

/// Opens the borderless blurred left half-radial date selector.
Future<DateTime?> showWheelDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  final first = DateUtils.dateOnly(firstDate);
  final last = DateUtils.dateOnly(lastDate);
  final raw = DateUtils.dateOnly(initialDate);
  final clamped = raw.isBefore(first)
      ? first
      : raw.isAfter(last)
      ? last
      : raw;
  return _pushRadialPicker<DateTime>(
    context: context,
    mode: _RadialPickerMode.dateOnly,
    initial: clamped,
    first: first,
    last: last,
  );
}

/// Opens the borderless blurred right half-radial time selector.
Future<TimeOfDay?> showWheelTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
}) async {
  final value = await _pushRadialPicker<DateTime>(
    context: context,
    mode: _RadialPickerMode.timeOnly,
    initial: DateTime(2026, 1, 1, initialTime.hour, initialTime.minute),
    first: DateTime(2000),
    last: DateTime(2100),
  );
  return value == null ? null : TimeOfDay.fromDateTime(value);
}

/// Opens the combined borderless blurred half-radial date (left) and time
/// (right) selector. When saved, stamps `DateTime.now().second`.
Future<DateTime?> showRadialDateTimePicker({
  required BuildContext context,
  required DateTime initialDateTime,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  final first = DateUtils.dateOnly(firstDate);
  final last = DateUtils.dateOnly(lastDate);
  final dayOnly = DateUtils.dateOnly(initialDateTime);
  final clampedDay = dayOnly.isBefore(first)
      ? first
      : dayOnly.isAfter(last)
      ? last
      : dayOnly;
  final initial = DateTime(
    clampedDay.year,
    clampedDay.month,
    clampedDay.day,
    initialDateTime.hour,
    initialDateTime.minute,
  );
  return _pushRadialPicker<DateTime>(
    context: context,
    mode: _RadialPickerMode.dateAndTime,
    initial: initial,
    first: first,
    last: last,
  );
}

Future<T?> _pushRadialPicker<T>({
  required BuildContext context,
  required _RadialPickerMode mode,
  required DateTime initial,
  required DateTime first,
  required DateTime last,
}) {
  final reduced = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context).push<T>(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      transitionDuration: reduced
          ? Duration.zero
          : const Duration(milliseconds: 360),
      reverseTransitionDuration: reduced
          ? Duration.zero
          : const Duration(milliseconds: 260),
      pageBuilder: (routeContext, animation, secondaryAnimation) =>
          _RadialDateTimeOverlay(
            mode: mode,
            initial: initial,
            first: first,
            last: last,
            animation: animation,
          ),
      transitionsBuilder: (_, _, _, child) => child,
    ),
  );
}

class _RadialDateTimeOverlay extends StatefulWidget {
  final _RadialPickerMode mode;
  final DateTime initial;
  final DateTime first;
  final DateTime last;
  final Animation<double> animation;

  const _RadialDateTimeOverlay({
    required this.mode,
    required this.initial,
    required this.first,
    required this.last,
    required this.animation,
  });

  @override
  State<_RadialDateTimeOverlay> createState() => _RadialDateTimeOverlayState();
}

enum _ActiveDragTarget { none, month, day, year, hour, minute }

class _RadialDateTimeOverlayState extends State<_RadialDateTimeOverlay>
    with TickerProviderStateMixin {
  static const List<String> _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  // Angular steps (radians per slot).
  static const double _monthStep = 0.34;
  static const double _dayStep = 0.38;
  static const double _yearStep = 0.33;
  static const double _hourStep = 0.34;
  static const double _minuteStep = 0.34;

  // Date state.
  late int _year;
  late int _month; // 1..12
  late int _day; // 1..daysInMonth
  bool _yearMode = false;

  // Time state.
  late int _hour12; // 1..12
  late int _minute; // 0..59
  late bool _isPm;

  // Initial snapshot for dirty-state tracking.
  late final int _initYear;
  late final int _initMonth;
  late final int _initDay;
  late final int _initHour12;
  late final int _initMinute;
  late final bool _initIsPm;
  bool _confirmingDiscard = false;

  // Continuous ring positions (in index space).
  late double _monthPos; // 0..11 (wraps)
  late double _dayPos; // 0..(days-1)
  late double _yearPos; // 0..(years-1)
  late double _hourPos; // 0..11 (wraps)
  late double _minutePos; // 0..59 (wraps)

  // Controllers & compositor-driven route transitions.
  late final AnimationController _yearCtrl;
  late final AnimationController _snapCtrl;
  late final CurvedAnimation _blurAnim;
  late final CurvedAnimation _radialAnim;
  late final CurvedAnimation _topAnim;
  late final CurvedAnimation _bottomAnim;
  late final Animation<Offset> _leftSlide;
  late final Animation<Offset> _rightSlide;
  late final Animation<Offset> _topSlide;
  late final Animation<Offset> _bottomSlide;

  // Snap state.
  _ActiveDragTarget _snapTarget = _ActiveDragTarget.none;
  double _snapFrom = 0;
  double _snapTo = 0;
  VoidCallback? _afterSnap;

  // Drag tracking.
  _ActiveDragTarget _dragTarget = _ActiveDragTarget.none;
  double _lastDragAngle = 0;
  double _angularVelocity = 0;
  Duration _lastDragTime = Duration.zero;
  int _lastTickIndex = -1;
  bool _dragMoved = false;
  Offset _pointerDownPos = Offset.zero;

  bool get _hasDate => widget.mode != _RadialPickerMode.timeOnly;
  bool get _hasTime => widget.mode != _RadialPickerMode.dateOnly;
  bool get _isDual => widget.mode == _RadialPickerMode.dateAndTime;

  bool get _hasChanges {
    final dateChanged =
        _hasDate &&
        (_year != _initYear || _month != _initMonth || _day != _initDay);
    final timeChanged =
        _hasTime &&
        (_hour12 != _initHour12 ||
            _minute != _initMinute ||
            _isPm != _initIsPm);
    return dateChanged || timeChanged;
  }

  int get _yearCount => math.max(1, widget.last.year - widget.first.year + 1);

  bool get _reducedMotion => MediaQuery.disableAnimationsOf(context);

  bool get _canJumpToNow {
    if (!_hasDate) return true;
    final today = DateUtils.dateOnly(DateTime.now());
    return !today.isBefore(widget.first) && !today.isAfter(widget.last);
  }

  String get _headerLabel => switch (widget.mode) {
    _RadialPickerMode.dateOnly => 'Select date',
    _RadialPickerMode.timeOnly => 'Select time',
    _RadialPickerMode.dateAndTime => 'Select date & time',
  };

  String get _jumpTooltip => switch (widget.mode) {
    _RadialPickerMode.dateOnly => 'Jump to today',
    _RadialPickerMode.timeOnly => 'Jump to current time',
    _RadialPickerMode.dateAndTime => 'Jump to now',
  };

  int get _hour24 {
    if (_isPm) {
      return _hour12 == 12 ? 12 : _hour12 + 12;
    }
    return _hour12 == 12 ? 0 : _hour12;
  }

  String get _liveReadout {
    final dt = DateTime(_year, _month, _day, _hour24, _minute);
    return switch (widget.mode) {
      _RadialPickerMode.dateOnly => DateFormat('EEE, d MMM yyyy').format(dt),
      _RadialPickerMode.timeOnly => DateFormat('h:mm a').format(dt),
      _RadialPickerMode.dateAndTime =>
        '${DateFormat('d MMM yyyy').format(dt)}  ·  ${DateFormat('h:mm a').format(dt)}',
    };
  }

  int _daysInMonth(int year, int month) =>
      DateUtils.getDaysInMonth(year, month);

  int _minMonthForYear(int year) =>
      year == widget.first.year ? widget.first.month : 1;

  int _maxMonthForYear(int year) =>
      year == widget.last.year ? widget.last.month : 12;

  int _minDayFor(int year, int month) =>
      (year == widget.first.year && month == widget.first.month)
      ? widget.first.day
      : 1;

  int _maxDayFor(int year, int month) {
    final dim = _daysInMonth(year, month);
    if (year == widget.last.year && month == widget.last.month) {
      return math.min(dim, widget.last.day);
    }
    return dim;
  }

  double _wrapMod(double value, int count) {
    final mod = value % count;
    return mod < 0 ? mod + count : mod;
  }

  int _wrapIndex(int value, int count) {
    final mod = value % count;
    return mod < 0 ? mod + count : mod;
  }

  double _shortestWrappedDelta(double from, double to, int count) {
    var diff = (to - from) % count;
    if (diff > count / 2) diff -= count;
    if (diff < -count / 2) diff += count;
    return diff;
  }

  @override
  void initState() {
    super.initState();
    _year = widget.initial.year.clamp(widget.first.year, widget.last.year);
    _month = widget.initial.month.clamp(
      _minMonthForYear(_year),
      _maxMonthForYear(_year),
    );
    _day = widget.initial.day.clamp(
      _minDayFor(_year, _month),
      _maxDayFor(_year, _month),
    );

    final h24 = widget.initial.hour;
    _isPm = h24 >= 12;
    final mod12 = h24 % 12;
    _hour12 = mod12 == 0 ? 12 : mod12;
    _minute = widget.initial.minute.clamp(0, 59);

    _initYear = _year;
    _initMonth = _month;
    _initDay = _day;
    _initHour12 = _hour12;
    _initMinute = _minute;
    _initIsPm = _isPm;

    _monthPos = (_month - 1).toDouble();
    _dayPos = (_day - 1).toDouble();
    _yearPos = (_year - widget.first.year).toDouble();
    _hourPos = (_hour12 - 1).toDouble();
    _minutePos = _minute.toDouble();

    _yearCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _snapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(_onSnapTick);
    _blurAnim = CurvedAnimation(
      parent: widget.animation,
      curve: Curves.easeInOutSine,
    );
    _radialAnim = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.06, 1.0, curve: Curves.easeOutCubic),
      reverseCurve: Curves.easeInCubic,
    );
    _topAnim = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.05, 0.92, curve: Curves.easeInOutCubic),
      reverseCurve: Curves.easeInCubic,
    );
    _bottomAnim = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.08, 1.0, curve: Curves.easeInOutCubic),
      reverseCurve: Curves.easeInCubic,
    );
    _leftSlide = Tween<Offset>(
      begin: const Offset(-1.0, 0),
      end: Offset.zero,
    ).animate(_radialAnim);
    _rightSlide = Tween<Offset>(
      begin: const Offset(1.0, 0),
      end: Offset.zero,
    ).animate(_radialAnim);
    _topSlide = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(_topAnim);
    _bottomSlide = Tween<Offset>(
      begin: const Offset(0, 0.45),
      end: Offset.zero,
    ).animate(_bottomAnim);
  }

  @override
  void dispose() {
    _snapCtrl.stop();
    _yearCtrl.stop();
    _bottomAnim.dispose();
    _topAnim.dispose();
    _radialAnim.dispose();
    _blurAnim.dispose();
    _snapCtrl.dispose();
    _yearCtrl.dispose();
    super.dispose();
  }

  void _onSnapTick() {
    final t = Curves.easeOutCubic.transform(_snapCtrl.value);
    final pos = _snapFrom + (_snapTo - _snapFrom) * t;
    setState(() {
      switch (_snapTarget) {
        case _ActiveDragTarget.month:
          _monthPos = _wrapMod(pos, 12);
          _syncMonthFromPos();
        case _ActiveDragTarget.day:
          _dayPos = pos;
          _syncDayFromPos();
        case _ActiveDragTarget.year:
          _yearPos = pos;
          _syncYearFromPos();
        case _ActiveDragTarget.hour:
          _hourPos = _wrapMod(pos, 12);
          _syncHourFromPos();
        case _ActiveDragTarget.minute:
          _minutePos = _wrapMod(pos, 60);
          _syncMinuteFromPos();
        case _ActiveDragTarget.none:
          break;
      }
    });
  }

  void _clampDateFields() {
    _year = _year.clamp(widget.first.year, widget.last.year);
    _month = _month.clamp(_minMonthForYear(_year), _maxMonthForYear(_year));
    _day = _day.clamp(_minDayFor(_year, _month), _maxDayFor(_year, _month));
  }

  void _syncMonthFromPos() {
    final rawMonth = _wrapIndex(_monthPos.round(), 12) + 1;
    final clamped = rawMonth.clamp(
      _minMonthForYear(_year),
      _maxMonthForYear(_year),
    );
    if (clamped != _month) {
      _month = clamped;
      final minD = _minDayFor(_year, _month);
      final maxD = _maxDayFor(_year, _month);
      final newDay = _day.clamp(minD, maxD);
      if (newDay != _day) {
        _day = newDay;
        _dayPos = (_day - 1).toDouble();
      }
    }
  }

  void _syncDayFromPos() {
    final minD = _minDayFor(_year, _month);
    final maxD = _maxDayFor(_year, _month);
    final d = (_dayPos.round() + 1).clamp(minD, maxD);
    _day = d;
  }

  void _syncYearFromPos() {
    final idx = _yearPos.round().clamp(0, _yearCount - 1);
    _year = widget.first.year + idx;
  }

  void _syncHourFromPos() {
    _hour12 = _wrapIndex(_hourPos.round(), 12) + 1;
  }

  void _syncMinuteFromPos() {
    _minute = _wrapIndex(_minutePos.round(), 60);
  }

  void _setYearCommitted(int targetYear) {
    final clampedYear = targetYear.clamp(widget.first.year, widget.last.year);
    setState(() {
      _year = clampedYear;
      _clampDateFields();
      _yearPos = (_year - widget.first.year).toDouble();
      _monthPos = (_month - 1).toDouble();
      _dayPos = (_day - 1).toDouble();
    });
  }

  void _toggleYearMode([bool? open]) {
    final next = open ?? !_yearMode;
    if (next == _yearMode) return;
    _snapCtrl.stop();
    ActionFeedback.tap();
    if (next) {
      _yearPos = (_year - widget.first.year).toDouble();
      setState(() => _yearMode = true);
      if (_reducedMotion) {
        _yearCtrl.value = 1;
      } else {
        _yearCtrl.forward();
      }
    } else {
      _commitCenteredYearAndClose();
    }
  }

  void _commitCenteredYearAndClose() {
    final centered = (widget.first.year + _yearPos.round()).clamp(
      widget.first.year,
      widget.last.year,
    );
    _setYearCommitted(centered);
    if (_reducedMotion) {
      _yearCtrl.value = 0;
      if (mounted) setState(() => _yearMode = false);
      return;
    }
    _yearCtrl.reverse().whenComplete(() {
      if (mounted) setState(() => _yearMode = false);
    });
  }

  void _toggleAmPm() {
    ActionFeedback.tap();
    setState(() => _isPm = !_isPm);
  }

  void _stepMonth(int delta) {
    final minM = _minMonthForYear(_year);
    final maxM = _maxMonthForYear(_year);
    int next = _month + delta;
    if (_year == widget.first.year || _year == widget.last.year) {
      next = next.clamp(minM, maxM);
    } else {
      next = _wrapIndex(next - 1, 12) + 1;
    }
    if (next == _month) return;
    ActionFeedback.tap();
    setState(() {
      _month = next;
      _monthPos = (_month - 1).toDouble();
      _clampDateFields();
      _dayPos = (_day - 1).toDouble();
    });
  }

  void _stepDay(int delta) {
    final minD = _minDayFor(_year, _month);
    final maxD = _maxDayFor(_year, _month);
    final next = (_day + delta).clamp(minD, maxD);
    if (next == _day) return;
    ActionFeedback.tap();
    setState(() {
      _day = next;
      _dayPos = (_day - 1).toDouble();
    });
  }

  void _stepYear(int delta) {
    final next = (_year + delta).clamp(widget.first.year, widget.last.year);
    if (next == _year) return;
    ActionFeedback.tap();
    _setYearCommitted(next);
  }

  void _stepHour(int delta) {
    final next = _wrapIndex(_hour12 - 1 + delta, 12) + 1;
    ActionFeedback.tap();
    setState(() {
      _hour12 = next;
      _hourPos = (_hour12 - 1).toDouble();
    });
  }

  void _stepMinute(int delta) {
    final next = _wrapIndex(_minute + delta, 60);
    ActionFeedback.tap();
    setState(() {
      _minute = next;
      _minutePos = _minute.toDouble();
    });
  }

  void _jumpToNow() {
    final now = DateTime.now();
    ActionFeedback.tap();
    _snapCtrl.stop();
    setState(() {
      if (_hasDate) {
        final today = DateUtils.dateOnly(now);
        final clamped = today.isBefore(widget.first)
            ? widget.first
            : today.isAfter(widget.last)
            ? widget.last
            : today;
        _year = clamped.year;
        _month = clamped.month;
        _day = clamped.day;
        _yearPos = (_year - widget.first.year).toDouble();
        _monthPos = (_month - 1).toDouble();
        _dayPos = (_day - 1).toDouble();
        if (_yearMode) {
          _yearMode = false;
          _yearCtrl.value = 0;
        }
      }
      if (_hasTime) {
        _isPm = now.hour >= 12;
        final mod12 = now.hour % 12;
        _hour12 = mod12 == 0 ? 12 : mod12;
        _minute = now.minute;
        _hourPos = (_hour12 - 1).toDouble();
        _minutePos = _minute.toDouble();
      }
    });
  }

  void _save() {
    if (_yearMode) {
      final centered = (widget.first.year + _yearPos.round()).clamp(
        widget.first.year,
        widget.last.year,
      );
      _year = centered;
      _clampDateFields();
    }
    if (!_hasChanges) {
      ActionFeedback.tap();
      toast(context, 'No changes are made yet', icon: LucideIcons.info);
      return;
    }
    final nowSec = DateTime.now().second;
    final result = switch (widget.mode) {
      _RadialPickerMode.dateOnly => DateTime(_year, _month, _day),
      _RadialPickerMode.timeOnly => DateTime(2026, 1, 1, _hour24, _minute),
      _RadialPickerMode.dateAndTime => DateTime(
        _year,
        _month,
        _day,
        _hour24,
        _minute,
        nowSec,
      ),
    };
    Navigator.of(context).pop(result);
  }

  Future<void> _requestCancel() async {
    if (!_hasChanges) {
      Navigator.of(context).pop(null);
      return;
    }
    if (_confirmingDiscard) return;
    _confirmingDiscard = true;
    try {
      final discard = await confirm(
        context,
        'Discard changes?',
        'Are you sure you want to discard changes?',
        action: 'Discard',
        destructive: true,
      );
      if (discard && mounted) {
        Navigator.of(context).pop(null);
      }
    } finally {
      _confirmingDiscard = false;
    }
  }

  void _animateSnap(
    _ActiveDragTarget target,
    double from,
    double to, {
    VoidCallback? onComplete,
  }) {
    _snapCtrl.stop();
    if (_reducedMotion || (to - from).abs() < 0.001) {
      setState(() {
        switch (target) {
          case _ActiveDragTarget.month:
            _monthPos = _wrapMod(to, 12);
            _syncMonthFromPos();
          case _ActiveDragTarget.day:
            _dayPos = to;
            _syncDayFromPos();
          case _ActiveDragTarget.year:
            _yearPos = to;
            _syncYearFromPos();
          case _ActiveDragTarget.hour:
            _hourPos = _wrapMod(to, 12);
            _syncHourFromPos();
          case _ActiveDragTarget.minute:
            _minutePos = _wrapMod(to, 60);
            _syncMinuteFromPos();
          case _ActiveDragTarget.none:
            break;
        }
      });
      onComplete?.call();
      return;
    }
    _snapTarget = target;
    _snapFrom = from;
    _snapTo = to;
    _afterSnap = onComplete;
    _snapCtrl.duration = Duration(
      milliseconds: (190 + (to - from).abs() * 28).round().clamp(190, 360),
    );
    _snapCtrl.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      final cb = _afterSnap;
      _afterSnap = null;
      _snapTarget = _ActiveDragTarget.none;
      cb?.call();
    });
  }

  _RadialGeometry _geometry(Size size, EdgeInsets padding) {
    final double cy = (size.height * 0.60)
        .clamp(
          padding.top + 180.0,
          math.max(padding.top + 180.0, size.height - padding.bottom - 148.0),
        )
        .toDouble();
    final double radius = _isDual
        ? math.min(size.width * 0.42, size.height * 0.22).clamp(118.0, 156.0)
        : math.min(size.width * 0.52, size.height * 0.25).clamp(138.0, 180.0);
    return _RadialGeometry(
      size: size,
      cy: cy,
      radius: radius,
      rOuter: radius * 0.86,
      rInner: radius * 0.54,
      rYear: radius * 0.72,
      hubMaxRadius: radius * 0.37,
    );
  }

  _ActiveDragTarget _hitTestRing(Offset pos, _RadialGeometry g) {
    if (_hasDate) {
      final dx = pos.dx;
      final dy = pos.dy - g.cy;
      final r = math.sqrt(dx * dx + dy * dy);
      if (dx >= -12 && r <= g.radius * 1.12) {
        if (_yearMode) {
          if (r >= g.radius * 0.34 && r <= g.radius * 1.08) {
            return _ActiveDragTarget.year;
          }
          return _ActiveDragTarget.none;
        }
        if (r > g.hubMaxRadius && r <= g.radius * 0.70) {
          return _ActiveDragTarget.day;
        }
        if (r > g.radius * 0.70 && r <= g.radius * 1.12) {
          return _ActiveDragTarget.month;
        }
      }
    }
    if (_hasTime) {
      final dx = g.size.width - pos.dx;
      final dy = pos.dy - g.cy;
      final r = math.sqrt(dx * dx + dy * dy);
      if (dx >= -12 && r <= g.radius * 1.12) {
        if (r > g.hubMaxRadius && r <= g.radius * 0.70) {
          return _ActiveDragTarget.minute;
        }
        if (r > g.radius * 0.70 && r <= g.radius * 1.12) {
          return _ActiveDragTarget.hour;
        }
      }
    }
    return _ActiveDragTarget.none;
  }

  double _angleForTarget(
    _ActiveDragTarget target,
    Offset pos,
    _RadialGeometry g,
  ) {
    final dy = pos.dy - g.cy;
    if (target == _ActiveDragTarget.hour ||
        target == _ActiveDragTarget.minute) {
      return math.atan2(dy, math.max(0.0, g.size.width - pos.dx));
    }
    return math.atan2(dy, math.max(0.0, pos.dx));
  }

  double _stepForTarget(_ActiveDragTarget target) => switch (target) {
    _ActiveDragTarget.month => _monthStep,
    _ActiveDragTarget.day => _dayStep,
    _ActiveDragTarget.year => _yearStep,
    _ActiveDragTarget.hour => _hourStep,
    _ActiveDragTarget.minute => _minuteStep,
    _ActiveDragTarget.none => 0.35,
  };

  void _handlePointerDown(PointerDownEvent e, _RadialGeometry g) {
    _pointerDownPos = e.localPosition;
    _dragMoved = false;
    _angularVelocity = 0;
    _lastDragTime = e.timeStamp;
    final target = _hitTestRing(e.localPosition, g);
    _dragTarget = target;
    if (target != _ActiveDragTarget.none) {
      _snapCtrl.stop();
      _lastDragAngle = _angleForTarget(target, e.localPosition, g);
      _lastTickIndex = switch (target) {
        _ActiveDragTarget.month => _monthPos.round(),
        _ActiveDragTarget.day => _dayPos.round(),
        _ActiveDragTarget.year => _yearPos.round(),
        _ActiveDragTarget.hour => _hourPos.round(),
        _ActiveDragTarget.minute => _minutePos.round(),
        _ActiveDragTarget.none => -1,
      };
    }
  }

  void _handlePointerMove(PointerMoveEvent e, _RadialGeometry g) {
    if (_dragTarget == _ActiveDragTarget.none) return;
    if (!_dragMoved && (e.localPosition - _pointerDownPos).distance > 5) {
      _dragMoved = true;
    }
    final angle = _angleForTarget(_dragTarget, e.localPosition, g);
    final dTheta = angle - _lastDragAngle;
    _lastDragAngle = angle;
    final dtMicros = (e.timeStamp - _lastDragTime).inMicroseconds;
    _lastDragTime = e.timeStamp;
    if (dtMicros > 0 && dTheta.abs() < 0.8) {
      final dt = dtMicros / 1e6;
      final instVel = dTheta / dt;
      _angularVelocity = _angularVelocity * 0.6 + instVel * 0.4;
    }
    final step = _stepForTarget(_dragTarget);
    final deltaSlots = -dTheta / step;

    setState(() {
      switch (_dragTarget) {
        case _ActiveDragTarget.month:
          _monthPos = _wrapMod(_monthPos + deltaSlots, 12);
          _syncMonthFromPos();
          final tick = _monthPos.round();
          if (tick != _lastTickIndex) {
            _lastTickIndex = tick;
            ActionFeedback.tap();
          }
        case _ActiveDragTarget.day:
          final minIdx = (_minDayFor(_year, _month) - 1).toDouble();
          final maxIdx = (_maxDayFor(_year, _month) - 1).toDouble();
          _dayPos = (_dayPos + deltaSlots).clamp(minIdx - 0.35, maxIdx + 0.35);
          _syncDayFromPos();
          final tick = _dayPos.round();
          if (tick != _lastTickIndex) {
            _lastTickIndex = tick;
            ActionFeedback.tap();
          }
        case _ActiveDragTarget.year:
          final maxIdx = (_yearCount - 1).toDouble();
          _yearPos = (_yearPos + deltaSlots).clamp(-0.35, maxIdx + 0.35);
          _syncYearFromPos();
          final tick = _yearPos.round();
          if (tick != _lastTickIndex) {
            _lastTickIndex = tick;
            ActionFeedback.tap();
          }
        case _ActiveDragTarget.hour:
          _hourPos = _wrapMod(_hourPos + deltaSlots, 12);
          _syncHourFromPos();
          final tick = _hourPos.round();
          if (tick != _lastTickIndex) {
            _lastTickIndex = tick;
            ActionFeedback.tap();
          }
        case _ActiveDragTarget.minute:
          _minutePos = _wrapMod(_minutePos + deltaSlots, 60);
          _syncMinuteFromPos();
          final tick = _minutePos.round();
          if (tick != _lastTickIndex) {
            _lastTickIndex = tick;
            ActionFeedback.tap();
          }
        case _ActiveDragTarget.none:
          break;
      }
    });
  }

  void _handlePointerUp(PointerUpEvent e, _RadialGeometry g) {
    final target = _dragTarget;
    final moved = _dragMoved;
    _dragTarget = _ActiveDragTarget.none;
    if (target == _ActiveDragTarget.none) {
      if (!moved && _isOutsideControls(e.localPosition, g)) {
        if (_yearMode) {
          _toggleYearMode(false);
        } else {
          unawaited(_requestCancel());
        }
      }
      return;
    }

    final step = _stepForTarget(target);
    if (!moved) {
      // Tap an item directly along the arc to jump straight to it.
      final tappedAngle = _angleForTarget(target, e.localPosition, g);
      final deltaSlots = (tappedAngle / step).round();
      if (deltaSlots == 0) {
        if (target == _ActiveDragTarget.year) {
          _toggleYearMode(false);
        }
        return;
      }
      switch (target) {
        case _ActiveDragTarget.month:
          final minM = _minMonthForYear(_year) - 1;
          final maxM = _maxMonthForYear(_year) - 1;
          final raw = _monthPos.round() + deltaSlots;
          final next = (_year == widget.first.year || _year == widget.last.year)
              ? raw.clamp(minM, maxM).toDouble()
              : (_monthPos.round() + deltaSlots).toDouble();
          ActionFeedback.tap();
          _animateSnap(_ActiveDragTarget.month, _monthPos, next);
        case _ActiveDragTarget.day:
          final minIdx = _minDayFor(_year, _month) - 1;
          final maxIdx = _maxDayFor(_year, _month) - 1;
          final next = (_dayPos.round() + deltaSlots)
              .clamp(minIdx, maxIdx)
              .toDouble();
          ActionFeedback.tap();
          _animateSnap(_ActiveDragTarget.day, _dayPos, next);
        case _ActiveDragTarget.year:
          final next = (_yearPos.round() + deltaSlots)
              .clamp(0, _yearCount - 1)
              .toDouble();
          ActionFeedback.tap();
          _animateSnap(
            _ActiveDragTarget.year,
            _yearPos,
            next,
            onComplete: () => _toggleYearMode(false),
          );
        case _ActiveDragTarget.hour:
          ActionFeedback.tap();
          _animateSnap(
            _ActiveDragTarget.hour,
            _hourPos,
            _hourPos.round() + deltaSlots.toDouble(),
          );
        case _ActiveDragTarget.minute:
          ActionFeedback.tap();
          _animateSnap(
            _ActiveDragTarget.minute,
            _minutePos,
            _minutePos.round() + deltaSlots.toDouble(),
          );
        case _ActiveDragTarget.none:
          break;
      }
      return;
    }

    // Gentle tangential fling projection + snap to nearest valid slot.
    final flingSlots = (-_angularVelocity / step * 0.16).clamp(-4.0, 4.0);
    switch (target) {
      case _ActiveDragTarget.month:
        var desired = (_monthPos + flingSlots).round();
        if (_year == widget.first.year || _year == widget.last.year) {
          final minM = _minMonthForYear(_year) - 1;
          final maxM = _maxMonthForYear(_year) - 1;
          desired = desired.clamp(minM, maxM);
          _animateSnap(_ActiveDragTarget.month, _monthPos, desired.toDouble());
        } else {
          final delta = _shortestWrappedDelta(
            _monthPos,
            _wrapMod(desired.toDouble(), 12),
            12,
          );
          _animateSnap(_ActiveDragTarget.month, _monthPos, _monthPos + delta);
        }
      case _ActiveDragTarget.day:
        final minIdx = _minDayFor(_year, _month) - 1;
        final maxIdx = _maxDayFor(_year, _month) - 1;
        final desired = (_dayPos + flingSlots).round().clamp(minIdx, maxIdx);
        _animateSnap(_ActiveDragTarget.day, _dayPos, desired.toDouble());
      case _ActiveDragTarget.year:
        final desired = (_yearPos + flingSlots).round().clamp(
          0,
          _yearCount - 1,
        );
        _animateSnap(_ActiveDragTarget.year, _yearPos, desired.toDouble());
      case _ActiveDragTarget.hour:
        final desired = (_hourPos + flingSlots).round();
        final delta = _shortestWrappedDelta(
          _hourPos,
          _wrapMod(desired.toDouble(), 12),
          12,
        );
        _animateSnap(_ActiveDragTarget.hour, _hourPos, _hourPos + delta);
      case _ActiveDragTarget.minute:
        final desired = (_minutePos + flingSlots).round();
        final delta = _shortestWrappedDelta(
          _minutePos,
          _wrapMod(desired.toDouble(), 60),
          60,
        );
        _animateSnap(_ActiveDragTarget.minute, _minutePos, _minutePos + delta);
      case _ActiveDragTarget.none:
        break;
    }
  }

  bool _isOutsideControls(Offset pos, _RadialGeometry g) {
    // Only dismiss on taps inside the middle open band, away from the radials,
    // top readout, and bottom Save/Cancel area.
    if (pos.dy < g.cy - g.radius * 1.15 || pos.dy > g.cy + g.radius * 1.15) {
      return false;
    }
    if (_hasDate &&
        math.sqrt(pos.dx * pos.dx + (pos.dy - g.cy) * (pos.dy - g.cy)) <=
            g.radius * 1.15) {
      return false;
    }
    if (_hasTime &&
        math.sqrt(
              (g.size.width - pos.dx) * (g.size.width - pos.dx) +
                  (pos.dy - g.cy) * (pos.dy - g.cy),
            ) <=
            g.radius * 1.15) {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final padding = media.padding;

    final scrimColor = dark
        ? colors.surface.withValues(alpha: 0.54)
        : colors.surface.withValues(alpha: 0.60);

    final hasChanges = _hasChanges;
    final animDuration = _reducedMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return PopScope(
      canPop: !_yearMode && !hasChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_yearMode) {
          _toggleYearMode(false);
        } else if (hasChanges) {
          unawaited(_requestCancel());
        }
      },
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            final g = _geometry(size, padding);
            final sideWidth = g.radius * 1.20;
            final sideHeight = g.radius * 2.30;
            final sideTop = g.cy - g.radius * 1.15;
            final localCy = g.radius * 1.15;
            final topOffset = math.max(padding.top + 16.0, size.height * 0.19);

            return Stack(
              fit: StackFit.expand,
              children: [
                // Constant-sigma Gaussian blur backdrop; fade only opacity so
                // the GPU never rebuilds the blur kernel per frame.
                IgnorePointer(
                  child: FadeTransition(
                    opacity: _blurAnim,
                    child: RepaintBoundary(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: ColoredBox(color: scrimColor),
                      ),
                    ),
                  ),
                ),

                // Full-screen translucent pointer handler for ring dragging
                // and open-backdrop tap dismissal.
                Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => _handlePointerDown(e, g),
                  onPointerMove: (e) => _handlePointerMove(e, g),
                  onPointerUp: (e) => _handlePointerUp(e, g),
                  onPointerCancel: (_) {
                    _dragTarget = _ActiveDragTarget.none;
                  },
                  child: const SizedBox.expand(),
                ),

                // Isolated Left Date half-radial (slides in from far left).
                if (_hasDate)
                  Positioned(
                    left: 0,
                    top: sideTop,
                    width: sideWidth,
                    height: sideHeight,
                    child: SlideTransition(
                      position: _leftSlide,
                      child: FadeTransition(
                        opacity: _radialAnim,
                        child: RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: _yearCtrl,
                            builder: (context, _) {
                              final yearT = Curves.easeOutCubic.transform(
                                _yearCtrl.value.clamp(0.0, 1.0),
                              );
                              return Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: CustomPaint(
                                        painter: _DateRadialPainter(
                                          geometry: g,
                                          localCy: localCy,
                                          dark: dark,
                                          colors: colors,
                                          monthNames: _monthNames,
                                          monthPos: _monthPos,
                                          dayPos: _dayPos,
                                          minDay: _minDayFor(_year, _month),
                                          maxDay: _maxDayFor(_year, _month),
                                          minMonth: _minMonthForYear(_year),
                                          maxMonth: _maxMonthForYear(_year),
                                          yearPos: _yearPos,
                                          firstYear: widget.first.year,
                                          lastYear: widget.last.year,
                                          yearT: yearT,
                                          monthStep: _monthStep,
                                          dayStep: _dayStep,
                                          yearStep: _yearStep,
                                          lockYearBounds:
                                              _year == widget.first.year ||
                                              _year == widget.last.year,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 0,
                                    top: localCy - 28,
                                    width: g.hubMaxRadius + 8,
                                    height: 56,
                                    child: IgnorePointer(
                                      ignoring: _yearMode && yearT > 0.5,
                                      child: Opacity(
                                        opacity: (1.0 - yearT).clamp(0.0, 1.0),
                                        child: Transform.scale(
                                          scale: 1.0 - yearT * 0.14,
                                          child: Semantics(
                                            button: true,
                                            label: 'Year',
                                            value: '$_year',
                                            hint: 'Tap to pick year',
                                            child: GestureDetector(
                                              key: const ValueKey(
                                                'radial-year-hub',
                                              ),
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () =>
                                                  _toggleYearMode(true),
                                              child: Align(
                                                alignment: Alignment.centerLeft,
                                                child: Padding(
                                                  padding: EdgeInsets.only(
                                                    left: _isDual ? 10 : 16,
                                                  ),
                                                  child: Text(
                                                    '$_year',
                                                    maxLines: 1,
                                                    style: TextStyle(
                                                      fontFamily: 'Geist Mono',
                                                      fontSize: _isDual
                                                          ? 15
                                                          : 17,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: colors.primary,
                                                      fontFeatures: const [
                                                        FontFeature.tabularFigures(),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),

                // Isolated Right Time half-radial (slides in from far right).
                if (_hasTime)
                  Positioned(
                    right: 0,
                    top: sideTop,
                    width: sideWidth,
                    height: sideHeight,
                    child: SlideTransition(
                      position: _rightSlide,
                      child: FadeTransition(
                        opacity: _radialAnim,
                        child: RepaintBoundary(
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: CustomPaint(
                                    painter: _TimeRadialPainter(
                                      geometry: g,
                                      localCy: localCy,
                                      localWidth: sideWidth,
                                      dark: dark,
                                      colors: colors,
                                      hourPos: _hourPos,
                                      minutePos: _minutePos,
                                      isPm: _isPm,
                                      hourStep: _hourStep,
                                      minuteStep: _minuteStep,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 0,
                                top: localCy - 28,
                                width: g.hubMaxRadius + 8,
                                height: 56,
                                child: Semantics(
                                  button: true,
                                  label: 'Period',
                                  value: _isPm ? 'PM' : 'AM',
                                  hint: 'Tap to switch between AM and PM',
                                  child: GestureDetector(
                                    key: const ValueKey('radial-ampm-hub'),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _toggleAmPm,
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          right: _isDual ? 12 : 20,
                                        ),
                                        child: _AmPmSoftSwitch(
                                          isPm: _isPm,
                                          reducedMotion: _reducedMotion,
                                          fontSize: _isDual ? 15 : 17,
                                          colors: colors,
                                          dark: dark,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // Semantic proxies for accessible ring stepping and testing.
                ..._buildRingSemantics(g),

                // Top Date/Time readout + Jump-to-now icon (~20% from top).
                Positioned(
                  left: 16,
                  right: 16,
                  top: topOffset,
                  child: SlideTransition(
                    position: _topSlide,
                    child: FadeTransition(
                      opacity: _topAnim,
                      child: RepaintBoundary(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _headerLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                                letterSpacing: 0.9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _liveReadout,
                                maxLines: 1,
                                style: TextStyle(
                                  fontFamily: 'Geist Mono',
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: colors.onSurface,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            if (_canJumpToNow) ...[
                              const SizedBox(height: 6),
                              IconButton(
                                tooltip: _jumpTooltip,
                                onPressed: _jumpToNow,
                                style: IconButton.styleFrom(
                                  foregroundColor: colors.onSurfaceVariant,
                                  minimumSize: const Size(44, 44),
                                ),
                                icon: SvgPicture.asset(
                                  'assets/icons/rotate-ccw.svg',
                                  width: 18,
                                  height: 18,
                                  colorFilter: ColorFilter.mode(
                                    colors.primary,
                                    BlendMode.srcIn,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Bottom-center Save pill + borderless Cancel.
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: padding.bottom + 18,
                  child: SlideTransition(
                    position: _bottomSlide,
                    child: FadeTransition(
                      opacity: _bottomAnim,
                      child: RepaintBoundary(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FilledButton(
                              key: const ValueKey('radial-picker-save'),
                              onPressed: _save,
                              style: FilledButton.styleFrom(
                                shape: const StadiumBorder(),
                                minimumSize: const Size(124, 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 28,
                                  vertical: 11,
                                ),
                                elevation: 0,
                                backgroundColor: hasChanges
                                    ? colors.primary
                                    : colors.surfaceContainerHighest,
                                foregroundColor: hasChanges
                                    ? colors.onPrimary
                                    : colors.onSurfaceVariant.withValues(
                                        alpha: 0.65,
                                      ),
                                textStyle: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              child: const Text('Save'),
                            ),
                            const SizedBox(height: 6),
                            TextButton(
                              key: const ValueKey('radial-picker-cancel'),
                              onPressed: _requestCancel,
                              style: TextButton.styleFrom(
                                foregroundColor: colors.onSurfaceVariant,
                                minimumSize: const Size(92, 40),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 10,
                                ),
                                backgroundColor: Colors.transparent,
                                side: BorderSide.none,
                                elevation: 0,
                                textStyle: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Persistent top pill while unsaved edits exist.
                Positioned(
                  top: padding.top + 16,
                  left: padding.left + 16,
                  right: padding.right + 16,
                  child: IgnorePointer(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: AnimatedSwitcher(
                        duration: animDuration,
                        switchInCurve: Motion.curve,
                        switchOutCurve: Motion.curve,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, -0.35),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: hasChanges
                            ? Surface(
                                key: const ValueKey('radial-unsaved-toast'),
                                floating: true,
                                borderRadius: BorderRadius.circular(
                                  Design.styleOf(context).controlRadius + 4,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LucideIcons.circleAlert,
                                      size: 18,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    const Flexible(
                                      child: Text(
                                        'Changes not saved',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(
                                key: ValueKey('radial-unsaved-empty'),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildRingSemantics(_RadialGeometry g) {
    final items = <Widget>[];
    if (_hasDate && !_yearMode) {
      final minD = _minDayFor(_year, _month);
      final maxD = _maxDayFor(_year, _month);
      items.add(
        Positioned(
          left: g.rOuter - 18,
          top: g.cy - 22,
          width: 36,
          height: 44,
          child: Semantics(
            key: const ValueKey('radial-month-ring'),
            container: true,
            label: 'Month',
            value: _monthNames[_month - 1],
            increasedValue: _monthNames[_wrapIndex(_month, 12)],
            decreasedValue: _monthNames[_wrapIndex(_month - 2, 12)],
            onIncrease: () => _stepMonth(1),
            onDecrease: () => _stepMonth(-1),
            child: const SizedBox.expand(),
          ),
        ),
      );
      items.add(
        Positioned(
          left: g.rInner - 18,
          top: g.cy - 22,
          width: 36,
          height: 44,
          child: Semantics(
            key: const ValueKey('radial-day-ring'),
            container: true,
            label: 'Day',
            value: '$_day',
            increasedValue: '${(_day + 1).clamp(minD, maxD)}',
            decreasedValue: '${(_day - 1).clamp(minD, maxD)}',
            onIncrease: () => _stepDay(1),
            onDecrease: () => _stepDay(-1),
            child: const SizedBox.expand(),
          ),
        ),
      );
    }
    if (_hasDate && _yearMode) {
      items.add(
        Positioned(
          left: g.rYear - 24,
          top: g.cy - 24,
          width: 48,
          height: 48,
          child: Semantics(
            key: const ValueKey('radial-year-ring'),
            container: true,
            label: 'Year wheel',
            value: '$_year',
            increasedValue:
                '${(_year + 1).clamp(widget.first.year, widget.last.year)}',
            decreasedValue:
                '${(_year - 1).clamp(widget.first.year, widget.last.year)}',
            onIncrease: () => _stepYear(1),
            onDecrease: () => _stepYear(-1),
            child: const SizedBox.expand(),
          ),
        ),
      );
    }
    if (_hasTime) {
      items.add(
        Positioned(
          right: g.rOuter - 18,
          top: g.cy - 22,
          width: 36,
          height: 44,
          child: Semantics(
            key: const ValueKey('radial-hour-ring'),
            container: true,
            label: 'Hour',
            value: '$_hour12',
            increasedValue: '${_wrapIndex(_hour12, 12) + 1}',
            decreasedValue: '${_wrapIndex(_hour12 - 2, 12) + 1}',
            onIncrease: () => _stepHour(1),
            onDecrease: () => _stepHour(-1),
            child: const SizedBox.expand(),
          ),
        ),
      );
      items.add(
        Positioned(
          right: g.rInner - 18,
          top: g.cy - 22,
          width: 36,
          height: 44,
          child: Semantics(
            key: const ValueKey('radial-minute-ring'),
            container: true,
            label: 'Minute',
            value: _minute.toString().padLeft(2, '0'),
            increasedValue: _wrapIndex(
              _minute + 1,
              60,
            ).toString().padLeft(2, '0'),
            decreasedValue: _wrapIndex(
              _minute - 1,
              60,
            ).toString().padLeft(2, '0'),
            onIncrease: () => _stepMinute(1),
            onDecrease: () => _stepMinute(-1),
            child: const SizedBox.expand(),
          ),
        ),
      );
    }
    return items;
  }
}

class _AmPmSoftSwitch extends StatelessWidget {
  final bool isPm;
  final bool reducedMotion;
  final double fontSize;
  final ColorScheme colors;
  final bool dark;

  const _AmPmSoftSwitch({
    required this.isPm,
    required this.reducedMotion,
    required this.fontSize,
    required this.colors,
    required this.dark,
  });

  @override
  Widget build(BuildContext context) {
    final tint = isPm
        ? (dark ? const Color(0xFF93C5FD) : const Color(0xFF2563EB))
        : (dark ? const Color(0xFFFCD34D) : const Color(0xFFB45309));
    final duration = reducedMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) {
        if (reducedMotion) return child;
        final isIncoming = child.key == ValueKey<bool>(isPm);
        final offset = isIncoming
            ? Tween<Offset>(
                begin: Offset(0, isPm ? 0.42 : -0.42),
                end: Offset.zero,
              ).animate(anim)
            : Tween<Offset>(
                begin: Offset(0, isPm ? -0.35 : 0.35),
                end: Offset.zero,
              ).animate(anim);
        return FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: offset,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.88, end: 1.0).animate(anim),
              child: child,
            ),
          ),
        );
      },
      child: Text(
        isPm ? 'PM' : 'AM',
        key: ValueKey<bool>(isPm),
        maxLines: 1,
        style: TextStyle(
          fontFamily: 'Geist Mono',
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: tint,
        ),
      ),
    );
  }
}

class _RadialGeometry {
  final Size size;
  final double cy;
  final double radius;
  final double rOuter;
  final double rInner;
  final double rYear;
  final double hubMaxRadius;

  const _RadialGeometry({
    required this.size,
    required this.cy,
    required this.radius,
    required this.rOuter,
    required this.rInner,
    required this.rYear,
    required this.hubMaxRadius,
  });
}

class _DateRadialPainter extends CustomPainter {
  final _RadialGeometry geometry;
  final double localCy;
  final bool dark;
  final ColorScheme colors;
  final List<String> monthNames;
  final double monthPos;
  final double dayPos;
  final int minDay;
  final int maxDay;
  final int minMonth;
  final int maxMonth;
  final double yearPos;
  final int firstYear;
  final int lastYear;
  final double yearT;
  final double monthStep;
  final double dayStep;
  final double yearStep;
  final bool lockYearBounds;

  const _DateRadialPainter({
    required this.geometry,
    required this.localCy,
    required this.dark,
    required this.colors,
    required this.monthNames,
    required this.monthPos,
    required this.dayPos,
    required this.minDay,
    required this.maxDay,
    required this.minMonth,
    required this.maxMonth,
    required this.yearPos,
    required this.firstYear,
    required this.lastYear,
    required this.yearT,
    required this.monthStep,
    required this.dayStep,
    required this.yearStep,
    required this.lockYearBounds,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry;
    _paintEllipticalFocalGlow(
      canvas: canvas,
      anchorX: 0,
      cy: localCy,
      radius: g.radius,
      leftSide: true,
      dark: dark,
      colors: colors,
      bloomColor: colors.primary,
    );

    final dateOpacity = (1.0 - yearT).clamp(0.0, 1.0);
    final dateScale = 1.0 - yearT * 0.42;

    if (dateOpacity > 0.01) {
      _paintArcRing(
        canvas: canvas,
        anchor: Offset(0, localCy),
        radius: g.rOuter * dateScale,
        leftSide: true,
        position: monthPos,
        stepAngle: monthStep,
        baseOpacity: dateOpacity,
        baseFontSize: g.radius < 145 ? 14.0 : 15.5,
        colors: colors,
        labelBuilder: (i) {
          if (lockYearBounds && (i < minMonth - 1 || i > maxMonth - 1)) {
            return null;
          }
          final idx = ((i % 12) + 12) % 12;
          return monthNames[idx];
        },
        wrapping: !lockYearBounds,
        minIndex: minMonth - 1,
        maxIndex: maxMonth - 1,
      );

      _paintArcRing(
        canvas: canvas,
        anchor: Offset(0, localCy),
        radius: g.rInner * dateScale,
        leftSide: true,
        position: dayPos,
        stepAngle: dayStep,
        baseOpacity: dateOpacity,
        baseFontSize: g.radius < 145 ? 14.0 : 15.5,
        colors: colors,
        labelBuilder: (i) {
          final d = i + 1;
          if (d < minDay || d > maxDay) return null;
          return '$d';
        },
        wrapping: false,
        minIndex: minDay - 1,
        maxIndex: maxDay - 1,
      );
    }

    if (yearT > 0.01) {
      final yearScale = 0.62 + 0.38 * yearT;
      final totalYears = math.max(1, lastYear - firstYear + 1);
      _paintArcRing(
        canvas: canvas,
        anchor: Offset(0, localCy),
        radius: g.rYear * yearScale,
        leftSide: true,
        position: yearPos,
        stepAngle: yearStep,
        baseOpacity: yearT,
        baseFontSize: g.radius < 145 ? 15.0 : 16.5,
        colors: colors,
        labelBuilder: (i) {
          if (i < 0 || i >= totalYears) return null;
          return '${firstYear + i}';
        },
        wrapping: false,
        minIndex: 0,
        maxIndex: totalYears - 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DateRadialPainter old) =>
      old.geometry.radius != geometry.radius ||
      old.localCy != localCy ||
      old.monthPos != monthPos ||
      old.dayPos != dayPos ||
      old.minDay != minDay ||
      old.maxDay != maxDay ||
      old.minMonth != minMonth ||
      old.maxMonth != maxMonth ||
      old.yearPos != yearPos ||
      old.yearT != yearT ||
      old.dark != dark ||
      old.colors != colors ||
      old.lockYearBounds != lockYearBounds;
}

class _TimeRadialPainter extends CustomPainter {
  final _RadialGeometry geometry;
  final double localCy;
  final double localWidth;
  final bool dark;
  final ColorScheme colors;
  final double hourPos;
  final double minutePos;
  final bool isPm;
  final double hourStep;
  final double minuteStep;

  const _TimeRadialPainter({
    required this.geometry,
    required this.localCy,
    required this.localWidth,
    required this.dark,
    required this.colors,
    required this.hourPos,
    required this.minutePos,
    required this.isPm,
    required this.hourStep,
    required this.minuteStep,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry;
    final bloomColor = isPm
        ? (dark ? const Color(0xFF60A5FA) : const Color(0xFF3B82F6))
        : (dark ? const Color(0xFFFBBF24) : const Color(0xFFF59E0B));
    _paintEllipticalFocalGlow(
      canvas: canvas,
      anchorX: localWidth,
      cy: localCy,
      radius: g.radius,
      leftSide: false,
      dark: dark,
      colors: colors,
      bloomColor: bloomColor,
    );

    _paintArcRing(
      canvas: canvas,
      anchor: Offset(localWidth, localCy),
      radius: g.rOuter,
      leftSide: false,
      position: hourPos,
      stepAngle: hourStep,
      baseOpacity: 1.0,
      baseFontSize: g.radius < 145 ? 14.5 : 16.0,
      colors: colors,
      labelBuilder: (i) {
        final h = (((i % 12) + 12) % 12) + 1;
        return '$h';
      },
      wrapping: true,
      minIndex: 0,
      maxIndex: 11,
    );

    _paintArcRing(
      canvas: canvas,
      anchor: Offset(localWidth, localCy),
      radius: g.rInner,
      leftSide: false,
      position: minutePos,
      stepAngle: minuteStep,
      baseOpacity: 1.0,
      baseFontSize: g.radius < 145 ? 14.0 : 15.5,
      colors: colors,
      labelBuilder: (i) {
        final m = ((i % 60) + 60) % 60;
        return m.toString().padLeft(2, '0');
      },
      wrapping: true,
      minIndex: 0,
      maxIndex: 59,
    );
  }

  @override
  bool shouldRepaint(covariant _TimeRadialPainter old) =>
      old.geometry.radius != geometry.radius ||
      old.localCy != localCy ||
      old.localWidth != localWidth ||
      old.hourPos != hourPos ||
      old.minutePos != minutePos ||
      old.isPm != isPm ||
      old.dark != dark ||
      old.colors != colors;
}

const double _maxRadialVisibleAngle = math.pi * 0.48;

/// Zero-allocation feathered elliptical focal glow (no `saveLayer` or `dstIn`).
void _paintEllipticalFocalGlow({
  required Canvas canvas,
  required double anchorX,
  required double cy,
  required double radius,
  required bool leftSide,
  required bool dark,
  required ColorScheme colors,
  required Color bloomColor,
}) {
  final bandWidth = radius * 1.12;
  const bandHalfHeight = 28.0;
  final centerX = leftSide
      ? anchorX + bandWidth * 0.44
      : anchorX - bandWidth * 0.44;
  final peakAlpha = dark ? 0.14 : 0.10;

  canvas.save();
  canvas.translate(centerX, cy);
  canvas.scale((bandWidth * 0.68) / bandHalfHeight, 1.0);
  final glowPaint = Paint()
    ..shader = ui.Gradient.radial(
      Offset.zero,
      bandHalfHeight,
      [
        colors.primary.withValues(alpha: peakAlpha),
        colors.primary.withValues(alpha: peakAlpha * 0.48),
        colors.primary.withValues(alpha: 0),
      ],
      const [0.0, 0.52, 1.0],
    );
  canvas.drawCircle(Offset.zero, bandHalfHeight, glowPaint);
  canvas.restore();

  // Soft ambient radial bloom behind the hub text (Year or AM/PM).
  final hubCenter = leftSide
      ? Offset(anchorX + radius * 0.21, cy)
      : Offset(anchorX - radius * 0.21, cy);
  final bloomRadius = radius * 0.32;
  final bloomPaint = Paint()
    ..shader = ui.Gradient.radial(hubCenter, bloomRadius, [
      bloomColor.withValues(alpha: dark ? 0.22 : 0.14),
      bloomColor.withValues(alpha: 0),
    ]);
  canvas.drawCircle(hubCenter, bloomRadius, bloomPaint);
}

void _paintArcRing({
  required Canvas canvas,
  required Offset anchor,
  required double radius,
  required bool leftSide,
  required double position,
  required double stepAngle,
  required double baseOpacity,
  required double baseFontSize,
  required ColorScheme colors,
  required String? Function(int index) labelBuilder,
  required bool wrapping,
  required int minIndex,
  required int maxIndex,
}) {
  final visibleSpan = (_maxRadialVisibleAngle / stepAngle).ceil() + 1;
  final centerIdx = position.round();
  final start = wrapping
      ? centerIdx - visibleSpan
      : math.max(minIndex, centerIdx - visibleSpan);
  final end = wrapping
      ? centerIdx + visibleSpan
      : math.min(maxIndex, centerIdx + visibleSpan);

  for (var i = start; i <= end; i++) {
    final theta = (i - position) * stepAngle;
    if (theta.abs() > _maxRadialVisibleAngle) continue;

    final label = labelBuilder(i);
    if (label == null) continue;

    final norm = (theta.abs() / _maxRadialVisibleAngle).clamp(0.0, 1.0);
    final fade = math.pow(1.0 - norm, 1.85).toDouble();
    final opacity = (fade * baseOpacity).clamp(0.0, 1.0);
    if (opacity < 0.025) continue;

    final isActive = theta.abs() < stepAngle * 0.42;
    final fontSize = baseFontSize * (0.80 + 0.20 * (1.0 - norm));
    final color = (isActive ? colors.onSurface : colors.onSurfaceVariant)
        .withValues(alpha: opacity);

    final x = leftSide
        ? anchor.dx + radius * math.cos(theta)
        : anchor.dx - radius * math.cos(theta);
    final y = anchor.dy + radius * math.sin(theta);

    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: 'Geist Mono',
          fontSize: fontSize,
          fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
    )..layout();

    tp.paint(canvas, Offset(x - tp.width / 2, y - tp.height / 2));
  }
}

/// Shared unified Date + Time selector row with clear eyebrow-to-value hierarchy.
/// Set [embedded] to `true` when placing multiple rows inside one [Surface]
/// separated by hairline dividers.
class TimelineField extends StatelessWidget {
  final String label;
  final String dateText;
  final String? timeText;
  final IconData icon;
  final bool accent;
  final bool embedded;
  final VoidCallback? onTap;

  const TimelineField({
    super.key,
    required this.label,
    required this.dateText,
    this.timeText,
    this.icon = LucideIcons.calendarClock,
    this.accent = false,
    this.embedded = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tokens = Design.styleOf(context);
    final iconColor = accent ? colors.primary : colors.onSurfaceVariant;
    final iconRadius = (tokens.controlRadius - 4).clamp(4.0, 12.0).toDouble();
    final hasTime = timeText != null && timeText!.isNotEmpty;
    final timeUnset = timeText == 'Not set';

    final content = InkWell(
      onTap: onTap == null ? null : withFeedback(onTap!),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accent
                      ? colors.primary.withValues(alpha: dark ? .16 : .10)
                      : colors.surface,
                  borderRadius: BorderRadius.circular(iconRadius),
                  border: Border.all(
                    width: tokens.borderWidth,
                    color: accent
                        ? colors.primary.withValues(alpha: dark ? .35 : .24)
                        : colors.outlineVariant,
                  ),
                ),
                child: Icon(icon, size: 15, color: iconColor),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 0.35,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: dateText,
                            style: TextStyle(
                              fontFamily: 'Geist Mono',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: colors.onSurface,
                            ),
                          ),
                          if (hasTime) ...[
                            TextSpan(
                              text: '  ·  ',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            TextSpan(
                              text: timeText,
                              style: TextStyle(
                                fontFamily: 'Geist Mono',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: timeUnset
                                    ? colors.onSurfaceVariant
                                    : colors.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: colors.onSurfaceVariant.withValues(alpha: 0.65),
              ),
            ],
          ),
        ),
      ),
    );

    if (embedded) return content;
    return Material(
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.controlRadius),
        side: BorderSide(
          color: colors.outlineVariant,
          width: tokens.borderWidth,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}
