import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../routes.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _controllers = List.generate(4, (_) => TextEditingController());
  final _nodes = List.generate(4, (_) => FocusNode());
  bool _loading = false;

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  Future<void> _next() async {
    final code = _controllers.map((c) => c.text).join();
    if (code.length < 4) {
      showMsg(context, 'Enter the 4 digit code');
      return;
    }
    setState(() => _loading = true);
    try {
      final role = await ApiService.instance.verifyOtp(code);
      if (!mounted) return;
      final String next;
      if (role == 'elderly') {
        next = Routes.profile;
      } else if (role == 'caregiver') {
        next = Routes.caregiverHome;
      } else {
        next = Routes.home;
      }
      Navigator.pushNamedAndRemoveUntil(context, next, (r) => false);
    } on ApiException catch (e) {
      if (mounted) showMsg(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    try {
      await ApiService.instance.resendOtp();
      if (!mounted) return;
      setState(() {});
      showMsg(context, 'OTP sent again');
    } on ApiException catch (e) {
      if (mounted) showMsg(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final devOtp = ApiService.instance.pendingDevOtp;
    return GradientScaffold(
      child: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 40),
            const Text('Verify Your\nAccount',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            const SizedBox(height: 24),
            const Text('Enter the digit code sent to your number\nor email',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 14)),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (i) {
                return Container(
                  width: 52,
                  height: 52,
                  margin: const EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.fieldBorder),
                  ),
                  child: TextField(
                    controller: _controllers[i],
                    focusNode: _nodes[i],
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    maxLength: 1,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w700),
                    decoration: const InputDecoration(
                        counterText: '', border: InputBorder.none),
                    onChanged: (v) {
                      if (v.isNotEmpty && i < 3) _nodes[i + 1].requestFocus();
                      if (v.isEmpty && i > 0) _nodes[i - 1].requestFocus();
                    },
                  ),
                );
              }),
            ),
            const SizedBox(height: 18),
            if (devOtp != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4D6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('Dev OTP: $devOtp  (SMS abhi nahi jata)',
                    style: const TextStyle(fontSize: 13)),
              ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: _resend,
              child: const Text('Resend OTP'),
            ),
            const SizedBox(height: 70),
            PrimaryButton(
              label: _loading ? 'Please wait...' : 'Next',
              onPressed: _loading ? null : _next,
            ),
          ],
        ),
      ),
    );
  }
}