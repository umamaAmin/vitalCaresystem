import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../services/api_service.dart';

class ElderlyHomeScreen extends StatefulWidget {
  const ElderlyHomeScreen({super.key});

  @override
  State<ElderlyHomeScreen> createState() => _ElderlyHomeScreenState();
}

class _ElderlyHomeScreenState extends State<ElderlyHomeScreen> {
  int? _mood;
  String _name = '';

  Map<String, dynamic>? _vitals;
  bool _vitalsLoaded = false;
  Timer? _timer;
  String? _linkCode;

  static const _moods = ['😃', '🙂', '😐', '😔'];
  static const _moodNames = ['Great', 'Good', 'Okay', 'Not well'];

  @override
  void initState() {
    super.initState();
    _loadName();
    _loadCode();
    _loadVitals();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _loadVitals());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadCode() async {
    try {
      final c = await ApiService.instance.getLinkCode();
      if (mounted) setState(() => _linkCode = c);
    } catch (_) {}
  }

  Future<void> _loadName() async {
    try {
      await ApiService.instance.loadMe();
      if (mounted) setState(() => _name = ApiService.instance.fullName ?? '');
    } on ApiException catch (e) {
      if (e.statusCode == 401) await _logout();
    } catch (_) {}
  }

  Future<void> _loadVitals() async {
    try {
      final v = await ApiService.instance.getLatestVitals();
      if (!mounted) return;
      setState(() {
        _vitals = v;
        _vitalsLoaded = true;
      });
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        _timer?.cancel();
        await _logout();
      }
    } catch (_) {
      // Network error: purani value dikhti rahe.
    }
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h >= 5 && h < 12) return 'Good morning,';
    if (h >= 12 && h < 17) return 'Good afternoon,';
    if (h >= 17 && h < 21) return 'Good evening,';
    return 'Welcome Back, Up late!';
  }

    Future<void> _confirmSos() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send emergency alert?'),
        content: const Text('Your caregiver will be notified right away.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send SOS'),
          ),
        ],
      ),
    );
    if (ok == true) await _sendSos();
  }

  Future<void> _sendSos() async {
    try {
      await ApiService.instance.sendSos();
      if (mounted) showMsg(context, 'Emergency alert sent to your caregiver');
    } on ApiException catch (e) {
      if (mounted) showMsg(context, e.message);
    } catch (_) {
      if (mounted) showMsg(context, 'Could not send alert. Try again.');
    }
  }

  Future<void> _logout() async {
    _timer?.cancel();
    await ApiService.instance.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, Routes.login, (r) => false);
  }

  Color _statusColor(String? s) {
    switch (s) {
      case 'critical':
        return AppColors.red;
      case 'warning':
        return AppColors.amber;
      default:
        return AppColors.green;
    }
  }

  String _statusText(String? s) {
    switch (s) {
      case 'critical':
        return 'Critical';
      case 'warning':
        return 'Warning';
      default:
        return 'Normal';
    }
  }

  Widget _vitalsContent() {
    if (!_vitalsLoaded) {
      return const Text('Loading...',
          style: TextStyle(fontSize: 12, color: AppColors.muted));
    }
    final v = _vitals;
    if (v == null) {
      return const Text('No readings yet. Connect your watch.',
          style: TextStyle(fontSize: 12, color: AppColors.muted));
    }
    final status = v['status'] as String?;
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        _Pill('${v['heart_rate']} bpm'),
        _Pill('SpO2 ${v['spo2']}%'),
        _Pill('${v['temperature']} °C'),
        _Pill(_statusText(status), color: _statusColor(status)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_greeting(),
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w500)),
                      Text(_name.isEmpty ? '...' : _name,
                          style: const TextStyle(
                              fontSize: 28, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'logout') _logout();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'logout', child: Text('Logout')),
                  ],
                  child: const AvatarCircle(size: 54),
                ),
              ],
            ),
            const SizedBox(height: 2),
            const Text('Welcome back — here’s your day at a glance',
                style: TextStyle(fontSize: 13, color: AppColors.muted)),
            const SizedBox(height: 14),

            // Health summary (live from backend)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const AvatarCircle(size: 50, icon: Icons.monitor_heart),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Health Summary',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        const Text('Heart Rate • SpO2 • Temperature',
                            style: TextStyle(
                                fontSize: 12, color: AppColors.muted)),
                        const SizedBox(height: 8),
                        _vitalsContent(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Family link code (with copy button)
            if (_linkCode != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    const AvatarCircle(size: 44, icon: Icons.link),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Family link code',
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.muted)),
                          Text(_linkCode!,
                              style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 4)),
                          const Text('Share this with your caregiver',
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.muted)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy code',
                      icon: const Icon(Icons.copy_rounded,
                          color: AppColors.navy),
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: _linkCode!));
                        if (mounted) showMsg(context, 'Code copied');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Feature cards
            Row(
              children: [
                Expanded(
                  child: _FeatureCard(
                    icon: Icons.medication_outlined,
                    title: 'Medication',
                    subtitle: 'Reminders',
                    onTap: () =>
                        Navigator.pushNamed(context, Routes.medication),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _FeatureCard(
                    icon: Icons.event_outlined,
                    title: 'Appointments',
                    subtitle: 'Upcoming',
                    onTap: () => showMsg(context, 'Appointments (coming soon)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _FeatureCard(
                    icon: Icons.chat_bubble_outline,
                    title: 'Chat with',
                    subtitle: 'Family',
                    onTap: () =>
                        Navigator.pushNamed(context, Routes.communication),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _FeatureCard(
                    icon: Icons.emergency_outlined,
                    title: 'Call',
                    subtitle: 'Ambulance',
                    danger: true,
                    onTap: () => showMsg(context, 'Calling ambulance (demo)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Call caregiver + emergency
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(30),
                    onTap: () =>
                        Navigator.pushNamed(context, Routes.communication),
                    child: Container(
                      height: 56,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Row(
                        children: [
                          AvatarCircle(size: 34, icon: Icons.call),
                          SizedBox(width: 10),
                          Flexible(
                            child: Text('Call Caregiver',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.red,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30)),
                    ),
                    onPressed: _confirmSos,
                    child: const Text('Emergency',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // Mood
            const Text('How are you feeling today?',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const Text('Tap a face to let us know',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(_moods.length, (i) {
                  final selected = _mood == i;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _mood = i);
                      showMsg(context, 'Feeling: ${_moodNames[i]}');
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFFFFE9A8)
                            : const Color(0xFFFFF3D6),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color:
                                selected ? AppColors.navy : Colors.transparent,
                            width: 2),
                      ),
                      child:
                          Text(_moods[i], style: const TextStyle(fontSize: 26)),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 14),
            const Center(
              child: Text('Need help? Contact support • Settings',
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c == null ? AppColors.tint : c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 12,
              fontWeight: c == null ? FontWeight.w400 : FontWeight.w700,
              color: c ?? AppColors.ink)),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final accent = danger ? AppColors.red : AppColors.navy;
    return Material(
      color: danger ? AppColors.redSoft : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 30, color: accent),
              const SizedBox(height: 10),
              Text(title,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: danger ? AppColors.red : AppColors.ink)),
              Row(
                children: [
                  Expanded(
                    child: Text(subtitle,
                        style: TextStyle(
                            fontSize: 12,
                            color: danger ? AppColors.red : AppColors.muted,
                            fontWeight:
                                danger ? FontWeight.w700 : FontWeight.w400)),
                  ),
                  Icon(Icons.arrow_right_alt, color: accent),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}