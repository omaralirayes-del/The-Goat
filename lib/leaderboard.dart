import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LeaderboardScreen extends StatefulWidget {
  final int? currentProfileId;

  const LeaderboardScreen({
    super.key,
    this.currentProfileId,
  });

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  static const Color _bgDark = Color(0xFF070B08);
  static const Color _surfaceDark = Color(0xFF0F1711);
  static const Color _cardDark = Color(0xFF152018);
  static const Color _brandGreen = Color(0xFF026806);
  static const Color _brightGreen = Color(0xFF22C55E);
  static const Color _softGreen = Color(0xFF86EFAC);
  static const Color _gold = Color(0xFFFACC15);
  static const Color _silver = Color(0xFFE5E7EB);
  static const Color _bronze = Color(0xFFF59E0B);

  List _players = [];
  int? _resolvedProfileId;
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isLive = false;
  bool _isDisposed = false;
  String? _errorMsg;
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _resolvedProfileId = widget.currentProfileId;
    unawaited(_bootstrap());
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _isDisposed = true;
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    super.dispose();
  }

  int _toInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  /// يحدد رقم الحساب مباشرة من Supabase (أو من widget.currentProfileId إذا تم تمريره)
  Future<void> _resolveProfileFromSupabase() async {
    if (widget.currentProfileId != null && widget.currentProfileId! > 0) {
      _resolvedProfileId = widget.currentProfileId;
      return;
    }

    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;

    try {
      Map<String, dynamic>? row;

      final email = user.email?.trim();
      if (email != null && email.isNotEmpty) {
        row = await client
            .from('profiles')
            .select('id')
            .eq('email', email)
            .maybeSingle();
      }

      if (row == null) {
        row = await client
            .from('profiles')
            .select('id')
            .eq('user_id', user.id)
            .maybeSingle();
      }

      final id = _toInt(row?['id'], fallback: -1);
      if (id > 0) {
        _resolvedProfileId = id;
      }
    } catch (_) {
      // في حال عدم وجود أعمدة email أو user_id في الجدول يتم التجاهل بأمان
    }
  }

  Future<void> _bootstrap() async {
    await _resolveProfileFromSupabase();
    await _loadLeaderboard(showFullLoader: true);
  }

  List _sortPlayers(List<dynamic> rawRows) {
    final list = rawRows.map((e) => Map<String, dynamic>.from(e)).toList();
    list.sort((a, b) {
      final pointsA = _toInt(a['points']);
      final pointsB = _toInt(b['points']);
      if (pointsA != pointsB) {
        return pointsB.compareTo(pointsA);
      }
      final idA = _toInt(a['id'], fallback: 999999999);
      final idB = _toInt(b['id'], fallback: 999999999);
      return idA.compareTo(idB);
    });
    return list;
  }

  Future<void> _loadLeaderboard({bool showFullLoader = false}) async {
    if (_isDisposed || !mounted) return;
    setState(() {
      if (showFullLoader) {
        _isLoading = true;
      } else {
        _isRefreshing = true;
      }
      _errorMsg = null;
    });

    try {
      if (_resolvedProfileId == null) {
        await _resolveProfileFromSupabase();
      }

      final rows = await Supabase.instance.client
          .from('profiles')
          .select('id, username, points, image_url')
          .order('points', ascending: false)
          .order('id', ascending: true);

      if (_isDisposed || !mounted) return;
      setState(() {
        _players = _sortPlayers(rows);
        _isLoading = false;
        _isRefreshing = false;
      });
    } catch (_) {
      if (_isDisposed || !mounted) return;
      setState(() {
        _errorMsg = 'Unable to load standings. Tap refresh to try again.';
        _isLoading = false;
        _isRefreshing = false;
      });
    }
  }

  void _subscribeRealtime() {
    if (_isDisposed || !mounted) return;
    final client = Supabase.instance.client;
    final channel = client
        .channel('public:profiles:leaderboard_en_ar_rewards')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'profiles',
          callback: (_) {
            if (_isDisposed || !mounted) return;
            unawaited(_loadLeaderboard(showFullLoader: false));
          },
        );

    channel.subscribe((status, _) {
      if (_isDisposed || !mounted) return;
      setState(() {
        _isLive = status == RealtimeSubscribeStatus.subscribed;
      });
    });

    _channel = channel;
  }

  /// نافذة تفاصيل الجوائز باللغة العربية كما طُلبت
  void _openRewardsDialog() {
    if (_isDisposed || !mounted) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Dialog(
            backgroundColor: _surfaceDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: _gold.withValues(alpha: 0.3)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.emoji_events_rounded,
                        color: _gold,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'تفاصيل جوائز أول 3 مراكز',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(dialogContext),
                        child: Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white70,
                            size: 17,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _arabicRewardItem(
                    rank: '#1',
                    title: 'المركز الأول',
                    reward: '100 ج',
                    description: 'يحصل صاحب أعلى رصيد نقاط على جائزة 100 ج.',
                    color: _gold,
                  ),
                  const SizedBox(height: 8),
                  _arabicRewardItem(
                    rank: '#2',
                    title: 'المركز الثاني',
                    reward: '50 ج',
                    description: 'يحصل صاحب المركز الثاني على جائزة 50 ج.',
                    color: _silver,
                  ),
                  const SizedBox(height: 8),
                  _arabicRewardItem(
                    rank: '#3',
                    title: 'المركز الثالث',
                    reward: '30 ج',
                    description: 'يحصل صاحب المركز الثالث على جائزة 30 ج.',
                    color: _bronze,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'عند تساوي النقاط بين متسابقين يتم الترتيب حسب الأسبقية في الترتيب.',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _arabicRewardItem({
    required String rank,
    required String title,
    required String reward,
    required String description,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _cardDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Text(
              rank,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    height: 1.3,
                  ),
                ),
                Text(
                  description,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              reward,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _rankColor(int index) {
    if (index == 0) return _gold;
    if (index == 1) return _silver;
    if (index == 2) return _bronze;
    return Colors.white70;
  }

  String? _prizeLabel(int index) {
    if (index == 0) return '100 ج';
    if (index == 1) return '50 ج';
    if (index == 2) return '30 ج';
    return null;
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: _surfaceDark,
        border: Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _brandGreen.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: _brightGreen.withValues(alpha: 0.4)),
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              color: _softGreen,
              size: 19,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GOAT Leaderboard',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                Text(
                  'Live season rankings',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: _isLive
                  ? _brandGreen.withValues(alpha: 0.32)
                  : Colors.white10,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _isLive
                    ? _brightGreen.withValues(alpha: 0.7)
                    : Colors.white24,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.circle,
                  size: 7.5,
                  color: _isLive ? _brightGreen : Colors.white54,
                ),
                const SizedBox(width: 5),
                Text(
                  _isLive ? 'LIVE' : 'SYNC',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _isRefreshing
                ? null
                : () => unawaited(_loadLeaderboard(showFullLoader: false)),
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _cardDark,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Colors.white12),
              ),
              child: _isRefreshing
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _softGreen,
                      ),
                    )
                  : const Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsAndRewardsStrip() {
    final totalPlayers = _players.length;
    final topPoints = _players.isNotEmpty ? _toInt(_players.first['points']) : 0;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _statBox(
                label: 'PLAYERS',
                value: '$totalPlayers',
                icon: Icons.groups_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statBox(
                label: 'TOP SCORE',
                value: '$topPoints PTS',
                icon: Icons.bolt_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _brandGreen.withValues(alpha: 0.28),
                _cardDark,
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _gold.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.workspace_premium_rounded, color: _gold, size: 19),
              const SizedBox(width: 8),
              const Expanded(
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    'جوائز المراكز الثلاثة: الأول 100 ج • الثاني 50 ج • الثالث 30 ج',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _openRewardsDialog,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _gold,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Directionality(
                    textDirection: TextDirection.rtl,
                    child: Text(
                      'التفاصيل',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statBox({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _cardDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Icon(icon, color: _softGreen, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  
  Widget _buildPlayerRow(int index) {
    final player = _players[index];
    final id = _toInt(player['id']);
    final username =
        (player['username']?.toString().trim().isNotEmpty ?? false)
            ? player['username'].toString().trim()
            : 'Player #$id';
    final points = _toInt(player['points']);
    final imgUrl = player['image_url']?.toString().trim();
    final isMe = _resolvedProfileId != null && _resolvedProfileId == id;
    final rankColor = _rankColor(index);
    final prize = _prizeLabel(index);

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: isMe ? _brandGreen.withValues(alpha: 0.24) : _cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMe
              ? _brightGreen
              : (index < 3 ? rankColor.withValues(alpha: 0.35) : Colors.white10),
          width: isMe ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '#${index + 1}',
              style: TextStyle(
                color: rankColor,
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          CircleAvatar(
            radius: 19,
            backgroundColor: Colors.white10,
            backgroundImage:
                (imgUrl != null && imgUrl.isNotEmpty) ? NetworkImage(imgUrl) : null,
            child: (imgUrl == null || imgUrl.isEmpty)
                ? const Icon(Icons.person_rounded, color: Colors.white70, size: 20)
                : null,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: _brandGreen,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: const Text(
                      'YOU',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (prize != null) ...[
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: rankColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Text(
                  prize,
                  style: TextStyle(
                    color: rankColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _bgDark,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: Colors.white12),
            ),
            child: Text(
              '$points PTS',
              style: const TextStyle(
                color: _softGreen,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _bgDark,
      child: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                children: [
                  _buildStatsAndRewardsStrip(),
                  const SizedBox(height: 12),
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: CircularProgressIndicator(color: _brightGreen),
                      ),
                    )
                  else if (_errorMsg != null)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Column(
                          children: [
                            Text(
                              _errorMsg!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 12),
                            GestureDetector(
                              onTap: () => unawaited(
                                _loadLeaderboard(showFullLoader: true),
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: _brandGreen,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'Retry',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (_players.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 36),
                        child: Text(
                          'No players ranked yet.',
                          style: TextStyle(color: Colors.white60),
                        ),
                      ),
                    )
                  else
                    ...List.generate(_players.length, _buildPlayerRow),
                ],
              ),
            ),
            
          ],
        ),
      ),
    );
  }
}