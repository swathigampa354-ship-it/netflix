import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:netflix/constant.dart';
import 'package:netflix/controllers/home_controller.dart';
import 'package:netflix/services/config_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// First-launch onboarding and editable credential settings
/// (TMDB API key + backend URL), validated live before saving.
class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  final TextEditingController _keyController = TextEditingController();
  final TextEditingController _backendController = TextEditingController();

  bool _obscureKey = true;
  bool _busy = false;
  String? _error;
  late final bool _isEdit;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    _isEdit = args is Map && args['edit'] == true && ConfigService.isConfigured;
    _keyController.text = ConfigService.tmdbKey;
    _backendController.text = ConfigService.isConfigured
        ? ConfigService.backendUrl
        : ConfigService.defaultBackendUrl;
  }

  @override
  void dispose() {
    _keyController.dispose();
    _backendController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });

    final key = _keyController.text.trim();
    final backend = _backendController.text.trim();

    final keyError = await ConfigService.validateTmdbKey(key);
    if (keyError != null) {
      if (mounted) {
        setState(() {
          _error = keyError;
          _busy = false;
        });
      }
      return;
    }

    final backendError = await ConfigService.validateBackend(backend, key);
    if (backendError != null) {
      if (mounted) {
        setState(() {
          _error = backendError;
          _busy = false;
        });
      }
      return;
    }

    await ConfigService.save(key: key, backend: backend);
    if (!mounted) return;
    setState(() => _busy = false);

    if (_isEdit) {
      Get.back();
      Get.snackbar(
        'Settings',
        'Credentials saved. Content will refresh with the new settings.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: primaryColor,
        colorText: Colors.white,
        margin: const EdgeInsets.all(10),
      );
      if (Get.isRegistered<HomeController>()) {
        try {
          await HomeController.instance.getData();
        } catch (_) {}
      }
    } else {
      Get.offAllNamed('/root');
    }
  }

  InputDecoration _decoration(String label, String hint) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: Colors.white.withOpacity(0.6)),
      hintText: hint,
      hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.25)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: primaryColor),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Image.asset('assets/images/netflix_logo.png', width: 130),
                const SizedBox(height: 24),
                Text(
                  _isEdit ? 'API Settings' : 'Welcome',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _isEdit
                      ? 'Update your TMDB key or backend URL.'
                      : 'Enter your API credentials to start watching.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.6),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 28),
                TextField(
                  controller: _keyController,
                  obscureText: _obscureKey,
                  style: const TextStyle(color: Colors.white),
                  decoration: _decoration(
                    'TMDB API Key',
                    '32-character key or read access token',
                  ).copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureKey ? Icons.visibility_off : Icons.visibility,
                        color: Colors.white54,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscureKey = !_obscureKey),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
                    onTap: () => launchUrl(
                      Uri.parse('https://www.themoviedb.org/settings/api'),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: Text(
                      'Get a free key at themoviedb.org \u2192',
                      style: TextStyle(
                        color: primaryColor,
                        fontSize: 13,
                        decoration: TextDecoration.underline,
                        decorationColor: primaryColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _backendController,
                  keyboardType: TextInputType.url,
                  style: const TextStyle(color: Colors.white),
                  decoration: _decoration(
                    'Backend URL',
                    'https://your-backend.vercel.app/api',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.red.withOpacity(0.5)),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _busy ? null : _submit,
                  style: defaultButton,
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isEdit ? 'Save Changes' : 'Validate & Continue'),
                ),
                const SizedBox(height: 16),
                Text(
                  'Your key is validated live and stored securely on this device.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.4),
                    fontSize: 12,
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
