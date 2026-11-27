import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../providers.dart';
import 'ui.dart';

class OwnerWorkspaceScreen extends ConsumerStatefulWidget {
  const OwnerWorkspaceScreen({super.key});
  @override
  ConsumerState<OwnerWorkspaceScreen> createState() =>
      _OwnerWorkspaceScreenState();
}

class _OwnerWorkspaceScreenState extends ConsumerState<OwnerWorkspaceScreen> {
  late Future<List<Property>> _request;

  @override
  void initState() {
    super.initState();
    _request = ref.read(apiProvider).myListings();
  }

  Future<void> _refresh() async {
    final request = ref.read(apiProvider).myListings();
    setState(() => _request = request);
    await request;
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider);
    return Scaffold(
      appBar: AppBar(
          title: Text(uiText(context, 'Owner workspace'),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: const [BrandActions()]),
      body: session == null
          ? Center(
              child: FilledButton(
                  onPressed: () => context.push('/account'),
                  child: Text(tr(context).login)))
          : !session.user.roles.contains('landlord')
              ? Center(
                  child: InlineNotice(
                      uiText(context,
                          'Add a landlord role to open the owner workspace.'),
                      icon: Icons.lock_outline))
              : FutureBuilder<List<Property>>(
                  future: _request,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                          child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: InlineNotice(
                                  apiMessage(snapshot.error!,
                                      'Your listings could not load.'),
                                  onRetry: _refresh)));
                    }
                    if (!snapshot.hasData) return const LoadingPane();
                    final items = snapshot.data!;
                    final active = items
                        .where((item) =>
                            item.status == 'approved' && item.available)
                        .length;
                    final pending =
                        items.where((item) => item.status == 'pending').length;
                    final unavailable = items.length - active - pending;
                    return RefreshIndicator(
                        onRefresh: _refresh,
                        child: ListView(
                            padding: const EdgeInsets.all(20),
                            children: [
                              ConstrainedPage(
                                  padding: EdgeInsets.zero,
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                            uiText(context,
                                                'Your rental business, at a glance'),
                                            style: Theme.of(context)
                                                .textTheme
                                                .headlineSmall
                                                ?.copyWith(
                                                    color: brandInk,
                                                    fontWeight:
                                                        FontWeight.w800)),
                                        const SizedBox(height: 5),
                                        Text(uiText(context,
                                            'Manage your homes, renter conversations, and visit requests from one place.')),
                                        const SizedBox(height: 20),
                                        Wrap(
                                            spacing: 12,
                                            runSpacing: 12,
                                            children: [
                                              _OwnerMetric(
                                                  label: 'Total listings',
                                                  value: items.length,
                                                  icon:
                                                      Icons.home_work_outlined),
                                              _OwnerMetric(
                                                  label: 'Active listings',
                                                  value: active,
                                                  icon: Icons
                                                      .check_circle_outline),
                                              _OwnerMetric(
                                                  label: 'Pending review',
                                                  value: pending,
                                                  icon: Icons.hourglass_empty),
                                              _OwnerMetric(
                                                  label: 'Unavailable',
                                                  value: unavailable,
                                                  icon: Icons
                                                      .pause_circle_outline),
                                            ]),
                                        const SizedBox(height: 22),
                                        Text(uiText(context, 'Owner tools'),
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge
                                                ?.copyWith(
                                                    fontWeight:
                                                        FontWeight.w800)),
                                        const SizedBox(height: 10),
                                        _OwnerAction(
                                            icon: Icons.list_alt_outlined,
                                            title: tr(context).manage,
                                            description:
                                                'Edit listings and control availability',
                                            onTap: () =>
                                                context.push('/manage')),
                                        _OwnerAction(
                                            icon: Icons.add_home_outlined,
                                            title: tr(context).publish,
                                            description:
                                                'Add a home with a map location and photos',
                                            onTap: () =>
                                                context.push('/publish')),
                                        _OwnerAction(
                                            icon: Icons
                                                .person_pin_circle_outlined,
                                            title: 'Public owner profile',
                                            description:
                                                'Set your contact details and how renters can reach you',
                                            onTap: () =>
                                                context.push('/owner/profile')),
                                        _OwnerAction(
                                            icon: Icons.calendar_month_outlined,
                                            title: tr(context).appointments,
                                            description:
                                                'Review property visit requests',
                                            onTap: () =>
                                                context.push('/visits')),
                                        _OwnerAction(
                                            icon: Icons.forum_outlined,
                                            title: tr(context).messages,
                                            description:
                                                'Respond to renter inquiries',
                                            onTap: () =>
                                                context.push('/messages')),
                                      ]))
                            ]));
                  }),
    );
  }
}

class OwnerProfileScreen extends ConsumerStatefulWidget {
  const OwnerProfileScreen({super.key});
  @override
  ConsumerState<OwnerProfileScreen> createState() => _OwnerProfileScreenState();
}

class _OwnerProfileScreenState extends ConsumerState<OwnerProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{
    for (final key in [
      'about',
      'public_phone',
      'public_email',
      'whatsapp',
      'public_address',
      'city',
      'website'
    ])
      key: TextEditingController(),
  };
  bool _loading = true, _saving = false, _loadFailed = false;
  String _preferredContact = 'messages';
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await ref.read(apiProvider).ownerProfile();
      _fields['about']!.text = profile.about;
      _fields['public_phone']!.text = profile.publicPhone ?? '';
      _fields['public_email']!.text = profile.publicEmail ?? '';
      _fields['whatsapp']!.text = profile.whatsapp ?? '';
      _fields['public_address']!.text = profile.publicAddress ?? '';
      _fields['city']!.text = profile.city ?? '';
      _fields['website']!.text = profile.website ?? '';
      _preferredContact = profile.preferredContact;
    } catch (error) {
      _error = apiMessage(error, 'Could not load the owner profile.');
      _loadFailed = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _retryLoad() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
      _error = null;
    });
    await _load();
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(apiProvider).updateOwnerProfile({
        'about': _fields['about']!.text.trim(),
        for (final key in [
          'public_phone',
          'public_email',
          'whatsapp',
          'public_address',
          'city',
          'website'
        ])
          key: _fields[key]!.text.trim().isEmpty
              ? null
              : _fields[key]!.text.trim(),
        'preferred_contact': _preferredContact,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(uiText(context, 'Owner profile saved.'))));
      }
    } catch (error) {
      if (mounted) {
        setState(() =>
            _error = apiMessage(error, 'Could not save the owner profile.'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(uiText(context, 'Public owner profile'),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: const [BrandActions()]),
      body: _loading
          ? const LoadingPane()
          : _loadFailed
              ? Center(
                  child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: InlineNotice(_error!,
                          icon: Icons.wifi_off_outlined, onRetry: _retryLoad)))
              : Center(
                  child: ConstrainedPage(
                      maxWidth: 720,
                      child: Form(
                          key: _formKey,
                          child: ListView(
                              padding: const EdgeInsets.all(20),
                              children: [
                                Text(
                                    uiText(context,
                                        'Owner contact details and preferences'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(
                                            color: brandInk,
                                            fontWeight: FontWeight.w800)),
                                const SizedBox(height: 6),
                                Text(uiText(context,
                                    'Manage the contact details and channels associated with your rental account.')),
                                const SizedBox(height: 18),
                                _field('about', 'About you', maxLines: 4),
                                const SizedBox(height: 12),
                                _field('public_phone', 'Public phone number',
                                    keyboardType: TextInputType.phone),
                                const SizedBox(height: 12),
                                _field('public_email', 'Public email address',
                                    keyboardType: TextInputType.emailAddress),
                                const SizedBox(height: 12),
                                _field('whatsapp', 'WhatsApp number',
                                    keyboardType: TextInputType.phone),
                                const SizedBox(height: 12),
                                _field('city', 'City'),
                                const SizedBox(height: 12),
                                _field('public_address',
                                    'Office or contact address',
                                    maxLines: 2),
                                const SizedBox(height: 12),
                                _field('website', 'Website'),
                                const SizedBox(height: 12),
                                DropdownButtonFormField<String>(
                                    initialValue: _preferredContact,
                                    decoration: InputDecoration(
                                        labelText: uiText(context,
                                            'Preferred contact method')),
                                    items: const [
                                      ('messages', 'AmarGhor messages'),
                                      ('phone', 'Phone'),
                                      ('email', 'Email'),
                                      ('whatsapp', 'WhatsApp'),
                                    ]
                                        .map((option) => DropdownMenuItem(
                                            value: option.$1,
                                            child: Text(
                                                uiText(context, option.$2))))
                                        .toList(),
                                    onChanged: (value) => setState(() =>
                                        _preferredContact =
                                            value ?? 'messages')),
                                if (_error != null) ...[
                                  const SizedBox(height: 12),
                                  InlineNotice(_error!,
                                      icon: Icons.error_outline)
                                ],
                                const SizedBox(height: 16),
                                FilledButton(
                                    onPressed: _saving ? null : _save,
                                    child: _saving
                                        ? const CircularProgressIndicator()
                                        : Text(
                                            uiText(context, 'Save profile'))),
                              ])))));

  Widget _field(String key, String label,
          {int maxLines = 1, TextInputType? keyboardType}) =>
      TextFormField(
          controller: _fields[key],
          maxLines: maxLines,
          keyboardType: keyboardType,
          decoration: InputDecoration(labelText: uiText(context, label)),
          validator: (value) {
            final text = value?.trim() ?? '';
            if (key == 'public_email' &&
                text.isNotEmpty &&
                !text.contains('@')) {
              return 'Enter a valid email address.';
            }
            if (key == 'website' &&
                text.isNotEmpty &&
                !text.startsWith(RegExp(r'https?://'))) {
              return 'Include http:// or https:// in the website.';
            }
            return null;
          });
}

class CompanyProfileScreen extends ConsumerStatefulWidget {
  const CompanyProfileScreen({super.key});
  @override
  ConsumerState<CompanyProfileScreen> createState() =>
      _CompanyProfileScreenState();
}

class _CompanyProfileScreenState extends ConsumerState<CompanyProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{
    for (final key in [
      'business_name',
      'legal_name',
      'registration_number',
      'contact_name',
      'public_phone',
      'public_email',
      'website',
      'office_address',
      'city',
      'service_areas',
      'description',
      'logo_url',
      'founded_year'
    ])
      key: TextEditingController(),
  };
  bool _loading = true, _saving = false, _loadFailed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await ref.read(apiProvider).companyProfile();
      _fields['business_name']!.text = profile.businessName;
      _fields['legal_name']!.text = profile.legalName ?? '';
      _fields['registration_number']!.text = profile.registrationNumber ?? '';
      _fields['contact_name']!.text = profile.contactName;
      _fields['public_phone']!.text = profile.publicPhone ?? '';
      _fields['public_email']!.text = profile.publicEmail ?? '';
      _fields['website']!.text = profile.website ?? '';
      _fields['office_address']!.text = profile.officeAddress ?? '';
      _fields['city']!.text = profile.city;
      _fields['service_areas']!.text = profile.serviceAreas.join(', ');
      _fields['description']!.text = profile.description;
      _fields['logo_url']!.text = profile.logoUrl ?? '';
      _fields['founded_year']!.text = profile.foundedYear?.toString() ?? '';
    } catch (error) {
      _error = apiMessage(error, 'Could not load the company profile.');
      _loadFailed = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _retryLoad() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
      _error = null;
    });
    await _load();
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final optional = [
      'legal_name',
      'registration_number',
      'public_phone',
      'public_email',
      'website',
      'office_address',
      'logo_url'
    ];
    try {
      await ref.read(apiProvider).updateCompanyProfile({
        for (final key in [
          'business_name',
          'contact_name',
          'city',
          'description'
        ])
          key: _fields[key]!.text.trim(),
        for (final key in optional)
          key: _fields[key]!.text.trim().isEmpty
              ? null
              : _fields[key]!.text.trim(),
        'service_areas': _fields['service_areas']!
            .text
            .split(',')
            .map((area) => area.trim())
            .where((area) => area.isNotEmpty)
            .toList(),
        'founded_year': int.tryParse(_fields['founded_year']!.text.trim()),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(uiText(context, 'Company profile saved.'))));
      }
    } catch (error) {
      if (mounted) {
        setState(() =>
            _error = apiMessage(error, 'Could not save the company profile.'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(uiText(context, 'Company profile'),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: const [BrandActions()]),
      body: _loading
          ? const LoadingPane()
          : _loadFailed
              ? Center(
                  child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: InlineNotice(_error!,
                          icon: Icons.wifi_off_outlined, onRetry: _retryLoad)))
              : Center(
                  child: ConstrainedPage(
                      maxWidth: 760,
                      child: Form(
                          key: _formKey,
                          child: ListView(
                              padding: const EdgeInsets.all(20),
                              children: [
                                Text(
                                    uiText(context,
                                        'Business details for your agency'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(
                                            color: brandInk,
                                            fontWeight: FontWeight.w800)),
                                const SizedBox(height: 6),
                                Text(uiText(context,
                                    'Keep your company contact, office, registration, and service-area information up to date.')),
                                const SizedBox(height: 18),
                                _field('business_name', 'Business name',
                                    required: true),
                                const SizedBox(height: 12),
                                _field('legal_name', 'Registered legal name'),
                                const SizedBox(height: 12),
                                _field('registration_number',
                                    'Business registration number'),
                                const SizedBox(height: 12),
                                _field('contact_name', 'Primary contact name',
                                    required: true),
                                const SizedBox(height: 12),
                                _field('public_phone', 'Public phone number',
                                    keyboardType: TextInputType.phone),
                                const SizedBox(height: 12),
                                _field('public_email', 'Public email address',
                                    keyboardType: TextInputType.emailAddress),
                                const SizedBox(height: 12),
                                _field('website', 'Website'),
                                const SizedBox(height: 12),
                                _field('office_address', 'Office address',
                                    maxLines: 2),
                                const SizedBox(height: 12),
                                _field('city', 'City', required: true),
                                const SizedBox(height: 12),
                                _field('service_areas',
                                    'Service areas (comma-separated)',
                                    hint: 'Dhaka, Chattogram, Sylhet'),
                                const SizedBox(height: 12),
                                _field('founded_year', 'Year established',
                                    keyboardType: TextInputType.number),
                                const SizedBox(height: 12),
                                _field('logo_url', 'Company logo URL'),
                                const SizedBox(height: 12),
                                _field('description', 'Company overview',
                                    maxLines: 4),
                                if (_error != null) ...[
                                  const SizedBox(height: 12),
                                  InlineNotice(_error!,
                                      icon: Icons.error_outline)
                                ],
                                const SizedBox(height: 16),
                                FilledButton(
                                    onPressed: _saving ? null : _save,
                                    child: _saving
                                        ? const CircularProgressIndicator()
                                        : Text(
                                            uiText(context, 'Save profile'))),
                              ])))));

  Widget _field(String key, String label,
          {bool required = false,
          int maxLines = 1,
          String? hint,
          TextInputType? keyboardType}) =>
      TextFormField(
          controller: _fields[key],
          maxLines: maxLines,
          keyboardType: keyboardType,
          decoration: InputDecoration(
              labelText: uiText(context, label),
              hintText: hint == null ? null : uiText(context, hint)),
          validator: (value) {
            final text = value?.trim() ?? '';
            if (required && text.length < 2) {
              return 'This field is required.';
            }
            if (key == 'public_email' &&
                text.isNotEmpty &&
                !text.contains('@')) {
              return 'Enter a valid email address.';
            }
            if (['website', 'logo_url'].contains(key) &&
                text.isNotEmpty &&
                !text.startsWith(RegExp(r'https?://'))) {
              return 'Include http:// or https:// in the URL.';
            }
            if (key == 'founded_year' &&
                text.isNotEmpty &&
                int.tryParse(text) == null) {
              return 'Enter a valid year.';
            }
            return null;
          });
}

class _OwnerMetric extends StatelessWidget {
  const _OwnerMetric(
      {required this.label, required this.value, required this.icon});
  final String label;
  final int value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox(
      width: 180,
      child: Card(
          child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: brandGreen),
                    const SizedBox(height: 12),
                    Text('$value',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                                color: brandInk, fontWeight: FontWeight.w800)),
                    Text(uiText(context, label),
                        style: const TextStyle(color: Colors.blueGrey))
                  ]))));
}

class _OwnerAction extends StatelessWidget {
  const _OwnerAction(
      {required this.icon,
      required this.title,
      required this.description,
      required this.onTap});
  final IconData icon;
  final String title, description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
          leading: Icon(icon, color: brandGreen),
          title: Text(uiText(context, title),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(uiText(context, description)),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap));
}
