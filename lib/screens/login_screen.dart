import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.canClose = false});
  final bool canClose;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _server = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _server.dispose();
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    final server = Account.normalizeServer(_server.text);
    final user = _user.text.trim();
    final acc = Account(
      name: _name.text.trim().isEmpty ? user : _name.text.trim(),
      server: server,
      username: user,
      password: _pass.text,
    );
    final state = context.read<AppState>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await state.signIn(acc);
      if (mounted && widget.canClose) Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fill(Account a) {
    setState(() {
      _name.text = a.name;
      _server.text = a.server;
      _user.text = a.username;
      _pass.text = a.password;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final saved = state.accounts;
    return Scaffold(
      body: Stack(
        children: [
          // Soft colour glows behind the form.
          PositionedDirectional(
            top: -140,
            start: -120,
            child: _Glow(color: C.violet.withAlpha(110), size: 380),
          ),
          PositionedDirectional(
            bottom: -160,
            end: -140,
            child: _Glow(color: C.pink.withAlpha(80), size: 420),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight - 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: FadeIn(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: _LangToggle(),
                            ),
                            const SizedBox(height: 8),
                            const Center(child: LogoMark(size: 84)),
                            const SizedBox(height: 18),
                            const Text(
                              'StreamX',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.tr('login_sub'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: C.muted),
                            ),
                            const SizedBox(height: 26),
                            Form(
                              key: _form,
                              child: Column(
                                children: [
                                  TextFormField(
                                    controller: _name,
                                    textInputAction: TextInputAction.next,
                                    decoration: InputDecoration(
                                      labelText: context.tr('account_name'),
                                      prefixIcon: const Icon(Icons.badge_outlined, color: C.muted),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _server,
                                    keyboardType: TextInputType.url,
                                    textDirection: TextDirection.ltr,
                                    textInputAction: TextInputAction.next,
                                    autocorrect: false,
                                    decoration: InputDecoration(
                                      labelText: context.tr('server_url'),
                                      hintText: context.tr('server_hint'),
                                      prefixIcon: const Icon(Icons.dns_outlined, color: C.muted),
                                    ),
                                    validator: (v) {
                                      if (v == null || v.trim().isEmpty) return context.tr('required');
                                      return Account.normalizeServer(v).isEmpty ? context.tr('invalid_server') : null;
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _user,
                                    textDirection: TextDirection.ltr,
                                    textInputAction: TextInputAction.next,
                                    autocorrect: false,
                                    enableSuggestions: false,
                                    decoration: InputDecoration(
                                      labelText: context.tr('username'),
                                      prefixIcon: const Icon(Icons.person_outline_rounded, color: C.muted),
                                    ),
                                    validator: (v) => (v == null || v.trim().isEmpty) ? context.tr('required') : null,
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _pass,
                                    obscureText: _hide,
                                    textDirection: TextDirection.ltr,
                                    autocorrect: false,
                                    enableSuggestions: false,
                                    onFieldSubmitted: (_) => _submit(),
                                    decoration: InputDecoration(
                                      labelText: context.tr('password'),
                                      prefixIcon: const Icon(Icons.lock_outline_rounded, color: C.muted),
                                      suffixIcon: IconButton(
                                        onPressed: () => setState(() => _hide = !_hide),
                                        icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: C.muted),
                                      ),
                                    ),
                                    validator: (v) => (v == null || v.isEmpty) ? context.tr('required') : null,
                                  ),
                                ],
                              ),
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut,
                              child: _error == null
                                  ? const SizedBox(width: double.infinity)
                                  : Padding(
                                      padding: const EdgeInsets.only(top: 14),
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: C.live.withAlpha(28),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: C.live.withAlpha(120)),
                                        ),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Icon(Icons.error_outline_rounded, color: C.live, size: 20),
                                            const SizedBox(width: 10),
                                            Expanded(child: Text(_error!, style: const TextStyle(fontSize: 13, height: 1.4))),
                                          ],
                                        ),
                                      ),
                                    ),
                            ),
                            const SizedBox(height: 20),
                            GradientButton(label: context.tr('sign_in'), expand: true, loading: _busy, onTap: _submit),
                            if (saved.isNotEmpty) ...[
                              const SizedBox(height: 28),
                              Text(context.tr('saved_accounts'), style: const TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 10),
                              for (final a in saved)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: _SavedTile(
                                    account: a,
                                    onTap: () => _fill(a),
                                    onRemove: () => context.read<AppState>().removeAccount(a),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withAlpha(0)]),
        ),
      ),
    );
  }
}

class _SavedTile extends StatelessWidget {
  const _SavedTile({required this.account, required this.onTap, required this.onRemove});
  final Account account;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: Container(
        padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
        height: 60,
        decoration: BoxDecoration(color: C.panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
        child: Row(
          children: [
            const Icon(Icons.account_circle_outlined, color: C.violet),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(account.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(account.host, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 12)),
                ],
              ),
            ),
            IconButton(onPressed: onRemove, icon: const Icon(Icons.close_rounded, color: C.muted, size: 20)),
          ],
        ),
      ),
    );
  }
}

class _LangToggle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ar = context.isAr;
    return Pressable(
      onTap: () => context.read<AppState>().setLocale(Locale(ar ? 'en' : 'ar')),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: C.panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: C.line)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language_rounded, size: 18, color: C.muted),
            const SizedBox(width: 6),
            Text(ar ? 'English' : 'العربية', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
