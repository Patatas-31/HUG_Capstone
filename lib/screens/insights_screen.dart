// Hug - Insights screen (mood tracker, summary and mood calendar)

import 'dart:async';
import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/mood_service.dart';
import '../services/mood_score_service.dart';
import 'package:material_ui/material_ui.dart';
import '../constants/colors.dart';

class InsightsScreen extends StatefulWidget {
  final bool isActive;
  const InsightsScreen({super.key, this.isActive = true});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen>
    with WidgetsBindingObserver {
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime shift(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
  static DateTime monday(DateTime d) => shift(day(d), 1 - d.weekday);
  late DateTime week = monday(DateTime.now());
  late DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  Map<DateTime, List<String>> records = {};
  bool loading = false;
  bool failed = false;
  int request = 0;
  int highlightedBar = -1;
  String? owner;
  StreamSubscription<AuthState>? auth;
  Timer? timer;
  DateTime lastDay = day(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    owner = Supabase.instance.client.auth.currentUser?.id;
    auth = Supabase.instance.client.auth.onAuthStateChange.listen((event) {
      final id = event.session?.user.id;
      if (!mounted || id == owner) return;
      request++;
      setState(() {
        owner = id;
        records = {};
        loading = false;
        failed = false;
        week = monday(DateTime.now());
        month = DateTime(DateTime.now().year, DateTime.now().month);
        highlightedBar = -1;
      });
      if (widget.isActive) refresh();
    });
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (widget.isActive && day(DateTime.now()) != lastDay) refresh();
    });
    if (widget.isActive) refresh();
  }

  @override
  void didUpdateWidget(covariant InsightsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.isActive) refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    auth?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> refresh() async {
    if (!mounted) return;
    final id = Supabase.instance.client.auth.currentUser?.id;
    final token = ++request;
    final today = day(DateTime.now());
    final previousDay = lastDay;
    setState(() {
      if (week == monday(previousDay)) week = monday(today);
      if (month == DateTime(previousDay.year, previousDay.month)) {
        month = DateTime(today.year, today.month);
      }
      lastDay = today;
      records = {};
      loading = id != null;
      failed = false;
    });
    if (id == null) return;
    final selectedWeek = week;
    final selectedMonth = month;
    try {
      final weekEnd = shift(selectedWeek, 7);
      final monthEnd = DateTime(selectedMonth.year, selectedMonth.month + 1);
      // Two bounded queries avoid fetching intervening months.
      final batches = await Future.wait([
        MoodService.checkInsBetween(selectedWeek, weekEnd),
        MoodService.checkInsBetween(selectedMonth, monthEnd),
      ]);
      final grouped = <DateTime, List<String>>{};
      for (int i = 0; i < batches.length; i++) {
        for (final row in batches[i]) {
          final date = day(DateTime.parse(row['created_at'] as String).toLocal());
          // The week query already contains overlapping days.
          if (i == 1 && !date.isBefore(selectedWeek) && date.isBefore(weekEnd)) continue;
          final mood = row['mood'] as String;
          if (MoodScoreService.scoreForMood(mood) == null) continue;
          grouped.putIfAbsent(date, () => []).add(mood);
        }
      }
      if (!mounted || token != request || id != Supabase.instance.client.auth.currentUser?.id) return;
      setState(() { records = grouped; loading = false; });
    } catch (_) {
      if (!mounted || token != request || id != Supabase.instance.client.auth.currentUser?.id) return;
      setState(() { records = {}; loading = false; failed = true; });
    }
  }

  int? score(DateTime date) => MoodScoreService.calculateDailyScore(records[date] ?? []);
  List<String> get weeklyMoods => [for (int i = 0; i < 7; i++) ...?records[shift(week, i)]];
  String get weekRange {
    final end = shift(week, 6);
    return '${months[week.month - 1]} ${week.day}, ${week.year} - '
        '${months[end.month - 1]} ${end.day}, ${end.year}';
  }
  int get calendarYear => month.year;
  int get calendarMonth => month.month;
  String get calendarTitle => '${months[month.month - 1]} ${month.year}';
  int get checkIns => weeklyMoods.length;
  int? get averageScore => MoodScoreService.calculateDailyScore(weeklyMoods);
  String get averageMood => averageScore == null ? 'No check-ins this week' : 'Average mood score: $averageScore/100';

  Widget periodNav(String title, VoidCallback previous, VoidCallback? next) => Row(
    children: [
      IconButton(onPressed: previous, icon: const Icon(Icons.chevron_left), tooltip: 'Previous period'),
      Expanded(child: Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Colors.black87))),
      IconButton(onPressed: next, icon: const Icon(Icons.chevron_right), tooltip: 'Next period'),
    ],
  );

  // Colors only used in this screen
  static const Color kBackground = Color(0xFFF4F4F4);
  static const Color kBarLight = Color(0xFFF6B5B8);
  static const Color kBarDark = Color(0xFFE8707A);
  static const Color kEmptyDay = Color(0xFFD9D9D9);

  // Height of the tallest bar
  static const double maxBarHeight = 140;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: kBackground,
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          // Extra space at the bottom so the bottom bar does not cover content
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 130),
          child: Column(
            children: [
              const Text(
                'Insights',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.black,
                ),
              ),
              const SizedBox(height: 18),
              if (loading) const LinearProgressIndicator(),
              if (failed) TextButton(onPressed: refresh, child: const Text('Unable to load mood records. Retry')),
              buildCard(title: 'Mood Tracker', child: buildMoodTracker()),
              const SizedBox(height: 16),
              buildSummaryCard(),
              const SizedBox(height: 16),
              buildCard(title: 'Mood Calendar', child: buildCalendar()),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------
  // White card with a title and a thin line under it
  // ---------------------------------------------------
  Widget buildCard({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 6),
          const Divider(height: 1, color: Color(0xFFE6E6E6)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  // ---------------------------------------------------
  // MOOD TRACKER: date range, color legend and weekly bars
  // ---------------------------------------------------
  Widget buildMoodTracker() {
    return Column(
      children: [
        periodNav(weekRange, () {
          setState(() { week = shift(week, -7); highlightedBar = -1; });
          refresh();
        }, week.isBefore(monday(DateTime.now())) ? () {
          setState(() { week = shift(week, 7); highlightedBar = -1; });
          refresh();
        } : null),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Color legend (green = good mood, red = bad mood)
            Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  width: 14,
                  height: maxBarHeight,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF7CC9A0), // Calm
                        kStarYellow,      // Okay
                        Color(0xFFB7A9E0), // Anxious
                        Color(0xFF7FA8D9), // Sad
                        Color(0xFFF0443C), // Stressed
                      ],
                      stops: [
                        0.0,
                        0.25,
                        0.50,
                        0.75,
                        1.0,
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22), // lines up with the day labels
              ],
            ),
            const SizedBox(width: 14),

            // The 7 bars
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (int i = 0; i < 7; i++) buildBar(i),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // One bar with its day label (and a small note above if highlighted)
  Widget buildBar(int index) {
    final date = shift(week, index);
    final value = score(date);
    final bool highlighted = index == highlightedBar;

    return GestureDetector(
      onTap: () => setState(() => highlightedBar = index),
      child: SizedBox(
      width: 24,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Small label above the highlighted bar
          if (highlighted)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                value?.toString() ?? "--",
                style: const TextStyle(fontSize: 8, color: Colors.black54),
              ),
            ),
          Container(
            width: 24,
            height: value == null ? 8 : maxBarHeight * value / 100,
            decoration: BoxDecoration(
              color: value == null ? kEmptyDay : highlighted ? kBarDark : kBarLight,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${date.day}',
            style: const TextStyle(fontSize: 11, color: Colors.black54),
          ),
        ],
      ),
      ),
    );
  }

  // ---------------------------------------------------
  // SUMMARY CARD: number of check-ins and average mood
  // ---------------------------------------------------
  Widget buildSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kCoral,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Summary',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: kStarYellow,
                  ),
                ),
                Text(
                  loading || failed ? '-- Check-ins' : '$checkIns Check-ins',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  loading ? 'Loading...' : failed ? 'Data unavailable' : averageMood,
                  style: const TextStyle(fontSize: 12, color: Colors.white),
                ),
              ],
            ),
          ),
          // Smiley face
          const SizedBox(
            width: 56,
            height: 56,
            child: Icon(Icons.bar_chart, size: 44, color: Colors.white),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------
  // MOOD CALENDAR: month title, weekday names and day cells
  // ---------------------------------------------------
  Widget buildCalendar() {
    const List<String> weekdays = [
      'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
    ];

    // weekday: Monday = 1 ... Sunday = 7, so Monday needs 0 blank cells
    final int blanks = DateTime(calendarYear, calendarMonth, 1).weekday - 1;
    final int daysInMonth = DateTime(calendarYear, calendarMonth + 1, 0).day;

    // Total cells rounded up to full weeks (7 per row)
    final int totalCells = ((blanks + daysInMonth + 6) ~/ 7) * 7;

    // Build the rows week by week
    final List<Widget> rows = [];
    for (int start = 0; start < totalCells; start += 7) {
      final List<Widget> cells = [];
      for (int c = start; c < start + 7; c++) {
        final int day = c - blanks + 1;
        final bool isDay = day >= 1 && day <= daysInMonth;
        cells.add(Expanded(child: isDay ? buildDayCell(day) : const SizedBox()));
      }
      rows.add(Row(children: cells));
    }

    return Column(
      children: [
        periodNav(calendarTitle, () {
          setState(() => month = DateTime(month.year, month.month - 1));
          refresh();
        }, month.isBefore(DateTime(DateTime.now().year, DateTime.now().month)) ? () {
          setState(() => month = DateTime(month.year, month.month + 1));
          refresh();
        } : null),
        const SizedBox(height: 12),
        // Weekday names
        Row(
          children: [
            for (final String d in weekdays)
              Expanded(
                child: Center(
                  child: Text(
                    d,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        ...rows,
        const SizedBox(height: 8),
        const Text('Gray: no data • Red to green: lower to higher score', style: TextStyle(fontSize: 10, color: Colors.black54)),
      ],
    );
  }

  // One day: number on top and a colored square below
  Widget buildDayCell(int day) {
    final int? mood = score(DateTime(calendarYear, calendarMonth, day));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
      child: Column(
        children: [
          Text(
            '$day',
            style: const TextStyle(fontSize: 10, color: Colors.black54),
          ),
          const SizedBox(height: 2),
          Container(
            height: 26,
            decoration: BoxDecoration(
              color: moodColor(mood == null ? null : ((mood - 1) ~/ 20 + 1)),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }

  // Color for a mood score (gray when there is no check-in that day)
  Color moodColor(int? mood) {
    switch (mood) {
      case 5:
        return const Color(0xFF2EAA4A);
      case 4:
        return const Color(0xFF9CCC65);
      case 3:
        return const Color(0xFFE0B341);
      case 2:
        return const Color(0xFFFF8A3D);
      case 1:
        return const Color(0xFFF0443C);
      default:
        return kEmptyDay;
    }
  }
}

// =====================================================
// SMILEY FACE (white circle with coral eyes and smile)
// =====================================================
class MoodSmilePainter extends CustomPainter {
  const MoodSmilePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // White circle
    final Paint face = Paint();
    face.color = Colors.white;
    face.style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w / 2, h / 2), w / 2, face);

    // Eyes
    final Paint eye = Paint();
    eye.color = kCoral;
    eye.style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.35, h * 0.38), w * 0.06, eye);
    canvas.drawCircle(Offset(w * 0.65, h * 0.38), w * 0.06, eye);

    // Smile (bottom half of an oval)
    final Paint pen = Paint();
    pen.color = kCoral;
    pen.style = PaintingStyle.stroke;
    pen.strokeWidth = 3.5;
    pen.strokeCap = StrokeCap.round;

    final Rect mouth = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.55),
      width: w * 0.5,
      height: h * 0.34,
    );
    canvas.drawArc(mouth, 0, pi, false, pen);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
