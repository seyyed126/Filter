import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

void main() => runApp(const MathGameApp());

class MathGameApp extends StatelessWidget {
  const MathGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF6750A4);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'بازی ریاضی',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: MathGameHome(),
      ),
    );
  }
}

enum Difficulty { easy, medium, hard }

extension DifficultyLabel on Difficulty {
  String get label => switch (this) {
        Difficulty.easy => 'آسان',
        Difficulty.medium => 'متوسط',
        Difficulty.hard => 'سخت',
      };
}

class MathQuestion {
  const MathQuestion({
    required this.text,
    required this.answer,
    required this.options,
  });

  final String text;
  final int answer;
  final List<int> options;
}

class MathGameHome extends StatefulWidget {
  const MathGameHome({super.key});

  @override
  State<MathGameHome> createState() => _MathGameHomeState();
}

class _MathGameHomeState extends State<MathGameHome> {
  final Random _random = Random();
  static const int _questionTime = 20;
  static const int _totalQuestions = 10;

  Difficulty _difficulty = Difficulty.easy;
  MathQuestion? _question;
  Timer? _timer;
  int _timeLeft = _questionTime;
  int _score = 0;
  int _questionNumber = 0;
  int _correct = 0;
  int _wrong = 0;
  bool _started = false;
  bool _finished = false;
  bool _answered = false;
  int? _selectedAnswer;
  String _feedback = '';

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startGame() {
    _timer?.cancel();
    setState(() {
      _score = 0;
      _correct = 0;
      _wrong = 0;
      _questionNumber = 0;
      _started = true;
      _finished = false;
      _answered = false;
      _feedback = '';
    });
    _nextQuestion();
  }

  MathQuestion _createQuestion() {
    late int a;
    late int b;
    late int answer;
    final operations = _difficulty == Difficulty.easy
        ? ['+', '-']
        : _difficulty == Difficulty.medium
            ? ['+', '-', '×']
            : ['+', '-', '×', '÷'];
    final operation = operations[_random.nextInt(operations.length)];
    final maxNumber = switch (_difficulty) {
      Difficulty.easy => 10,
      Difficulty.medium => 25,
      Difficulty.hard => 50,
    };

    if (operation == '÷') {
      b = _random.nextInt(9) + 2;
      answer = _random.nextInt(12) + 2;
      a = b * answer;
    } else {
      a = _random.nextInt(maxNumber) + 1;
      b = _random.nextInt(maxNumber) + 1;
      if (operation == '-' && b > a) {
        final temp = a;
        a = b;
        b = temp;
      }
      answer = switch (operation) {
        '+' => a + b,
        '-' => a - b,
        '×' => a * b,
        _ => a + b,
      };
    }

    final choices = <int>{answer};
    while (choices.length < 4) {
      final spread = max(5, answer.abs() ~/ 2 + 3);
      final candidate =
          max(0, answer + _random.nextInt(spread * 2 + 1) - spread);
      choices.add(candidate);
    }
    final options = choices.toList()..shuffle(_random);
    return MathQuestion(
      text: '$a $operation $b = ؟',
      answer: answer,
      options: options,
    );
  }

  void _nextQuestion() {
    _timer?.cancel();
    if (_questionNumber >= _totalQuestions) {
      _endGame();
      return;
    }
    setState(() {
      _questionNumber++;
      _question = _createQuestion();
      _timeLeft = _questionTime;
      _answered = false;
      _selectedAnswer = null;
      _feedback = '';
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _answered || _finished) {
        timer.cancel();
        return;
      }
      if (_timeLeft <= 1) {
        timer.cancel();
        _answerQuestion(null);
      } else {
        setState(() => _timeLeft--);
      }
    });
  }

  void _answerQuestion(int? answer) {
    if (_answered || _question == null) return;
    _timer?.cancel();
    final isCorrect = answer == _question!.answer;
    setState(() {
      _answered = true;
      _selectedAnswer = answer;
      if (isCorrect) {
        _correct++;
        _score += 10 + _timeLeft;
        _feedback = 'آفرین! پاسخ درست است.';
      } else {
        _wrong++;
        _feedback = answer == null
            ? 'زمان تمام شد! پاسخ درست ${_question!.answer} بود.'
            : 'پاسخ درست ${_question!.answer} بود.';
      }
    });
  }

  void _endGame() {
    _timer?.cancel();
    setState(() {
      _finished = true;
      _started = false;
    });
  }

  Color _optionColor(int option) {
    if (!_answered) {
      return Theme.of(context).colorScheme.surfaceContainerHighest;
    }
    if (option == _question?.answer) return const Color(0xFFD8F3DC);
    if (option == _selectedAnswer) return const Color(0xFFFFDAD6);
    return Theme.of(context).colorScheme.surfaceContainerHighest;
  }

  Color _optionTextColor(int option) {
    if (_answered && option == _question?.answer) {
      return const Color(0xFF14532D);
    }
    if (_answered && option == _selectedAnswer) {
      return const Color(0xFF9F231B);
    }
    return Theme.of(context).colorScheme.onSurface;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              Color(0xFFF3EEFF),
              Color(0xFFF8FAFF),
              Color(0xFFEAF4FF),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: _finished
                    ? _buildResult(scheme)
                    : !_started
                        ? _buildWelcome(scheme)
                        : _buildGame(scheme),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWelcome(ColorScheme scheme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withOpacity(.22),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: const Icon(
            Icons.calculate_rounded,
            size: 62,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'چالش ریاضی',
          style: Theme.of(context)
              .textTheme
              .headlineLarge
              ?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        Text(
          'ذهنت را گرم کن و رکوردت را بشکن!',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 36),
        Card(
          elevation: 0,
          color: Colors.white.withOpacity(.85),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'سطح دشواری',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 12),
                SegmentedButton<Difficulty>(
                  segments: Difficulty.values
                      .map((d) => ButtonSegment(
                            value: d,
                            label: Text(d.label),
                          ))
                      .toList(),
                  selected: {_difficulty},
                  onSelectionChanged: (value) =>
                      setState(() => _difficulty = value.first),
                  showSelectedIcon: false,
                ),
                const SizedBox(height: 16),
                const Text(
                  '۱۰ سؤال • ۲۰ ثانیه برای هر سؤال • امتیاز بیشتر برای پاسخ سریع‌تر',
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.7),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 58,
          child: FilledButton.icon(
            onPressed: _startGame,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text(
              'شروع بازی',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGame(ColorScheme scheme) {
    final question = _question!;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton.filledTonal(
                onPressed: () {
                  _timer?.cancel();
                  setState(() {
                    _started = false;
                    _finished = false;
                  });
                },
                icon: const Icon(Icons.close_rounded),
                tooltip: 'خروج',
              ),
              Text(
                'سؤال $_questionNumber از $_totalQuestions',
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              Chip(
                avatar: const Icon(
                  Icons.star_rounded,
                  color: Color(0xFFFFB300),
                ),
                label: Text('$_score'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: _questionNumber / _totalQuestions,
              minHeight: 9,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: _statCard(
                  'درست',
                  '$_correct',
                  const Color(0xFF16834A),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statCard(
                  'نادرست',
                  '$_wrong',
                  const Color(0xFFB3261E),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statCard(
                  'زمان',
                  '$_timeLeft ث',
                  _timeLeft <= 5
                      ? const Color(0xFFB3261E)
                      : scheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 42,
                horizontal: 18,
              ),
              child: Column(
                children: [
                  Text(
                    'حاصل عبارت زیر چیست؟',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    question.text,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: question.options.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 2.25,
            ),
            itemBuilder: (context, index) {
              final option = question.options[index];
              return Material(
                color: _optionColor(option),
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: _answered ? null : () => _answerQuestion(option),
                  child: Center(
                    child: Text(
                      '$option',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                        color: _optionTextColor(option),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: _answered
                ? FilledButton(
                    onPressed: _nextQuestion,
                    child: Text(
                      _questionNumber == _totalQuestions
                          ? 'دیدن نتیجه'
                          : 'سؤال بعدی',
                    ),
                  )
                : Text(
                    'برای پاسخ، یکی از گزینه‌ها را انتخاب کن.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
          ),
          if (_feedback.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _feedback,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: _selectedAnswer == question.answer
                    ? const Color(0xFF16834A)
                    : const Color(0xFF9F231B),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.85),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResult(ColorScheme scheme) {
    final percentage = ((_correct / _totalQuestions) * 100).round();
    final message = percentage >= 80
        ? 'عالی بودی!'
        : percentage >= 50
            ? 'آفرین، ادامه بده!'
            : 'تمرین بیشتر، نتیجه بهتر!';
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          percentage >= 80
              ? Icons.emoji_events_rounded
              : Icons.school_rounded,
          size: 94,
          color: percentage >= 80
              ? const Color(0xFFFFB300)
              : scheme.primary,
        ),
        const SizedBox(height: 20),
        Text(
          'بازی تمام شد',
          style: Theme.of(context)
              .textTheme
              .headlineMedium
              ?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(message, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 28),
        Card(
          color: Colors.white,
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(
                  '$_score',
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w900,
                    color: scheme.primary,
                  ),
                ),
                const Text('امتیاز نهایی'),
                const Divider(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _resultStat(
                      'پاسخ درست',
                      '$_correct',
                      const Color(0xFF16834A),
                    ),
                    _resultStat(
                      'پاسخ نادرست',
                      '$_wrong',
                      const Color(0xFFB3261E),
                    ),
                    _resultStat(
                      'درصد موفقیت',
                      '$percentage٪',
                      scheme.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton.icon(
            onPressed: _startGame,
            icon: const Icon(Icons.replay_rounded),
            label: const Text(
              'بازی دوباره',
              style: TextStyle(fontSize: 17),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => setState(() {
            _finished = false;
            _started = false;
          }),
          child: const Text('بازگشت به صفحه اصلی'),
        ),
      ],
    );
  }

  Widget _resultStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 5),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
