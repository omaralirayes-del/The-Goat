import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'login.dart';

class Profile extends StatefulWidget {
  final int? profileId;

  const Profile({
    super.key,
    this.profileId,
  });

  @override
  State<Profile> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<Profile> {
  static const Color _bgDark = Color(0xFF070B08);
  static const Color _surfaceDark = Color(0xFF0F1711);
  static const Color _cardDark = Color(0xFF152118);
  static const Color _brandGreen = Color(0xFF026806);
  static const Color _brightGreen = Color(0xFF22C55E);
  static const Color _softGreen = Color(0xFF86EFAC);
  static const Color _gold = Color(0xFFFACC15);

  static const String _supportPhone = '01130237474';

  Map<String, dynamic>? _profile;
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isOpeningSupport = false;
  bool _isLoggingOut = false;
  bool _isDisposed = false;
  String? _errorMsg;
  String? _feedbackMsg;
  bool _feedbackIsError = false;
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    unawaited(_loadProfile(showFullLoader: true));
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

  void _setFeedback(String message, {bool isError = false}) {
    if (_isDisposed || !mounted) return;
    setState(() {
      _feedbackMsg = message;
      _feedbackIsError = isError;
    });
  }

  Future? _queryProfile() async {
    final client = Supabase.instance.client;

    if (widget.profileId != null && widget.profileId! > 0) {
      final byId = await client
          .from('profiles')
          .select('id, username, points, image_url')
          .eq('id', widget.profileId!)
          .maybeSingle();
      if (byId != null) return Map<String, dynamic>.from(byId);
    }

    final user = client.auth.currentUser;
    if (user != null) {
      final email = user.email?.trim();
      if (email != null && email.isNotEmpty) {
        try {
          final byEmail = await client
              .from('profiles')
              .select('id, username, points, image_url')
              .eq('email', email)
              .maybeSingle();
          if (byEmail != null) return Map<String, dynamic>.from(byEmail);
        } catch (_) {}
      }

      try {
        final byUserId = await client
            .from('profiles')
            .select('id, username, points, image_url')
            .eq('user_id', user.id)
            .maybeSingle();
        if (byUserId != null) return Map<String, dynamic>.from(byUserId);
      } catch (_) {}
    }

    final rows = await client
        .from('profiles')
        .select('id, username, points, image_url')
        .order('id', ascending: true)
        .limit(1);

    if (rows.isNotEmpty) {
      return Map<String, dynamic>.from(rows.first);
    }
    return null;
  }

  Future<void> _loadProfile({bool showFullLoader = false}) async {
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
      final row = await _queryProfile();
      if (_isDisposed || !mounted) return;
      setState(() {
        _profile = row;
        _isLoading = false;
        _isRefreshing = false;
      });
    } catch (_) {
      if (_isDisposed || !mounted) return;
      setState(() {
        _errorMsg = 'تعذر تحميل بيانات حسابك الآن، جرّب التحديث.';
        _isLoading = false;
        _isRefreshing = false;
      });
    }
  }

  void _subscribeRealtime() {
    if (_isDisposed || !mounted) return;
    final client = Supabase.instance.client;
    final channel = client
        .channel('public:profiles:profile_no_edit')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'profiles',
          callback: (_) {
            if (_isDisposed || !mounted) return;
            unawaited(_loadProfile(showFullLoader: false));
          },
        );

    channel.subscribe((_, __) {});
    _channel = channel;
  }

  String _normalizeWhatsappPhone(String rawPhone) {
    final digitsOnly = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.startsWith('20')) return digitsOnly;
    if (digitsOnly.startsWith('0')) {
      return '20${digitsOnly.substring(1)}';
    }
    return '20$digitsOnly';
  }

  Future<void> _openWhatsAppSupport() async {
    if (_isDisposed || !mounted || _isOpeningSupport) return;

    setState(() {
      _isOpeningSupport = true;
      _feedbackMsg = null;
    });

    try {
      final phone = _normalizeWhatsappPhone(_supportPhone);
      final encodedText = Uri.encodeComponent(
        'مرحبًا بالدعم الفني لتطبيق GOAT، أحتاج مساعدة بخصوص حسابي.',
      );
      final whatsappAppUri =
          Uri.parse('whatsapp://send?phone=$phone&text=$encodedText');
      final whatsappWebUri = Uri.parse('https://wa.me/$phone?text=$encodedText');

      bool launched = false;
      if (await canLaunchUrl(whatsappAppUri)) {
        launched = await launchUrl(
          whatsappAppUri,
          mode: LaunchMode.externalApplication,
        );
      }
      if (!launched) {
        launched = await launchUrl(
          whatsappWebUri,
          mode: LaunchMode.externalApplication,
        );
      }

      if (_isDisposed || !mounted) return;
      if (!launched) {
        _setFeedback(
          'تعذر فتح واتساب تلقائيًا، تواصل على الرقم $_supportPhone.',
          isError: true,
        );
      }
    } catch (_) {
      if (_isDisposed || !mounted) return;
      _setFeedback(
        'تعذر فتح واتساب الآن، تواصل على الرقم $_supportPhone.',
        isError: true,
      );
    } finally {
      if (!_isDisposed && mounted) {
        setState(() => _isOpeningSupport = false);
      }
    }
  }

  Future<bool> _askLogoutConfirmation() async {
    if (_isDisposed || !mounted) return false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Dialog(
            backgroundColor: _surfaceDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.35)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.logout_rounded,
                          color: Colors.redAccent,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'تأكيد تسجيل الخروج',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'هل أنت متأكد أنك تريد تسجيل الخروج والانتقال إلى صفحة تسجيل الدخول؟',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.of(dialogContext).pop(false),
                          child: Container(
                            height: 42,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _cardDark,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: const Text(
                              'لا، ابقَ',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.of(dialogContext).pop(true),
                          child: Container(
                            height: 42,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.redAccent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'نعم، خروج',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    return result == true;
  }

  Future<void> _logout() async {
    if (_isDisposed || !mounted || _isLoggingOut) return;

    final confirmed = await _askLogoutConfirmation();
    if (!confirmed || _isDisposed || !mounted) return;

    setState(() {
      _isLoggingOut = true;
      _feedbackMsg = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('activated', false);

      try {
        await Supabase.instance.client.auth.signOut();
      } catch (_) {}

      if (_isDisposed || !mounted) return;

      await Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const Login()),
        (route) => false,
      );
    } catch (_) {
      if (_isDisposed || !mounted) return;
      _setFeedback('حدث خطأ أثناء تسجيل الخروج، حاول مرة أخرى.', isError: true);
    } finally {
      if (!_isDisposed && mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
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
              border: Border.all(color: _brightGreen.withValues(alpha: 0.45)),
            ),
            child: const Icon(
              Icons.account_circle_rounded,
              color: _softGreen,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'حسابي الشخصي',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
                Text(
                  'بيانات الحساب، الدعم الفني وتسجيل الخروج',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _isRefreshing
                ? null
                : () => unawaited(_loadProfile(showFullLoader: false)),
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
                      width: 16,
                      height: 16,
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

  Widget _buildPersonalCard() {
    final profileId = _toInt(_profile?['id'], fallback: widget.profileId ?? 0);
    final savedName = _profile?['username']?.toString().trim() ?? '';
    final displayName = savedName.isNotEmpty
        ? savedName
        : (profileId > 0 ? 'لاعب #$profileId' : 'حسابك الشخصي');
    final points = _toInt(_profile?['points']);
    final imgUrl = _profile?['image_url']?.toString().trim() ?? '';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _brandGreen.withValues(alpha: 0.42),
            _cardDark,
            _surfaceDark,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _brightGreen.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _gold, width: 2),
                  color: _bgDark,
                ),
                child: ClipOval(
                  child: imgUrl.isNotEmpty
                      ? Image.network(
                          imgUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.person_rounded,
                            color: Colors.white70,
                            size: 32,
                          ),
                        )
                      : const Icon(
                          Icons.person_rounded,
                          color: Colors.white70,
                          size: 32,
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        height: 1.25,
                      ),
                    ),
                    if (profileId > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        'رقم الحساب: #$profileId',
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _bgDark.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _gold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.stars_rounded,
                    color: _gold,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'رصيد نقاطك الحالي',
                        style: TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$points نقطة',
                        style: const TextStyle(
                          color: _softGreen,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSupportCard() {
    return GestureDetector(
      onTap: _isOpeningSupport ? null : () => unawaited(_openWhatsAppSupport()),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: _surfaceDark,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _brightGreen.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _brandGreen.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _brightGreen.withValues(alpha: 0.45)),
              ),
              child: _isOpeningSupport
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _softGreen,
                      ),
                    )
                  : const Icon(
                      Icons.support_agent_rounded,
                      color: _softGreen,
                      size: 22,
                    ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الدعم الفني عبر واتساب',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'تواصل معنا مباشرة على $_supportPhone',
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: _brightGreen,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Text(
                'مراسلة',
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoutButton() {
    return GestureDetector(
      onTap: _isLoggingOut ? null : () => unawaited(_logout()),
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.45)),
        ),
        child: _isLoggingOut
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.redAccent,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.logout_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'تسجيل الخروج',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildFeedbackBanner() {
    if (_feedbackMsg == null) return const SizedBox.shrink();
    final color = _feedbackIsError ? Colors.redAccent : _softGreen;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(
            _feedbackIsError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _feedbackMsg!,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        color: _bgDark,
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: _brightGreen),
                      )
                    : _errorMsg != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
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
                                      _loadProfile(showFullLoader: true),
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
                                        'إعادة المحاولة',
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
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
                            children: [
                              _buildFeedbackBanner(),
                              _buildPersonalCard(),
                              const SizedBox(height: 12),
                              _buildSupportCard(),
                              const SizedBox(height: 14),
                              _buildLogoutButton(),
                            ],
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}