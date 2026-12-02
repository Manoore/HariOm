import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_repository.dart';

/// Profile, language and logout — available to every role.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final lang = ref.watch(languageProvider);

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.settings', 'Settings'))),
      body: ListView(
        children: [
          if (user != null)
            ListTile(
              leading: Avatar(name: user.name, url: user.photoUrl),
              title: Text(user.name),
              subtitle: Text(
                '${user.email ?? user.phone ?? ''}\n'
                '${titleCase(user.role.apiValue)}',
              ),
              isThreeLine: true,
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(context.tr('profile.edit', 'Edit Profile')),
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const _EditProfileSheet(),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.translate),
            title: const Text('Language / भाषा'),
            subtitle: Text(
              supportedLanguages.firstWhere((l) => l.code == lang).nativeName,
            ),
            onTap: () => showModalBottomSheet<void>(
              context: context,
              builder: (ctx) => ListView(
                shrinkWrap: true,
                children: [
                  for (final l in supportedLanguages)
                    ListTile(
                      title: Text(l.nativeName),
                      subtitle: Text(l.name),
                      trailing: l.code == lang
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () {
                        ref.read(languageProvider.notifier).setLanguage(l.code);
                        Navigator.pop(ctx);
                      },
                    ),
                ],
              ),
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(context.tr('nav.logout', 'Logout')),
            onTap: () async {
              final ok = await confirmDialog(
                context,
                title: context.tr('nav.logout', 'Logout'),
                message: 'Sign out of Divine App?',
              );
              if (ok) await ref.read(authControllerProvider.notifier).signOut();
            },
          ),
        ],
      ),
    );
  }
}

class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet();

  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  late final _name = TextEditingController();
  late final _phone = TextEditingController();
  late final _city = TextEditingController();
  late final _address = TextEditingController();
  late final _gotra = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final u = ref.read(authControllerProvider).value;
    _name.text = u?.name ?? '';
    _phone.text = u?.phone ?? '';
    _city.text = u?.city ?? '';
    _address.text = u?.address ?? '';
    _gotra.text = u?.gotra ?? '';
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _city, _address, _gotra]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await runWithFeedback(
      context,
      () => ref.read(authRepositoryProvider).updateProfile({
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'city': _city.text.trim(),
        'address': _address.text.trim(),
        'gotra': _gotra.text.trim(),
      }),
      success: 'Profile updated',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      await ref.read(authControllerProvider.notifier).refreshUser();
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String label) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: c,
            decoration: InputDecoration(labelText: label),
          ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('profile.personalInfo', 'Personal Information'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            field(_name, context.tr('profile.name', 'Name')),
            field(_phone, context.tr('profile.phone', 'Phone')),
            field(_city, 'City'),
            field(_address, context.tr('profile.address', 'Address')),
            field(_gotra, 'Gotra'),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(context.tr('common.save', 'Save')),
            ),
          ],
        ),
      ),
    );
  }
}
