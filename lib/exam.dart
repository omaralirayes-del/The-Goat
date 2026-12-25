import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EventTriviaFlowScreen extends StatefulWidget {
  final String eventId;
  final String eventTitle;
  final String? imageUrl;
  final int? profileId;

  const EventTriviaFlowScreen({
    super.key,
    required this.eventId,
    required this.eventTitle,
    this.imageUrl,
    this.profileId,
  });

  @override
  State<EventTriviaFlowScreen> createState() => _EventTriviaFlowScreenState();
}

enum _FlowStage { intro, playing, result }

class _EventTriviaFlowScreenState extends State<EventTriviaFlowScreen>
    with WidgetsBindingObserver {
  static const Color _brandGreen = Color(0xFF026806);
  static const Color _accentGreen = Color(0xFF16A34A);
  static const Color _bgDark = Color(0xFF0A0F0B);
  static const Color _cardDark = Color(0xFF131B15);
  static const int _questionSeconds = 20;

  _FlowStage _stage = _FlowStage.intro;
  List _questions = [];
  bool _isLoading = true;
  String? _errorMsg;

  int _activeProfileId = 1;
  int _currentIndex = 0;
  int _score = 0;
  int _correctCount = 0;
  int _uploadedScore = 0;
  bool _hasStarted = false;
  bool _isCompleted = false;

  int _secondsLeft = _questionSeconds;
  Timer? _timer;
  Timer? _nextTimer;
  int? _selectedOption;
  bool _locked = false;
  bool _isSyncing = false;

  String get _storageKey =>
      'goat_event_v5_p${_activeProfileId}_e${widget.eventId.trim()}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_bootstrap());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
      unawaited(_saveProgress());
      unawaited(_flushScoreInBackground());
    } else if (state == AppLifecycleState.resumed &&
        _stage == _FlowStage.playing &&
        !_locked &&
        !_isCompleted) {
      _runTimer(reset: false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _nextTimer?.cancel();
    unawaited(_saveProgress());
    unawaited(_flushScoreInBackground());
    super.dispose();
  }

  Future<int> _resolveProfileId() async {
    if (widget.profileId != null && widget.profileId! > 0) {
      return widget.profileId!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedInt = prefs.getInt('profile_id');
      if (savedInt != null && savedInt > 0) return savedInt;

      final savedStr = prefs.getString('profile_id');
      final parsed = int.tryParse(savedStr ?? '');
      if (parsed != null && parsed > 0) return parsed;
    } catch (_) {}
    return 1;
  }

  Future<void> _bootstrap() async {
    final resolvedId = await _resolveProfileId();
    if (!mounted) return;
    setState(() => _activeProfileId = resolvedId);

    await _loadProgress();
    await _fetchQuestions();
    unawaited(_flushScoreInBackground());
  }

  Future<void> _loadProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;

      if (!mounted) return;
      setState(() {
        _hasStarted = decoded['hasStarted'] == true;
        _isCompleted = decoded['isCompleted'] == true;
        _currentIndex = ((decoded['currentIndex'] as num?)?.toInt()) ?? 0;
        _score = ((decoded['score'] as num?)?.toInt()) ?? 0;
        _correctCount = ((decoded['correctCount'] as num?)?.toInt()) ?? 0;
        _uploadedScore = ((decoded['uploadedScore'] as num?)?.toInt()) ?? 0;
        if (_currentIndex < 0) _currentIndex = 0;
        if (_score < 0) _score = 0;
        if (_uploadedScore < 0) _uploadedScore = 0;
      });
    } catch (_) {}
  }

  Future<void> _saveProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode({
          'hasStarted': _hasStarted,
          'isCompleted': _isCompleted,
          'currentIndex': _currentIndex,
          'score': _score,
          'correctCount': _correctCount,
          'uploadedScore': _uploadedScore,
        }),
      );
    } catch (_) {}
  }

  Future<void> _fetchQuestions() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    try {
      final cleanId = widget.eventId.trim();
      final dynamic filterVal = int.tryParse(cleanId) ?? cleanId;

      final rows = await Supabase.instance.client
          .from('questions')
          .select()
          .eq('event_id', filterVal)
          .order('id', ascending: true);

      final validList = [];
      for (final item in rows) {
        final map = Map<String, dynamic>.from(item);
        final choices = _getChoices(map);
        final title = (map['title']?.toString() ?? '').trim();
        if (title.isNotEmpty && choices.length >= 2) {
          validList.add(map);
        }
      }

      if (!mounted) return;
      setState(() {
        _questions = validList;
        if (_questions.isEmpty) {
          _currentIndex = 0;
        } else if (_currentIndex >= _questions.length) {
          _currentIndex = _questions.length - 1;
        }
        _isLoading = false;
      });
      await _saveProgress();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMsg = 'تعذر تحميل الأسئلة، تأكد من الاتصال بالإنترنت.';
        _isLoading = false;
      });
    }
  }

  Future<void> _flushScoreInBackground() async {
    if (_isSyncing) return;
    final int delta = _score - _uploadedScore;
    if (delta <= 0) return;

    if (mounted) setState(() => _isSyncing = true);
    _isSyncing = true;

    try {
      final client = Supabase.instance.client;
      final row = await client
          .from('profiles')
          .select('points')
          .eq('id', _activeProfileId)
          .maybeSingle();

      if (row == null) return;

      final int currentPoints = ((row['points'] as num?)?.toInt()) ?? 0;
      final int updatedPoints = currentPoints + delta;

      await client
          .from('profiles')
          .update({'points': updatedPoints})
          .eq('id', _activeProfileId);

      _uploadedScore = _score;
      await _saveProgress();
    } catch (e) {
      debugPrint('Score sync error: $e');
    } finally {
      _isSyncing = false;
      if (mounted) setState(() {});
    }
  }

  List<String> _getChoices(Map<String, dynamic> q) {
    dynamic raw = q['choices'];
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        raw = jsonDecode(raw);
      } catch (_) {
        return const [];
      }
    }
    if (raw is! List) return const [];
    return raw
        .where((e) => e != null && e.toString().trim().isNotEmpty)
        .map((e) => e.toString().trim())
        .toList();
  }

  int _getCorrectIndex(Map<String, dynamic> q, int count) {
    if (count <= 0) return 0;
    final raw = ((q['correct_index'] as num?)?.toInt()) ?? 0;
    return raw.clamp(0, count - 1);
  }

  Future<void> _startOrContinue() async {
    if (_questions.isEmpty || _isCompleted) return;
    _hasStarted = true;
    if (_currentIndex < 0 || _currentIndex >= _questions.length) {
      _currentIndex = 0;
    }
    await _saveProgress();

    if (!mounted) return;
    setState(() {
      _stage = _FlowStage.playing;
      _selectedOption = null;
      _locked = false;
      _secondsLeft = _questionSeconds;
    });
    _runTimer(reset: true);
  }

  Future<void> _resetEventForReplay() async {
    _timer?.cancel();
    _nextTimer?.cancel();

    setState(() {
      _stage = _FlowStage.intro;
      _hasStarted = false;
      _isCompleted = false;
      _currentIndex = 0;
      _score = 0;
      _correctCount = 0;
      _uploadedScore = 0;
      _selectedOption = null;
      _locked = false;
      _secondsLeft = _questionSeconds;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
  }

  void _runTimer({required bool reset}) {
    _timer?.cancel();
    _nextTimer?.cancel();

    if (reset) {
      setState(() {
        _secondsLeft = _questionSeconds;
        _selectedOption = null;
        _locked = false;
      });
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _locked || _stage != _FlowStage.playing) {
        timer.cancel();
        return;
      }
      if (_secondsLeft > 1) {
        setState(() => _secondsLeft--);
      } else {
        timer.cancel();
        setState(() {
          _secondsLeft = 0;
          _locked = true;
        });
        _goNext();
      }
    });
  }

  void _onChoiceSelected(int index) {
    if (_locked || _stage != _FlowStage.playing) return;
    if (_currentIndex < 0 || _currentIndex >= _questions.length) return;

    _timer?.cancel();
    final q = _questions[_currentIndex];
    final choices = _getChoices(q);
    final correctIdx = _getCorrectIndex(q, choices.length);
    final isRight = index == correctIdx;

    setState(() {
      _selectedOption = index;
      _locked = true;
      if (isRight) {
        _score += 1;
        _correctCount += 1;
      }
    });

    unawaited(_saveProgress());
    _goNext();
  }

  void _skipCurrentQuestion() {
    if (_locked || _stage != _FlowStage.playing) return;
    _timer?.cancel();
    setState(() {
      _selectedOption = null;
      _locked = true;
    });
    _goNext();
  }

  void _goNext() {
    _nextTimer?.cancel();
    _nextTimer = Timer(const Duration(milliseconds: 750), () async {
      if (!mounted) return;
      final next = _currentIndex + 1;
      if (next < _questions.length) {
        setState(() => _currentIndex = next);
        unawaited(_saveProgress());
        _runTimer(reset: true);
      } else {
        setState(() {
          _isCompleted = true;
          _stage = _FlowStage.result;
        });
        await _saveProgress();
        unawaited(_flushScoreInBackground());
      }
    });
  }

  Future<void> _exitToHome() async {
    _timer?.cancel();
    _nextTimer?.cancel();
    await _saveProgress();
    unawaited(_flushScoreInBackground());
    if (mounted) Navigator.pop(context, true);
  }

  String _ratingText(int score, int total) {
    if (total <= 0) return 'مشارك';
    final ratio = score / total;
    if (ratio >= 0.9) return 'أسطورة GOAT';
    if (ratio >= 0.7) return 'محلل محترف';
    if (ratio >= 0.5) return 'أداء جيد جدًا';
    return 'يحتاج تدريب أكثر';
  }

  Color get _timerColor {
    if (_secondsLeft > 10) return const Color(0xFF22C55E);
    if (_secondsLeft > 5) return Colors.amberAccent;
    return Colors.redAccent;
  }

  Widget _badge(String text, {Color? bg, Color? fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bg ?? _cardDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg ?? Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
      ),
    );
  }

  Widget _smartImage(String? url, {required double height, double radius = 20}) {
    final clean = url?.trim() ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: clean.isEmpty
            ? Container(
                color: _cardDark,
                alignment: Alignment.center,
                child: Icon(
                  Icons.sports_soccer_rounded,
                  size: 54,
                  color: _accentGreen.withValues(alpha: 0.65),
                ),
              )
            : Image.network(
                clean,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.low,
                cacheWidth: 960,
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : Container(
                        color: _cardDark,
                        alignment: Alignment.center,
                        child: const SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: _accentGreen,
                          ),
                        ),
                      ),
                errorBuilder: (_, __, ___) => Container(
                  color: _cardDark,
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.sports_soccer_rounded,
                    size: 50,
                    color: _accentGreen.withValues(alpha: 0.65),
                  ),
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_exitToHome());
      },
      child: Scaffold(
        backgroundColor: _bgDark,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, anim) =>
              FadeTransition(opacity: anim, child: child),
          child: switch (_stage) {
            _FlowStage.intro => _buildIntro(key: const ValueKey('intro')),
            _FlowStage.playing =>
              _buildPlaying(key: const ValueKey('playing')),
            _FlowStage.result => _buildResult(key: const ValueKey('result')),
          },
        ),
      ),
    );
  }

  Widget _buildIntro({required Key key}) {
    return SafeArea(
      key: key,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => unawaited(_exitToHome()),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white),
                ),
                const Spacer(),
                _badge(
                  _isLoading
                      ? 'جاري التحميل...'
                      : '${_questions.length} أسئلة',
                  bg: _brandGreen.withValues(alpha: 0.25),
                  fg: const Color(0xFF6EE775),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardDark,
                  borderRadius: BorderRadius.circular(26),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _smartImage(
                        widget.imageUrl,
                        height: double.infinity,
                        radius: 20,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      widget.eventTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '20 ثانية لكل سؤال • +1 نقطة لكل إجابة صحيحة • صعوبة متدرجة',
                      style: TextStyle(color: Colors.white60, fontSize: 13.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_errorMsg != null) ...[
              Text(
                _errorMsg!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.redAccent, fontSize: 13),
              ),
              const SizedBox(height: 8),
            ],
            if (_isCompleted) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardDark,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  children: [
                    const Text(
                      'تم إكمال الحدث',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'النتيجة: $_score / ${_questions.length}  •  ${_ratingText(_score, _questions.length)}',
                      style: const TextStyle(
                        color: Color(0xFF6EE775),
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.amberAccent,
                  side: BorderSide(
                      color: Colors.amberAccent.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => unawaited(_resetEventForReplay()),
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: const Text(
                  'Replay (Test)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ] else ...[
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _brandGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  onPressed: (_isLoading || _questions.isEmpty)
                      ? null
                      : () => unawaited(_startOrContinue()),
                  child: Text(
                    _isLoading
                        ? 'جاري التجهيز...'
                        : _questions.isEmpty
                            ? 'لا توجد أسئلة متاحة'
                            : (_hasStarted ? 'متابعة' : 'ابدأ الآن'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPlaying({required Key key}) {
    if (_questions.isEmpty ||
        _currentIndex < 0 ||
        _currentIndex >= _questions.length) {
      return const SizedBox.shrink(key: Key('empty_playing'));
    }

    final q = _questions[_currentIndex];
    final title = q['title']?.toString() ?? '';
    final qImg = q['image_url']?.toString();
    final choices = _getChoices(q);
    final correctIdx = _getCorrectIndex(q, choices.length);
    final progress = (_secondsLeft / _questionSeconds).clamp(0.0, 1.0);
    final hasQImg = qImg != null && qImg.trim().isNotEmpty;

    return SafeArea(
      key: key,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => unawaited(_exitToHome()),
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                ),
                _badge('سؤال ${_currentIndex + 1}/${_questions.length}'),
                const SizedBox(width: 8),
                _badge(
                  'النقاط: $_score',
                  bg: _brandGreen.withValues(alpha: 0.25),
                  fg: const Color(0xFF6EE775),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _locked ? null : _skipCurrentQuestion,
                  child: const Text(
                    'تخطي',
                    style: TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 52,
                  height: 52,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 4,
                        backgroundColor: Colors.white12,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(_timerColor),
                      ),
                      Text(
                        '$_secondsLeft',
                        style: TextStyle(
                          color: _timerColor,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: Colors.white12,
                valueColor: AlwaysStoppedAnimation<Color>(_timerColor),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              flex: 5,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _cardDark,
                  borderRadius: BorderRadius.circular(24),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (hasQImg) ...[
                      Expanded(
                        child: _smartImage(
                          qImg,
                          height: double.infinity,
                          radius: 16,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18.5,
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              flex: 4,
              child: ListView.separated(
                itemCount: choices.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final text = choices[index];
                  final isSelected = _selectedOption == index;
                  final isCorrect = index == correctIdx;

                  Color bg = _cardDark;
                  Color border = Colors.white12;

                  if (_locked) {
                    if (isCorrect) {
                      bg = _brandGreen.withValues(alpha: 0.42);
                      border = const Color(0xFF22C55E);
                    } else if (isSelected) {
                      bg = Colors.redAccent.withValues(alpha: 0.25);
                      border = Colors.redAccent;
                    }
                  }

                  return Material(
                    color: bg,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: _locked ? null : () => _onChoiceSelected(index),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: border, width: 1.5),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                text,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (_locked && isCorrect)
                              const Icon(Icons.check_circle_rounded,
                                  color: Color(0xFF4ADE80))
                            else if (_locked && isSelected && !isCorrect)
                              const Icon(Icons.cancel_rounded,
                                  color: Colors.redAccent),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResult({required Key key}) {
    final total = _questions.length;
    final accuracy = total == 0 ? 0 : ((_correctCount / total) * 100).round();

    return SafeArea(
      key: key,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              color: _cardDark,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: _accentGreen.withValues(alpha: 0.35)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: _brandGreen.withValues(alpha: 0.25),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    color: Colors.amber,
                    size: 50,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  widget.eventTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'انتهت الجولة',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  '$_score / $total',
                  style: const TextStyle(
                    color: Color(0xFF6EE775),
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'صحيح: $_correctCount/$total  •  الدقة: $accuracy%',
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: _brandGreen.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    'التقييم: ${_ratingText(_score, total)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _isSyncing
                      ? 'جاري مزامنة النقاط في الخلفية...'
                      : 'تمت مزامنة النقاط',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brandGreen,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () => unawaited(_exitToHome()),
                    child: const Text(
                      'العودة للرئيسية',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}