import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/nav.dart';
import '../core/strings.dart';
import '../state/app_state.dart';
import 'd_theme.dart';
import 'd_widgets.dart';
import 'desk_login.dart';

class DeskSettings extends StatelessWidget {
  const DeskSettings({super.key});

  String _date(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _confirmSignOut(BuildContext context) async {
    final state = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: D.elev,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: D.line)),
        content: Text(ctx.tr('sign_out_q'), style: D.body()),
        actions: [
          DButton(label: ctx.tr('cancel'), kind: DButtonKind.ghost, onTap: () => Navigator.of(ctx).pop(false)),
          DButton(label: ctx.tr('sign_out'), kind: DButtonKind.primary, onTap: () => Navigator.of(ctx).pop(true)),
        ],
      ),
    );
    if (ok == true) await state.signOut();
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
              SizedBox(width: 160, child: Text(label, style: D.label(color: D.muted, w: FontWeight.w500))),
              Expanded(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, textAlign: TextAlign.start, style: D.label())),
            ],
          ),
        );

    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: D.s32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: D.lead()),
              const SizedBox(height: D.s12),
              const Divider(height: 1, color: D.line),
              const SizedBox(height: D.s12),
              child,
            ],
          ),
        );

    Widget keyChip(String k) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          margin: const EdgeInsets.only(right: 6),
          decoration: BoxDecoration(color: D.elev2, borderRadius: BorderRadius.circular(6), border: Border.all(color: D.line)),
          child: Text(k, style: D.caption(color: D.text, w: FontWeight.w700)),
        );

    Widget shortcut(List<String> keys, String label) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              SizedBox(width: 220, child: Row(children: [for (final k in keys) keyChip(k)])),
              Expanded(child: Text(label, style: D.label(color: D.muted, w: FontWeight.w500))),
            ],
          ),
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(D.s32, D.s24, D.s32, D.s48),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.only(bottom: D.s24), child: Text(context.tr('settings'), style: D.head())),
              if (acc != null)
                section(
                  context.tr('account'),
                  Column(
                    children: [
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
              section(
                context.tr('language'),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: DTabs(
                    labels: const ['English', 'العربية'],
                    selected: context.isAr ? 1 : 0,
                    onSelect: (i) => state.setLocale(Locale(i == 1 ? 'ar' : 'en')),
                  ),
                ),
              ),
              section(
                context.tr('switch_account'),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final a in state.accounts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: D.s8),
                        child: Row(
                          children: [
                            Icon(a.id == acc?.id ? Icons.check_circle_rounded : Icons.circle_outlined, size: 20, color: a.id == acc?.id ? D.accent : D.faint),
                            const SizedBox(width: D.s12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.label()),
                                  Text(a.host, maxLines: 1, overflow: TextOverflow.ellipsis, style: D.caption()),
                                ],
                              ),
                            ),
                            if (a.id != acc?.id) ...[
                              DButton(label: context.tr('use_account'), kind: DButtonKind.ghost, onTap: () => state.switchTo(a)),
                              DIconButton(icon: Icons.delete_outline_rounded, tooltip: context.tr('remove'), onTap: () => state.removeAccount(a)),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: D.s8),
                    Wrap(
                      spacing: D.s12,
                      runSpacing: D.s12,
                      children: [
                        DButton(
                          label: context.tr('add_account'),
                          icon: Icons.add_rounded,
                          onTap: () => Navigator.of(context).push(fadeRoute(const DeskLogin(canClose: true))),
                        ),
                        DButton(
                          label: context.tr('clear_cache'),
                          icon: Icons.refresh_rounded,
                          onTap: () {
                            state.api?.clearCache();
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('cache_cleared'))));
                          },
                        ),
                        DButton(label: context.tr('sign_out'), icon: Icons.logout_rounded, onTap: () => _confirmSignOut(context)),
                      ],
                    ),
                  ],
                ),
              ),
              section(
                context.tr('shortcuts'),
                Column(
                  children: [
                    shortcut(['Ctrl', 'K'], context.tr('sc_search')),
                    shortcut(['Space'], context.tr('sc_playpause')),
                    shortcut(['←', '→'], context.tr('sc_seek')),
                    shortcut(['↑', '↓'], context.tr('sc_volume')),
                    shortcut(['M'], context.tr('sc_mute')),
                    shortcut(['F'], context.tr('sc_fullscreen')),
                    shortcut(['N', 'P'], context.tr('sc_channel')),
                    shortcut(['Esc'], context.tr('sc_back')),
                  ],
                ),
              ),
              Text('StreamX · ${context.tr('version')} 1.0.0', style: D.caption(color: D.faint)),
            ],
          ),
        ),
      ),
    );
  }
}
