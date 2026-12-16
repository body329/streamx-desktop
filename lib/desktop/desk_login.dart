import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'd_theme.dart';
import 'd_widgets.dart';
import 'desk_shell.dart';

class DeskLogin extends StatefulWidget {
  const DeskLogin({super.key, this.canClose = false});
  final bool canClose;

  @override
  State<DeskLogin> createState() => _DeskLoginState();
}

class _DeskLoginState extends State<DeskLogin> {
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
    if (_busy) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    final user = _user.text.trim();
    final acc = Account(
      name: _name.text.trim().isEmpty ? user : _name.text.trim(),
      server: Account.normalizeServer(_server.text),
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

  void _fill(Account a) => setState(() {
        _name.text = a.name;
        _server.text = a.server;
        _user.text = a.username;
        _pass.text = a.password;
        _error = null;
      });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      backgroundColor: D.canvas,
      body: Stack(
        children: [
          PositionedDirectional(
            top: D.s16,
            end: D.s16,
            child: Row(
              children: [
                if (widget.canClose) DIconButton(icon: Icons.close_rounded, tooltip: context.tr('cancel'), onTap: () => Navigator.of(context).maybePop()),
                DButton(
                  label: context.isAr ? 'English' : 'العربية',
                  icon: Icons.language_rounded,
                  kind: DButtonKind.ghost,
                  onTap: () => state.setLocale(Locale(context.isAr ? 'en' : 'ar')),
                ),
              ],
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(D.s32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(alignment: AlignmentDirectional.centerStart, child: DLogo(size: 52)),
                    const SizedBox(height: D.s24),
                    Text('StreamX', style: D.display()),
                    const SizedBox(height: D.s4),
                    Text(context.tr('login_sub'), style: D.body(color: D.muted)),
                    const SizedBox(height: D.s32),
                    Form(
                      key: _form,
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _server,
                            autofocus: true,
                            style: D.body(),
                            cursorColor: D.accent,
                            textDirection: TextDirection.ltr,
                            textInputAction: TextInputAction.next,
                            decoration: dField(label: context.tr('server_url'), hint: context.tr('server_hint'), icon: Icons.dns_outlined),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return context.tr('required');
                              return Account.normalizeServer(v).isEmpty ? context.tr('invalid_server') : null;
                            },
                          ),
                          const SizedBox(height: D.s12),
                          TextFormField(
                            controller: _user,
                            style: D.body(),
                            cursorColor: D.accent,
                            textDirection: TextDirection.ltr,
                            textInputAction: TextInputAction.next,
                            decoration: dField(label: context.tr('username'), icon: Icons.person_outline_rounded),
                            validator: (v) => (v == null || v.trim().isEmpty) ? context.tr('required') : null,
                          ),
                          const SizedBox(height: D.s12),
                          TextFormField(
                            controller: _pass,
                            obscureText: _hide,
                            style: D.body(),
                            cursorColor: D.accent,
                            textDirection: TextDirection.ltr,
                            textInputAction: TextInputAction.next,
                            decoration: dField(
                              label: context.tr('password'),
                              icon: Icons.lock_outline_rounded,
                              suffix: IconButton(
                                onPressed: () => setState(() => _hide = !_hide),
                                icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20, color: D.muted),
                              ),
                            ),
                            validator: (v) => (v == null || v.isEmpty) ? context.tr('required') : null,
                          ),
                          const SizedBox(height: D.s12),
                          TextFormField(
                            controller: _name,
                            style: D.body(),
                            cursorColor: D.accent,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: dField(label: context.tr('account_name'), icon: Icons.badge_outlined),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: D.s16),
                        child: Container(
                          padding: const EdgeInsets.all(D.s12),
                          decoration: BoxDecoration(
                            color: D.live.withAlpha(26),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: D.live.withAlpha(140)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.error_outline_rounded, size: 20, color: D.live),
                              const SizedBox(width: D.s12),
                              Expanded(child: Text(_error!, style: D.label(w: FontWeight.w500).copyWith(height: 1.45))),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: D.s24),
                    DButton(label: context.tr('sign_in'), kind: DButtonKind.primary, loading: _busy, onTap: _submit),
                    if (state.accounts.isNotEmpty) ...[
                      const SizedBox(height: D.s32),
                      Text(context.tr('saved_accounts'), style: D.label(color: D.muted)),
                      const SizedBox(height: D.s8),
                      for (final a in state.accounts)
                        DPressable(
                          onTap: () => _fill(a),
                          builder: (context, hover, focus) => focusRing(
                            focus: focus,
                            radius: 10,
                            child: Container(
                              padding: const EdgeInsetsDirectional.only(start: D.s12, end: D.s4),
                              height: 52,
                              decoration: BoxDecoration(color: hover ? D.elev : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                              child: Row(
                                children: [
                                  const Icon(Icons.account_circle_outlined, color: D.muted),
                                  const SizedBox(width: D.s12),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.label()),
                                        Text(a.host, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.caption()),
                                      ],
                                    ),
                                  ),
                                  DIconButton(icon: Icons.close_rounded, tooltip: context.tr('remove'), onTap: () => state.removeAccount(a)),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
