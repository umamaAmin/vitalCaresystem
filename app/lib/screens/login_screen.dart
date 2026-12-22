import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _contact = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _contact.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_contact.text.trim().isEmpty || _password.text.isEmpty) {
      showMsg(context, 'Enter your email/phone and password');
      return;
    }
    setState(() => _loading = true);
    try {
      final role = await ApiService.instance.login(_contact.text, _password.text);
      if (!mounted) return;
      final next =
          role == 'caregiver' ? Routes.caregiverHome : Routes.home;
      Navigator.pushNamedAndRemoveUntil(context, next, (r) => false);
    } on ApiException catch (e) {
      if (e.statusCode == 403) {
        // Account verified nahi: OTP dobara bhejo aur OTP screen kholo.
        try {
          await ApiService.instance.startVerification(_contact.text);
          if (!mounted) return;
          showMsg(context, 'Please verify your account first');
          Navigator.pushNamed(context, Routes.otp);
        } on ApiException catch (e2) {
          if (mounted) showMsg(context, e2.message);
        }
      } else if (mounted) {
        showMsg(context, e.message);
      }
    } catch (e) {
      if (mounted) showMsg(context, 'Login failed: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 60),
            const Text('Welcome Back',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            const SizedBox(height: 48),
            AppField(
                hint: 'Email or Phone Number',
                controller: _contact,
                keyboardType: TextInputType.emailAddress),
            const SizedBox(height: 16),
            AppField(hint: 'Password', controller: _password, obscure: true),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () =>
                    showMsg(context, 'Forgot password (coming soon)'),
                child: const Text('Forgot Password?',
                    style: TextStyle(fontSize: 13)),
              ),
            ),
            const SizedBox(height: 8),
            PrimaryButton(
              label: _loading ? 'Please wait...' : 'Login',
              height: 58,
              onPressed: _loading ? null : _login,
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Not your Role?'),
                GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.role),
                  child: const Text(' Switch',
                      style: TextStyle(color: AppColors.navy)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("Don't have an account?"),
                GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.role),
                  child: const Text(' Register',
                      style: TextStyle(
                          color: AppColors.navy, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}