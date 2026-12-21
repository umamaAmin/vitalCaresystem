import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class CaregiverDashboardScreen extends StatefulWidget {
  const CaregiverDashboardScreen({super.key});

  @override
  State<CaregiverDashboardScreen> createState() =>
      _CaregiverDashboardScreenState();
}

class _CaregiverDashboardScreenState extends State<CaregiverDashboardScreen> {
  final _code = TextEditingController();
  List<Map<String, dynamic>> _elders = [];
  bool _loaded = false;
  bool _linking = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final pending = ApiService.instance.pendingLinkCode;
    if (pending != null) {
      ApiService.instance.pendingLinkCode = null;
      await _link(pending);
    }
    await _load();
    if (!mounted) return;
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _link(String code) async {
    try {
      final msg = await ApiService.instance.joinElder(code);
      if (mounted) showMsg(context, msg);
    } on ApiException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  Future<void> _onLinkPressed() async {
    final c = _code.text.trim();
    if (c.isEmpty) {
      showMsg(context, 'Enter the elder code first');
      return;
    }
    setState(() => _linking = true);
    await _link(c);
    _code.clear();
    await _load();
    if (mounted) setState(() => _linking = false);
  }

  Future<void> _load() async {
    try {
      final list = await ApiService.instance.getLinkedElders();
      if (!mounted) return;
      setState(() {
        _elders = list;
        _loaded = true;
      });
    } on ApiException catch (e) {
      if (e.statusCode == 401) await _logout();
    } catch (_) {}
  }

  Future<void> _logout() async {
    _timer?.cancel();
    await ApiService.instance.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, Routes.login, (r) => false);
  }

  Color _color(String? s) {
    switch (s) {
      case 'critical':
        return AppColors.red;
      case 'warning':
        return AppColors.amber;
      default:
        return AppColors.green;
    }
  }

  String _time(dynamic iso) {
    final s = iso.toString();
    return s.length >= 16 ? s.substring(0, 16).replaceFirst('T', ' ') : s;
  }

  Widget _chip(String text, {Color? color}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color == null ? AppColors.tint : color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 12,
                fontWeight: color == null ? FontWeight.w400 : FontWeight.w700,
                color: color ?? AppColors.ink)),
      );

  Widget _alertRow(Map<String, dynamic> a) {
    final isSos = a['type'] == 'sos';
    final c = isSos || a['severity'] == 'critical'
        ? AppColors.red
        : AppColors.amber;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(isSos ? Icons.emergency : Icons.warning_amber_rounded,
              size: 18, color: c),
          const SizedBox(width: 8),
          Expanded(
            child: Text('${a['message']}',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSos ? FontWeight.w700 : FontWeight.w400,
                    color: isSos ? AppColors.red : AppColors.ink)),
          ),
          Text(_time(a['created_at']),
              style: const TextStyle(fontSize: 10, color: AppColors.muted)),
        ],
      ),
    );
  }

  Widget _elderCard(Map<String, dynamic> e) {
    final v = e['latest'] as Map<String, dynamic>?;
    final alerts = (e['recent_alerts'] as List)
        .map((x) => Map<String, dynamic>.from(x as Map))
        .toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AvatarCircle(size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Text('${e['full_name']}',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (v == null)
            const Text('No readings yet',
                style: TextStyle(fontSize: 12, color: AppColors.muted))
          else
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _chip('${v['heart_rate']} bpm'),
                _chip('SpO2 ${v['spo2']}%'),
                _chip('${v['temperature']} °C'),
                _chip('${v['status']}'.toUpperCase(),
                    color: _color(v['status'] as String?)),
              ],
            ),
          const SizedBox(height: 12),
          const Text('Recent alerts',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          if (alerts.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('No alerts',
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
            )
          else
            ...alerts.map(_alertRow),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Caregiver Dashboard',
                      style: TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w800)),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'logout') _logout();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'logout', child: Text('Logout')),
                  ],
                  child: const AvatarCircle(size: 48),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.tint,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                      child: AppField(
                          hint: 'Enter elder code', controller: _code)),
                  const SizedBox(width: 10),
                  SmallButton(
                    label: _linking ? '...' : 'Link',
                    onPressed: _linking ? () {} : _onLinkPressed,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!_loaded)
              const Center(child: CircularProgressIndicator())
            else if (_elders.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                      'No elders linked yet. Enter the code shown on the elder\'s Home screen.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted)),
                ),
              )
            else
              ..._elders.map(_elderCard),
          ],
        ),
      ),
    );
  }
}