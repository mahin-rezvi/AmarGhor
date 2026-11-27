import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';

import '../../l10n/app_localizations.dart';
import '../api.dart';
import '../providers.dart';
import 'google_sign_in_button.dart';
import 'ui.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});
  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  static const _googleClientId = AmarGhorApi.googleOAuthClientId;
  static Future<void>? _googleInitialization;
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _phone = TextEditingController(),
      _email = TextEditingController(),
      _password = TextEditingController(),
      _confirm = TextEditingController();
  bool _register = false, _busy = false, _hidePassword = true;
  bool _googleReady = false, _googlePhoneRequired = false;
  String _role = 'tenant';
  String? _error;
  String? _pendingGoogleToken;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleEvents;

  @override
  void initState() {
    super.initState();
    if (_googleClientId.isNotEmpty) unawaited(_initializeGoogleSignIn());
  }

  Future<void> _initializeGoogleSignIn() async {
    try {
      _googleInitialization ??= GoogleSignIn.instance.initialize(
        clientId: kIsWeb ? _googleClientId : null,
        serverClientId: kIsWeb ? null : _googleClientId,
      );
      await _googleInitialization;
      if (kIsWeb) {
        _googleEvents =
            GoogleSignIn.instance.authenticationEvents.listen((event) {
          if (event is GoogleSignInAuthenticationEventSignIn) {
            final idToken = event.user.authentication.idToken;
            if (idToken == null) {
              _showGoogleError(
                  'Google did not return an ID token. Please try again.');
            } else {
              unawaited(_completeGoogleSignIn(idToken));
            }
          }
        }, onError: (Object error) {
          _showGoogleError(apiMessage(error, 'Google sign-in failed.'));
        });
      }
      if (mounted) setState(() => _googleReady = true);
    } catch (error) {
      _showGoogleError(
          apiMessage(error, 'Google sign-in could not initialize.'));
    }
  }

  void _showGoogleError(String message) {
    if (mounted) setState(() => _error = message);
  }

  Future<void> _signInWithGoogle() async {
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        _showGoogleError(
            'Google did not return an ID token. Please try again.');
        return;
      }
      await _completeGoogleSignIn(idToken);
    } catch (error) {
      _showGoogleError(apiMessage(error, 'Google sign-in failed.'));
    }
  }

  Future<void> _completeGoogleSignIn(String idToken) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await ref.read(apiProvider).googleAuth(
          idToken: idToken,
          phone: _phone.text,
          role: _role,
          language: ref.read(localeProvider).languageCode);
      ref.read(authProvider.notifier).adoptSession(session);
      ref.read(localeProvider.notifier).state = Locale(session.user.language);
      _password.clear();
      _confirm.clear();
      _pendingGoogleToken = null;
      _googlePhoneRequired = false;
    } catch (error) {
      final response = error is DioException ? error.response?.data : null;
      final detail = response is Map ? response['detail'] : null;
      if (error is DioException &&
          error.response?.statusCode == 428 &&
          detail is Map &&
          detail['code'] == 'phone_required') {
        setState(() {
          _pendingGoogleToken = idToken;
          _googlePhoneRequired = true;
          _error = uiText(context,
              'This is a new account. Enter a Bangladesh mobile number to continue.');
        });
      } else {
        _showGoogleError(
            apiMessage(error, 'Google sign-in failed. Please try again.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _googleSignInSection() {
    if (_googleClientId.isEmpty) {
      return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: InlineNotice(
              uiText(context, 'Google sign-in is not configured for this app.'),
              icon: Icons.info_outline));
    }
    if (!_googleReady) {
      return const Padding(
          padding: EdgeInsets.all(18),
          child: Center(
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))));
    }
    return Column(children: [
      const SizedBox(height: 12),
      Text(uiText(context, 'Or continue with Google'),
          style: const TextStyle(color: Colors.blueGrey)),
      const SizedBox(height: 10),
      if (kIsWeb)
        Center(child: googleSignInButton())
      else
        OutlinedButton.icon(
            onPressed: _busy ? null : () => unawaited(_signInWithGoogle()),
            icon: const Icon(Icons.account_circle_outlined),
            label: Text(uiText(context, 'Continue with Google')),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48))),
      if (_pendingGoogleToken != null) ...[
        const SizedBox(height: 10),
        OutlinedButton(
            onPressed: _busy
                ? null
                : () => unawaited(_completeGoogleSignIn(_pendingGoogleToken!)),
            child: Text(uiText(context, 'Continue with Google'))),
      ]
    ]);
  }

  @override
  void dispose() {
    final googleEvents = _googleEvents;
    if (googleEvents != null) unawaited(googleEvents.cancel());
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_register) {
        await ref.read(authProvider.notifier).register(
            name: _name.text,
            phone: _phone.text,
            email: _email.text,
            password: _password.text,
            role: _role,
            language: ref.read(localeProvider).languageCode);
      } else {
        await ref
            .read(authProvider.notifier)
            .login(_phone.text, _password.text);
        ref.read(localeProvider.notifier).state =
            Locale(ref.read(authProvider)!.user.language);
      }
      _password.clear();
      _confirm.clear();
    } catch (error) {
      if (mounted) {
        setState(() => _error = apiMessage(
            error, 'Could not sign in. Check your details and try again.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout(bool everywhere) async {
    setState(() => _busy = true);
    try {
      if (everywhere) {
        await ref.read(authProvider.notifier).logoutAll();
      } else {
        await ref.read(authProvider.notifier).logout();
      }
      ref.read(favoritesProvider.notifier).clear();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addRole(String role) async {
    try {
      final user = await ref.read(apiProvider).addRole(role);
      ref.read(authProvider.notifier).replaceUser(user);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                '${role[0].toUpperCase()}${role.substring(1)} role added to your account.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  Future<void> _switchRole(String role) async {
    try {
      await ref.read(authProvider.notifier).switchRole(role);
      setState(() {});
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  Future<void> _editProfile(UserProfile user) async {
    final name = TextEditingController(text: user.name),
        email = TextEditingController(text: user.email ?? '');
    final saved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(uiText(context, 'Edit profile')),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: name,
                      decoration: InputDecoration(
                          labelText: uiText(context, 'Full name'))),
                  const SizedBox(height: 10),
                  TextField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration:
                          InputDecoration(labelText: uiText(context, 'Email')))
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(uiText(context, 'Cancel'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(uiText(context, 'Save')))
                ]));
    if (saved == true && mounted) {
      try {
        await ref.read(authProvider.notifier).updateProfile({
          'full_name': name.text.trim(),
          'email': email.text.trim().isEmpty ? null : email.text.trim()
        });
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(apiMessage(error))));
        }
      }
    }
    name.dispose();
    email.dispose();
  }

  Future<void> _changePassword() async {
    final current = TextEditingController(),
        next = TextEditingController(),
        confirm = TextEditingController();
    final result = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(uiText(context, 'Update password')),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: current,
                      obscureText: true,
                      decoration: InputDecoration(
                          labelText: uiText(context, 'Current password'))),
                  const SizedBox(height: 10),
                  TextField(
                      controller: next,
                      obscureText: true,
                      decoration: InputDecoration(
                          labelText: uiText(context, 'New password'))),
                  const SizedBox(height: 10),
                  TextField(
                      controller: confirm,
                      obscureText: true,
                      decoration: InputDecoration(
                          labelText: uiText(context, 'Confirm new password')))
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(uiText(context, 'Cancel'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(uiText(context, 'Update')))
                ]));
    if (result == true && mounted) {
      if (next.text.length < 10 || next.text != confirm.text) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(uiText(context,
                'Use at least 10 characters and make sure both new passwords match.'))));
      } else {
        try {
          await ref.read(apiProvider).changePassword(current.text, next.text);
          await ref.read(authProvider.notifier).reloadProfile();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(uiText(context,
                    'Password updated. Other signed-in sessions were revoked.'))));
          }
        } catch (error) {
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(apiMessage(error))));
          }
        }
      }
    }
    current.dispose();
    next.dispose();
    confirm.dispose();
  }

  Future<void> _verifyPhone(UserProfile user) async {
    final code = TextEditingController();
    String? devCode, message;
    final sent = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
                  title: Text(uiText(context, 'Verify phone number')),
                  content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(uiText(context, 'We will send a code to {phone}.',
                            {'phone': user.phone})),
                        const SizedBox(height: 12),
                        if (message != null)
                          Text(message!,
                              style: const TextStyle(color: brandGreen)),
                        if (devCode != null)
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                  uiText(context, 'Development OTP: {code}',
                                      {'code': devCode}),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800))),
                        const SizedBox(height: 10),
                        TextField(
                            controller: code,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            decoration: InputDecoration(
                                labelText: uiText(context, 'Six-digit code'))),
                      ]),
                  actions: [
                    TextButton(
                        onPressed: () async {
                          try {
                            final response = await ref
                                .read(apiProvider)
                                .sendOtp(user.phone, 'phone_verification');
                            setDialogState(() {
                              message = response['message']?.toString();
                              devCode = response['development_mode'] == true
                                  ? response['development_code']?.toString()
                                  : null;
                            });
                          } catch (error) {
                            setDialogState(() => message = apiMessage(error));
                          }
                        },
                        child: Text(uiText(context, 'Send / resend code'))),
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(uiText(context, 'Cancel'))),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(uiText(context, 'Verify'))),
                  ],
                )));
    if (sent == true && mounted) {
      try {
        final profile = await ref
            .read(apiProvider)
            .verifyPhone(user.phone, code.text.trim());
        ref.read(authProvider.notifier).replaceUser(profile);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(apiMessage(error))));
        }
      }
    }
    code.dispose();
  }

  Future<void> _forgotPassword() async {
    final phone = TextEditingController(text: _phone.text),
        code = TextEditingController(),
        next = TextEditingController();
    String? message, devCode;
    bool sent = false;
    final save = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
                  title: Text(uiText(context, 'Reset password')),
                  content: SingleChildScrollView(
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        TextField(
                            controller: phone,
                            keyboardType: TextInputType.phone,
                            decoration: InputDecoration(
                                labelText: uiText(
                                    context, 'Bangladesh phone number'))),
                        if (sent) ...[
                          const SizedBox(height: 10),
                          TextField(
                              controller: code,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              decoration: InputDecoration(
                                  labelText:
                                      uiText(context, 'Six-digit reset code'))),
                          TextField(
                              controller: next,
                              obscureText: true,
                              decoration: InputDecoration(
                                  labelText: uiText(context,
                                      'New password (10+ characters)')))
                        ],
                        if (message != null)
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(message!,
                                  style: const TextStyle(color: brandGreen))),
                        if (devCode != null)
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                  uiText(context, 'Development OTP: {code}',
                                      {'code': devCode}),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800))),
                      ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(uiText(context, 'Cancel'))),
                    if (!sent)
                      FilledButton(
                          onPressed: () async {
                            try {
                              final response = await ref
                                  .read(apiProvider)
                                  .requestPasswordReset(phone.text.trim());
                              setDialogState(() {
                                sent = true;
                                message = response['message']?.toString();
                                devCode = response['development_mode'] == true
                                    ? response['development_code']?.toString()
                                    : null;
                              });
                            } catch (error) {
                              setDialogState(() => message = apiMessage(error));
                            }
                          },
                          child: Text(uiText(context, 'Send reset code'))),
                    if (sent)
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: Text(uiText(context, 'Reset password'))),
                  ],
                )));
    if (save == true && mounted) {
      if (next.text.length < 10) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(uiText(
                context, 'Password must contain at least 10 characters.'))));
      } else {
        try {
          await ref
              .read(apiProvider)
              .resetPassword(phone.text.trim(), code.text.trim(), next.text);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(uiText(context,
                    'Password reset. Sign in with your new password.'))));
          }
        } catch (error) {
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(apiMessage(error))));
          }
        }
      }
    }
    phone.dispose();
    code.dispose();
    next.dispose();
  }

  Future<void> _sessions() async {
    try {
      final sessions = await ref.read(apiProvider).sessions();
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
                  title: Text(uiText(context, 'Signed-in sessions')),
                  content: SizedBox(
                      width: 480,
                      child: sessions.isEmpty
                          ? Text(uiText(context, 'No sessions found.'))
                          : ListView(
                              shrinkWrap: true,
                              children: sessions
                                  .map((item) => ListTile(
                                      title: Text(item['user_agent']
                                                  ?.toString()
                                                  .isNotEmpty ==
                                              true
                                          ? item['user_agent'].toString()
                                          : 'This device'),
                                      subtitle: Text(
                                          'Expires ${humanDate(DateTime.tryParse(item['expires_at']?.toString() ?? ''))}'),
                                      trailing: IconButton(
                                          icon: const Icon(Icons.logout),
                                          onPressed: () async {
                                            await ref
                                                .read(apiProvider)
                                                .revokeSession(
                                                    item['id'].toString());
                                            if (context.mounted) {
                                              Navigator.pop(context);
                                            }
                                            _sessions();
                                          })))
                                  .toList())),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(uiText(context, 'Done')))
                  ]));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  Future<void> _avatar() async {
    final image = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 85, maxWidth: 1200);
    if (image == null || !mounted) return;
    var type = image.mimeType ?? 'image/jpeg';
    if (image.name.toLowerCase().endsWith('.png')) type = 'image/png';
    if (image.name.toLowerCase().endsWith('.webp')) type = 'image/webp';
    try {
      final sign = await ref
          .read(apiProvider)
          .signUpload(image, type, purpose: 'avatar');
      await ref.read(apiProvider).uploadSigned(image, sign);
      final user = await ref.read(apiProvider).setAvatar(sign);
      ref.read(authProvider.notifier).replaceUser(user);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(apiMessage(error, 'Avatar upload failed.'))));
      }
    }
  }

  Future<void> _toggleNotification(
      String key, bool value, UserProfile user) async {
    final next = {...user.preferences, key: value};
    try {
      await ref
          .read(authProvider.notifier)
          .updateProfile({'notification_preferences': next});
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final session = ref.watch(authProvider);
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      appBar: AppBar(
          title: Text(loc.profile,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            PopupMenuButton<String>(
                onSelected: _setLanguage,
                itemBuilder: (_) => [
                      PopupMenuItem(value: 'en', child: Text(loc.english)),
                      PopupMenuItem(value: 'bn', child: Text(loc.bangla))
                    ],
                icon: const Icon(Icons.language)),
            const BrandActions(),
          ]),
      body: Center(
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(22),
                  child: session != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                              Center(
                                  child: Column(children: [
                                Stack(children: [
                                  CircleAvatar(
                                      radius: 39,
                                      backgroundImage: session.user.picture ==
                                              null
                                          ? null
                                          : NetworkImage(session.user.picture!),
                                      child: session.user.picture == null
                                          ? const Icon(Icons.person_outline,
                                              size: 39)
                                          : null),
                                  Positioned(
                                      right: 0,
                                      bottom: 0,
                                      child: IconButton.filledTonal(
                                          onPressed: _avatar,
                                          icon:
                                              const Icon(Icons.edit, size: 17)))
                                ]),
                                const SizedBox(height: 10),
                                Text(session.user.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                            fontWeight: FontWeight.w800)),
                                Text(session.user.email ?? session.user.phone,
                                    style: const TextStyle(
                                        color: Colors.blueGrey)),
                                Text(
                                    uiText(context, 'Account ID: {id}',
                                        {'id': session.user.id}),
                                    style: const TextStyle(
                                        color: Colors.blueGrey, fontSize: 12)),
                                const SizedBox(height: 10),
                                if (session.user.roles.length > 1)
                                  DropdownButton<String>(
                                      value: session.role,
                                      items: session.user.roles.map((role) {
                                        final roleLabel = uiText(
                                            context,
                                            role[0].toUpperCase() +
                                                role.substring(1));
                                        return DropdownMenuItem(
                                            value: role,
                                            child: Text(uiText(
                                                context,
                                                'Active role: {role}',
                                                {'role': roleLabel})));
                                      }).toList(),
                                      onChanged: (role) {
                                        if (role != null) _switchRole(role);
                                      }),
                              ])),
                              const SizedBox(height: 22),
                              if (session.user.roles.contains('landlord'))
                                _ActionTile(
                                    icon: Icons.dashboard_outlined,
                                    title: uiText(context, 'Owner workspace'),
                                    subtitle: uiText(context,
                                        'Listings, renter activity, and owner details'),
                                    onTap: () => context.push('/owner')),
                              if (session.role == 'landlord' ||
                                  session.role == 'agent') ...[
                                _ActionTile(
                                    icon: Icons.home_work_outlined,
                                    title: loc.manage,
                                    subtitle: uiText(context,
                                        'Review your listings and visit requests'),
                                    onTap: () => context.push('/manage')),
                                _ActionTile(
                                    icon: Icons.add_home_outlined,
                                    title: loc.publish,
                                    subtitle: uiText(context,
                                        'Create a rental advertisement'),
                                    onTap: () => context.push('/publish')),
                              ],
                              if (session.user.roles.contains('agent'))
                                _ActionTile(
                                    icon: Icons.business_outlined,
                                    title: uiText(context, 'Company profile'),
                                    subtitle: uiText(context,
                                        'Update agency contacts, registration, and service areas'),
                                    onTap: () => context.push('/company')),
                              if (session.role == 'admin')
                                _ActionTile(
                                    icon: Icons.admin_panel_settings_outlined,
                                    title: loc.admin,
                                    subtitle: uiText(context,
                                        'Review listings, accounts and reports'),
                                    onTap: () => context.push('/admin')),
                              _ActionTile(
                                  icon: Icons.favorite_border,
                                  title: loc.saved,
                                  subtitle: uiText(context, 'Homes you saved'),
                                  onTap: () => context.push('/favorites')),
                              _ActionTile(
                                  icon: Icons.chat_bubble_outline,
                                  title: loc.messages,
                                  subtitle: uiText(context,
                                      'Talk with property owners and renters'),
                                  onTap: () => context.push('/messages')),
                              _ActionTile(
                                  icon: Icons.calendar_month_outlined,
                                  title: loc.appointments,
                                  subtitle: uiText(context,
                                      'Visit requests you made or received'),
                                  onTap: () => context.push('/visits')),
                              _ActionTile(
                                  icon: Icons.notifications_none,
                                  title: loc.notifications,
                                  subtitle: uiText(
                                      context, 'Listing and account updates'),
                                  onTap: () => context.push('/notifications')),
                              _ActionTile(
                                  icon: Icons.tune,
                                  title: loc.preferences,
                                  subtitle: uiText(context,
                                      'Set the areas and rent range you prefer'),
                                  onTap: () => context.push('/preferences')),
                              _ActionTile(
                                  icon: Icons.edit_outlined,
                                  title: uiText(context, 'Edit profile'),
                                  subtitle: uiText(context, 'Name and email'),
                                  onTap: () => _editProfile(session.user)),
                              _ActionTile(
                                  icon: Icons.password_outlined,
                                  title: uiText(context, 'Change password'),
                                  subtitle:
                                      uiText(context, 'Secure your account'),
                                  onTap: _changePassword),
                              _ActionTile(
                                  icon: Icons.devices_outlined,
                                  title: uiText(context, 'Signed-in sessions'),
                                  subtitle: uiText(
                                      context, 'Review and revoke devices'),
                                  onTap: _sessions),
                              _ActionTile(
                                  icon: Icons.verified_user_outlined,
                                  title: session.user.phoneVerified
                                      ? uiText(context, 'Phone verified')
                                      : uiText(context, 'Verify phone number'),
                                  subtitle: session.user.phoneVerified
                                      ? session.user.phone
                                      : uiText(context,
                                          'Use a one-time code sent to your phone'),
                                  onTap: session.user.phoneVerified
                                      ? null
                                      : () => _verifyPhone(session.user)),
                              if (!session.user.roles.contains('landlord'))
                                _ActionTile(
                                    icon: Icons.add_business_outlined,
                                    title: uiText(context, 'Add landlord role'),
                                    subtitle: uiText(context,
                                        'Publish homes on your account'),
                                    onTap: () => _addRole('landlord')),
                              if (!session.user.roles.contains('agent'))
                                _ActionTile(
                                    icon: Icons.badge_outlined,
                                    title: uiText(
                                        context, 'Add property agent role'),
                                    subtitle: uiText(context,
                                        'Manage listings when an owner authorizes you'),
                                    onTap: () => _addRole('agent')),
                              const SizedBox(height: 12),
                              Text(uiText(context, 'Notification preferences'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800)),
                              for (final entry in {
                                'messages': 'Messages',
                                'visits': 'Property visits',
                                'push': 'Push notifications'
                              }.entries)
                                SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(uiText(context, entry.value)),
                                    value:
                                        session.user.preferences[entry.key] !=
                                            false,
                                    onChanged: (value) => _toggleNotification(
                                        entry.key, value, session.user)),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                  onPressed:
                                      _busy ? null : () => _logout(false),
                                  icon: const Icon(Icons.logout),
                                  label: Text(loc.logout),
                                  style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(48))),
                              TextButton(
                                  onPressed: _busy ? null : () => _logout(true),
                                  child: Text(uiText(
                                      context, 'Sign out on all devices'))),
                            ])
                      : _buildSignIn(loc)))),
      bottomNavigationBar:
          width < 700 ? const MainNavigation(selectedIndex: 4) : null,
    );
  }

  Widget _buildSignIn(AppLocalizations loc) => Form(
      key: _formKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Center(child: Brand()),
        const SizedBox(height: 15),
        Text(uiText(context, _register ? loc.register : 'Welcome back'),
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800, color: brandInk)),
        const SizedBox(height: 6),
        Text(
            uiText(context,
                'Your account stays signed in securely on this device.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.blueGrey)),
        const SizedBox(height: 22),
        if (_register) ...[
          TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration:
                  InputDecoration(labelText: uiText(context, 'Full name')),
              validator: (value) => (value?.trim().length ?? 0) < 2
                  ? 'Enter your full name.'
                  : null),
          const SizedBox(height: 11),
          TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                  labelText: uiText(context, 'Email (optional)')),
              validator: (value) {
                final v = value?.trim() ?? '';
                return v.isNotEmpty && !v.contains('@')
                    ? 'Enter a valid email address.'
                    : null;
              }),
          const SizedBox(height: 11),
          DropdownButtonFormField<String>(
              initialValue: _role,
              decoration:
                  InputDecoration(labelText: uiText(context, 'Account type')),
              items: const ['tenant', 'landlord', 'agent']
                  .map((role) => DropdownMenuItem(
                      value: role,
                      child: Text(role[0].toUpperCase() + role.substring(1))))
                  .toList(),
              onChanged: (role) => setState(() => _role = role ?? 'tenant')),
          const SizedBox(height: 11),
        ],
        TextFormField(
            controller: _phone,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
                labelText: _register || _googlePhoneRequired
                    ? 'Bangladesh phone number'
                    : 'Phone or email'),
            validator: (value) => (value?.trim().length ?? 0) < 3
                ? 'Enter your phone number or email.'
                : null),
        const SizedBox(height: 11),
        TextFormField(
            controller: _password,
            obscureText: _hidePassword,
            decoration: InputDecoration(
                labelText: uiText(context, 'Password'),
                suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _hidePassword = !_hidePassword),
                    icon: Icon(_hidePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined))),
            validator: (value) {
              final v = value ?? '';
              if (_register && v.length < 10) {
                return 'Use at least 10 characters.';
              }
              if (v.isEmpty) return 'Enter your password.';
              return null;
            },
            onFieldSubmitted: (_) => _submit()),
        if (_register) ...[
          const SizedBox(height: 11),
          TextFormField(
              controller: _confirm,
              obscureText: true,
              decoration: InputDecoration(
                  labelText: uiText(context, 'Confirm password')),
              validator: (value) =>
                  value != _password.text ? 'Passwords do not match.' : null),
        ],
        if (_error != null)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: InlineNotice(_error!, icon: Icons.error_outline)),
        const SizedBox(height: 14),
        FilledButton(
            onPressed: _busy ? null : _submit,
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_register ? loc.register : loc.login)),
        _googleSignInSection(),
        if (!_register)
          Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                  onPressed: _forgotPassword,
                  child: Text(uiText(context, 'Forgot password?')))),
        TextButton(
            onPressed: () => setState(() {
                  _register = !_register;
                  _error = null;
                }),
            child: Text(_register
                ? 'Already have an account? Sign in'
                : 'Create an account')),
      ]));

  Future<void> _setLanguage(String language) async {
    ref.read(localeProvider.notifier).state = Locale(language);
    if (ref.read(authProvider) != null) {
      try {
        await ref
            .read(authProvider.notifier)
            .updateProfile({'preferred_language': language});
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(apiMessage(error))));
        }
      }
    }
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
      margin: const EdgeInsets.only(bottom: 7),
      child: ListTile(
          leading: Icon(icon, color: brandGreen),
          title: Text(uiText(context, title),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(uiText(context, subtitle)),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap));
}

class PreferencesScreen extends ConsumerStatefulWidget {
  const PreferencesScreen({super.key});
  @override
  ConsumerState<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends ConsumerState<PreferencesScreen> {
  final _city = TextEditingController(),
      _area = TextEditingController(),
      _minRent = TextEditingController(),
      _maxRent = TextEditingController(),
      _beds = TextEditingController();
  String? _category, _propertyType;
  bool _loaded = false, _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final result = await ref.read(apiProvider).getPreferences();
      final preference = result['filters'] is Map
          ? Map<String, dynamic>.from(result['filters'] as Map)
          : <String, dynamic>{};
      _city.text = preference['city']?.toString() ?? '';
      _area.text = preference['area']?.toString() ?? '';
      _minRent.text = preference['min_rent']?.toString() ?? '';
      _maxRent.text = preference['max_rent']?.toString() ?? '';
      _beds.text = preference['min_bedrooms']?.toString() ?? '';
      _category = preference['category']?.toString();
      _propertyType = preference['property_type']?.toString();
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  void dispose() {
    _city.dispose();
    _area.dispose();
    _minRent.dispose();
    _maxRent.dispose();
    _beds.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    int? parse(TextEditingController c) =>
        c.text.trim().isEmpty ? null : int.tryParse(c.text.trim());
    final filters = <String, dynamic>{
      if (_city.text.trim().isNotEmpty) 'city': _city.text.trim(),
      if (_area.text.trim().isNotEmpty) 'area': _area.text.trim(),
      if (parse(_minRent) != null) 'min_rent': parse(_minRent),
      if (parse(_maxRent) != null) 'max_rent': parse(_maxRent),
      if (parse(_beds) != null) 'min_bedrooms': parse(_beds),
      if (_category != null) 'category': _category,
      if (_propertyType != null) 'property_type': _propertyType,
    };
    if ((parse(_minRent) ?? 0) > (parse(_maxRent) ?? 100000000)) {
      setState(
          () => _error = 'Minimum rent cannot be greater than maximum rent.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiProvider).savePreferences(filters);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                uiText(context, 'Your recommendations have been updated.'))));
      }
    } catch (error) {
      if (mounted) setState(() => _error = apiMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(tr(context).preferences)),
      body: !_loaded
          ? const LoadingPane()
          : ConstrainedPage(
              maxWidth: 650,
              child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  children: [
                    Text(
                        uiText(
                            context, 'Help AmarGhor recommend better matches.'),
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(uiText(context,
                        'Recommendations use these preferences and available listing details.')),
                    const SizedBox(height: 18),
                    TextField(
                        controller: _city,
                        decoration: InputDecoration(
                            labelText: uiText(context, 'Preferred city'))),
                    const SizedBox(height: 10),
                    TextField(
                        controller: _area,
                        decoration: InputDecoration(
                            labelText: uiText(context, 'Preferred area'))),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                          child: TextField(
                              controller: _minRent,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                  labelText:
                                      uiText(context, 'Minimum rent (৳)')))),
                      const SizedBox(width: 10),
                      Expanded(
                          child: TextField(
                              controller: _maxRent,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                  labelText:
                                      uiText(context, 'Maximum rent (৳)'))))
                    ]),
                    const SizedBox(height: 10),
                    TextField(
                        controller: _beds,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                            labelText: uiText(context, 'Minimum bedrooms'))),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                        initialValue: _category,
                        decoration: InputDecoration(
                            labelText: uiText(context, 'Rental category')),
                        items: const [
                          'Family',
                          'Bachelor',
                          'Sublet',
                          'Shared Room'
                        ]
                            .map((v) =>
                                DropdownMenuItem(value: v, child: Text(v)))
                            .toList(),
                        onChanged: (v) => setState(() => _category = v)),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                        initialValue: _propertyType,
                        decoration: InputDecoration(
                            labelText: uiText(context, 'Property type')),
                        items: const [
                          'Apartment',
                          'Independent House',
                          'Room',
                          'Shared Room',
                          'Studio',
                          'Other'
                        ]
                            .map((v) =>
                                DropdownMenuItem(value: v, child: Text(v)))
                            .toList(),
                        onChanged: (v) => setState(() => _propertyType = v)),
                    if (_error != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: InlineNotice(_error!)),
                    const SizedBox(height: 18),
                    FilledButton(
                        onPressed: _busy ? null : _save,
                        child: _busy
                            ? const CircularProgressIndicator()
                            : Text(uiText(context, 'Save search preferences'))),
                  ])));
}
