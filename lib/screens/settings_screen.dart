import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'login_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _confirmSignOut(BuildContext context) async {
    final state = context.read<AppState>();
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(ctx.tr('sign_out_q')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(ctx.tr('cancel'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.tr('sign_out'), style: const TextStyle(color: C.live)),
          ),
        ],
      ),
    );
    if (ok == true) {
      nav.popUntil((r) => r.isFirst);
      await state.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final acc = state.active;
    final user = state.user;

    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Text(label, style: const TextStyle(color: C.muted)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(value, textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        );

    Widget card({required Widget child}) => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(color: C.panel, borderRadius: BorderRadius.circular(18)),
          child: child,
        );

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('settings'), style: const TextStyle(fontWeight: FontWeight.w800))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (acc != null)
              card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('account'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 8),
                    row(context.tr('account'), acc.name),
                    row(context.tr('server_url'), acc.host),
                    row(context.tr('username'), acc.username),
                    if (user != null) ...[
                      row(context.tr('status'), user.status.isEmpty ? '-' : user.status),
                      row(context.tr('expires'), user.expires == null ? context.tr('unlimited') : _date(user.expires!)),
                      if (user.maxConnections > 0) row(context.tr('connections'), '${user.activeConnections} / ${user.maxConnections}'),
                    ],
                  ],
                ),
              ),
            card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.tr('language'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _LangPill(label: 'English', selected: !context.isAr, onTap: () => state.setLocale(const Locale('en')))),
                      const SizedBox(width: 10),
                      Expanded(child: _LangPill(label: 'العربية', selected: context.isAr, onTap: () => state.setLocale(const Locale('ar')))),
                    ],
                  ),
                ],
              ),
            ),
            card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.tr('switch_account'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 8),
                  for (final a in state.accounts)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(a.id == acc?.id ? Icons.check_circle_rounded : Icons.circle_outlined, color: a.id == acc?.id ? C.pink : C.muted),
                      title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(a.host, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 12)),
                      onTap: a.id == acc?.id
                          ? null
                          : () async {
                              final nav = Navigator.of(context);
                              await state.switchTo(a);
                              nav.popUntil((r) => r.isFirst);
                            },
                      trailing: a.id == acc?.id
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, color: C.muted, size: 20),
                              tooltip: context.tr('remove'),
                              onPressed: () => state.removeAccount(a),
                            ),
                    ),
                  const SizedBox(height: 6),
                  SoftButton(
                    label: context.tr('add_account'),
                    icon: Icons.add_rounded,
                    expand: true,
                    onTap: () => Navigator.of(context).push(fadeRoute(const LoginScreen(canClose: true))),
                  ),
                ],
              ),
            ),
            SoftButton(
              label: context.tr('clear_cache'),
              icon: Icons.refresh_rounded,
              expand: true,
              onTap: () {
                state.api?.clearCache();
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('cache_cleared'))));
              },
            ),
            const SizedBox(height: 12),
            SoftButton(
              label: context.tr('sign_out'),
              icon: Icons.logout_rounded,
              expand: true,
              onTap: () => _confirmSignOut(context),
            ),
            const SizedBox(height: 22),
            Center(child: Text('StreamX · ${context.tr('version')} 1.0.0', style: const TextStyle(color: C.muted, fontSize: 12))),
          ],
        ),
      ),
    );
  }
}

class _LangPill extends StatelessWidget {
  const _LangPill({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: selected ? C.gradient : null,
          color: selected ? null : C.panel2,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: selected ? Colors.white : C.muted)),
      ),
    );
  }
}
