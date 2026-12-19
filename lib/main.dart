import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'competition.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FilterApp());
}

class FilterApp extends StatelessWidget {
  const FilterApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'FILTER',
    theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6750A4))),
    home: const Directionality(textDirection: TextDirection.rtl, child: FilterHome()),
  );
}

enum Difficulty { easy, medium, hard }
extension DifficultyText on Difficulty {
  String get label => switch (this) { Difficulty.easy => 'آسان', Difficulty.medium => 'متوسط', Difficulty.hard => 'سخت' };
}

class Question {
  const Question(this.text, this.answer, this.options);
  final String text;
  final int answer;
  final List<int> options;
}

class FilterHome extends StatefulWidget {
  const FilterHome({super.key});
  @override
  State<FilterHome> createState() => _FilterHomeState();
}

class _FilterHomeState extends State<FilterHome> {
  static const int maxLives = 15;
  static const int rechargeAmount = 3;
  static const Duration rechargePeriod = Duration(hours: 2);
  final Random random = Random();
  final Set<String> operations = {'+', '-'};
  Difficulty difficulty = Difficulty.easy;
  String playerName = 'بازیکن';
  int lives = 3, gameLives = 3, score = 0, bestScore = 0, totalScore = 0;
  int games = 0, totalCorrect = 0, totalWrong = 0, streak = 0, bestStreak = 0;
  int timeLeft = 20, questionNo = 0, correct = 0, wrong = 0;
  Question? question;
  Timer? timer;
  bool loaded = false, playing = false, finished = false, answered = false;
  int? selected;
  String feedback = '';
  DateTime lastRecharge = DateTime.now();

  @override
  void initState() { super.initState(); loadData(); }
  @override
  void dispose() { timer?.cancel(); super.dispose(); }

  Future<void> loadData() async {
    final p = await SharedPreferences.getInstance();
    playerName = p.getString('name') ?? 'بازیکن';
    lives = p.getInt('lives') ?? 15;
    score = 0;
    bestScore = p.getInt('bestScore') ?? 0;
    totalScore = p.getInt('totalScore') ?? 0;
    games = p.getInt('games') ?? 0;
    totalCorrect = p.getInt('totalCorrect') ?? 0;
    totalWrong = p.getInt('totalWrong') ?? 0;
    bestStreak = p.getInt('bestStreak') ?? 0;
    lastRecharge = DateTime.fromMillisecondsSinceEpoch(p.getInt('lastRecharge') ?? DateTime.now().millisecondsSinceEpoch);
    applyRecharge();
    await saveData();
    if (mounted) setState(() => loaded = true);
  }

  Future<void> saveData() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('name', playerName);
    await p.setInt('lives', lives);
    await p.setInt('bestScore', bestScore);
    await p.setInt('totalScore', totalScore);
    await p.setInt('games', games);
    await p.setInt('totalCorrect', totalCorrect);
    await p.setInt('totalWrong', totalWrong);
    await p.setInt('bestStreak', bestStreak);
    await p.setInt('lastRecharge', lastRecharge.millisecondsSinceEpoch);
  }

  void applyRecharge() {
    final now = DateTime.now();
    if (lives >= maxLives) { lives = maxLives; lastRecharge = now; return; }
    final periods = now.difference(lastRecharge).inSeconds ~/ rechargePeriod.inSeconds;
    if (periods > 0) {
      final added = min(periods * rechargeAmount, maxLives - lives);
      lives += added;
      lastRecharge = lives == maxLives ? now : lastRecharge.add(rechargePeriod * periods);
    }
  }

  Duration get rechargeRemaining {
    if (lives >= maxLives) return Duration.zero;
    final elapsed = DateTime.now().difference(lastRecharge);
    return elapsed >= rechargePeriod ? Duration.zero : rechargePeriod - elapsed;
  }
  String get level => totalScore >= 3000 ? 'استاد' : totalScore >= 1500 ? 'حرفه‌ای' : totalScore >= 500 ? 'پیشرفته' : totalScore >= 100 ? 'متوسط' : 'مبتدی';

  Future<void> editName() async {
    final c = TextEditingController(text: playerName);
    final value = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('نام بازیکن'), content: TextField(controller: c, maxLength: 24, autofocus: true, decoration: const InputDecoration(hintText: 'نام خود را وارد کن')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')), FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('ذخیره'))],
    ));
    c.dispose();
    if (value != null && value.trim().isNotEmpty) { setState(() => playerName = value.trim()); await saveData(); }
  }

  Question makeQuestion() {
    final ops = operations.toList();
    final op = ops[random.nextInt(ops.length)];
    final maxN = switch (difficulty) { Difficulty.easy => 10, Difficulty.medium => 25, Difficulty.hard => 50 };
    late int a, b, answer;
    if (op == '÷') { b = random.nextInt(9) + 2; answer = random.nextInt(12) + 2; a = b * answer; }
    else { a = random.nextInt(maxN) + 1; b = random.nextInt(maxN) + 1; if (op == '-' && b > a) { final t = a; a = b; b = t; }
      answer = switch (op) { '+' => a + b, '-' => a - b, '×' => a * b, _ => 0 }; }
    final choices = <int>{answer};
    while (choices.length < 4) { final spread = max(5, answer.abs() ~/ 2 + 3); choices.add(max(0, answer + random.nextInt(spread * 2 + 1) - spread)); }
    return Question('$a $op $b = ؟', answer, choices.toList()..shuffle(random));
  }

  void startGame() {
    applyRecharge();
    if (lives < rechargeAmount) { setState(() {}); return; }
    timer?.cancel();
    setState(() { gameLives = rechargeAmount; score = 0; correct = 0; wrong = 0; streak = 0; questionNo = 0; playing = true; finished = false; });
    nextQuestion();
  }
  void nextQuestion() {
    timer?.cancel();
    setState(() { questionNo++; question = makeQuestion(); timeLeft = 20; answered = false; selected = null; feedback = ''; });
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || answered || !playing) { t.cancel(); return; }
      if (timeLeft <= 1) { t.cancel(); answerQuestion(null); } else { setState(() => timeLeft--); }
    });
  }
  void answerQuestion(int? value) {
    if (answered || question == null) return;
    timer?.cancel();
    final ok = value == question!.answer;
    setState(() {
      answered = true; selected = value;
      if (ok) { correct++; streak++; bestStreak = max(bestStreak, streak); score += 10 + timeLeft; feedback = 'آفرین! پاسخ درست است.'; }
      else { wrong++; streak = 0; lives = max(0, lives - 1); gameLives = max(0, gameLives - 1); feedback = value == null ? 'زمان تمام شد! پاسخ درست ${question!.answer} بود.' : 'پاسخ درست ${question!.answer} بود.'; }
    });
    saveData();
    if (!ok && gameLives == 0) endGame();
  }
  Future<void> endGame() async {
    timer?.cancel();
    setState(() { playing = false; finished = true; });
    games++; totalScore += score; totalCorrect += correct; totalWrong += wrong; bestScore = max(bestScore, score);
    await saveData();
  }
  Color optionColor(int n) { if (!answered) return Theme.of(context).colorScheme.surfaceContainerHighest; if (n == question?.answer) return const Color(0xFFD8F3DC); if (n == selected) return const Color(0xFFFFDAD6); return Theme.of(context).colorScheme.surfaceContainerHighest; }

  @override
  Widget build(BuildContext context) {
    applyRecharge();
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFFF3EEFF), Color(0xFFF8FAFF), Color(0xFFEAF4FF)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: !loaded
                    ? const Center(child: CircularProgressIndicator())
                    : finished
                        ? resultView(scheme)
                        : playing
                            ? gameView(scheme)
                            : homeView(scheme),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget homeView(ColorScheme scheme) => ListView(shrinkWrap: true, children: [
    const SizedBox(height: 16), const Icon(Icons.filter_alt_rounded, size: 72, color: Color(0xFF6750A4)),
    const Text('FILTER', textAlign: TextAlign.center, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 3)),
    const Text('تمرکز کن، سریع جواب بده، رکوردت را بشکن', textAlign: TextAlign.center), const SizedBox(height: 20),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('سلام، $playerName', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), IconButton(onPressed: editName, icon: const Icon(Icons.edit))]), Text('سطح: $level'), const SizedBox(height: 10), Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [stat('امتیاز کل', '$totalScore'), stat('بهترین رکورد', '$bestScore'), stat('بازی‌ها', '$games')]), const Divider(), Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.favorite, color: Colors.red), const SizedBox(width: 6), Text('$lives / $maxLives شانس', style: const TextStyle(fontWeight: FontWeight.bold))]), Text(lives == maxLives ? 'شانس‌ها کامل است' : 'شارژ بعدی: ${rechargeRemaining.inHours.toString().padLeft(2,'0')}:${(rechargeRemaining.inMinutes % 60).toString().padLeft(2,'0')}'), const SizedBox(height: 8), Text('درست: $totalCorrect  •  اشتباه: $totalWrong  •  بهترین متوالی: $bestStreak')]))),
    const SizedBox(height: 16),
    Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('عملیات ریاضی', style: TextStyle(fontWeight: FontWeight.bold)),
            Wrap(
              alignment: WrapAlignment.center,
              children: ['+', '-', '×', '÷'].map((op) {
                return Padding(
                  padding: const EdgeInsets.all(4),
                  child: FilterChip(
                    label: Text(op),
                    selected: operations.contains(op),
                    onSelected: (v) => setState(() {
                      if (v) {
                        operations.add(op);
                      } else if (operations.length > 1) {
                        operations.remove(op);
                      }
                    }),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            const Text('سطح دشواری', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SegmentedButton<Difficulty>(
              segments: Difficulty.values.map((d) => ButtonSegment(value: d, label: Text(d.label))).toList(),
              selected: {difficulty},
              onSelectionChanged: (v) => setState(() => difficulty = v.first),
            ),
            const SizedBox(height: 12),
            const Text(
              'سؤال‌ها نامحدود هستند؛ هر پاسخ اشتباه یا پایان زمان، یک شانس کم می‌کند.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ),
    const SizedBox(height: 12), SizedBox(height: 56, child: FilledButton.icon(onPressed: lives >= rechargeAmount ? startGame : null, icon: const Icon(Icons.play_arrow), label: const Text('شروع بازی'))),
    if (lives < rechargeAmount) const Padding(padding: EdgeInsets.all(8), child: Text('برای شروع بازی بعدی باید حداقل ۳ شانس داشته باشی. با شارژ خودکار هر دو ساعت، ۳ شانس اضافه می‌شود.', textAlign: TextAlign.center, style: TextStyle(color: Colors.red))),
    const SizedBox(height: 10), Card(child: ListTile(leading: const Icon(Icons.emoji_events_outlined), title: const Text('مسابقات مرحله‌ای'), subtitle: const Text('سه مرحله؛ زمان‌بندی و امتیازدهی'), trailing: const Icon(Icons.chevron_left), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CompetitionHome())))),
  ]);

  Widget gameView(ColorScheme scheme) => ListView(shrinkWrap: true, children: [Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [IconButton(onPressed: () { timer?.cancel(); setState(() { playing = false; }); }, icon: const Icon(Icons.close)), Text('سؤال $questionNo', style: const TextStyle(fontWeight: FontWeight.bold)), Chip(label: Text('$score امتیاز'))]), const SizedBox(height: 12), Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Text('شانس این بازی: '), for (var i = 0; i < rechargeAmount; i++) Icon(Icons.favorite, size: 17, color: i < gameLives ? Colors.red : scheme.outlineVariant)]), const SizedBox(height: 12), Row(children: [Expanded(child: stat('درست', '$correct')), Expanded(child: stat('اشتباه', '$wrong')), Expanded(child: stat('زمان', '$timeLeft ث'))]), const SizedBox(height: 18), Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 38), child: Text(question!.text, textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w900)))), GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.2, children: question!.options.map((n) => FilledButton.tonal(style: FilledButton.styleFrom(backgroundColor: optionColor(n)), onPressed: answered ? null : () => answerQuestion(n), child: Text('$n', style: const TextStyle(fontSize: 22)))).toList()), const SizedBox(height: 12), if (feedback.isNotEmpty) Text(feedback, textAlign: TextAlign.center), if (answered && playing) FilledButton(onPressed: nextQuestion, child: const Text('سؤال بعدی'))]);

  Widget resultView(ColorScheme scheme) => Center(child: ListView(shrinkWrap: true, children: [const Icon(Icons.emoji_events, size: 90, color: Color(0xFFFFB300)), const Text('بازی تمام شد', textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)), const SizedBox(height: 12), stat('امتیاز این بازی', '$score'), stat('پاسخ صحیح', '$correct'), stat('پاسخ اشتباه', '$wrong'), const SizedBox(height: 16), Text('شانس ذخیره‌شده: $lives از $maxLives', textAlign: TextAlign.center), const SizedBox(height: 16), FilledButton(onPressed: lives > 0 ? startGame : null, child: const Text('بازی دوباره')), OutlinedButton(onPressed: () => setState(() => finished = false), child: const Text('صفحه اصلی'))]));

  Widget stat(String label, String value) => Padding(padding: const EdgeInsets.all(6), child: Column(children: [Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20)), Text(label, style: const TextStyle(fontSize: 12))]));
}
