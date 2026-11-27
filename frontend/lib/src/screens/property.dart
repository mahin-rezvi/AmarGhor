import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../providers.dart';
import 'ui.dart';

class PropertyScreen extends ConsumerStatefulWidget {
  const PropertyScreen({super.key, required this.id});
  final int id;
  @override
  ConsumerState<PropertyScreen> createState() => _PropertyScreenState();
}

class _PropertyScreenState extends ConsumerState<PropertyScreen> {
  late Future<Property> _request;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _request = ref.read(apiProvider).property(widget.id);
  }

  Future<void> _contact(Property property) async {
    if (ref.read(authProvider) == null) {
      if (mounted) context.push('/account');
      return;
    }
    setState(() => _busy = true);
    try {
      final conversation = await ref.read(apiProvider).startConversation(
          property.id,
          uiText(
              context,
              'Hello, I am interested in {title}. Is it still available?',
              {'title': property.title}));
      if (mounted) context.push('/messages/${conversation.id}');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestVisit(Property property) async {
    if (ref.read(authProvider) == null) {
      if (mounted) context.push('/account');
      return;
    }
    final day = await showDatePicker(
        context: context,
        initialDate: DateTime.now().add(const Duration(days: 1)),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 90)));
    if (day == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: const TimeOfDay(hour: 17, minute: 0));
    if (time == null || !mounted) return;
    final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    setState(() => _busy = true);
    try {
      await ref.read(apiProvider).requestVisit(property.id, at, null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(uiText(context, 'Your visit request has been sent.'))));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report(Property property) async {
    if (ref.read(authProvider) == null) {
      if (mounted) context.push('/account');
      return;
    }
    String reason = 'incorrect_information';
    final details = TextEditingController();
    final send = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
                  title: Text(uiText(context, 'Report this listing')),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    DropdownButtonFormField<String>(
                        initialValue: reason,
                        items: [
                          DropdownMenuItem(
                              value: 'fake',
                              child: Text(uiText(context, 'Fake listing'))),
                          DropdownMenuItem(
                              value: 'incorrect_information',
                              child: Text(
                                  uiText(context, 'Incorrect information'))),
                          DropdownMenuItem(
                              value: 'unavailable',
                              child:
                                  Text(uiText(context, 'No longer available'))),
                          DropdownMenuItem(
                              value: 'scam',
                              child:
                                  Text(uiText(context, 'Suspicious or scam'))),
                          DropdownMenuItem(
                              value: 'other',
                              child: Text(uiText(context, 'Other'))),
                        ],
                        onChanged: (value) =>
                            setDialogState(() => reason = value ?? reason)),
                    const SizedBox(height: 12),
                    TextField(
                        controller: details,
                        maxLines: 3,
                        maxLength: 1000,
                        decoration: InputDecoration(
                            labelText: uiText(context, 'Details (optional)'))),
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(uiText(context, 'Cancel'))),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(uiText(context, 'Send report')))
                  ],
                )));
    if (send != true || !mounted) {
      details.dispose();
      return;
    }
    try {
      await ref.read(apiProvider).reportListing(property.id, reason,
          details.text.trim().isEmpty ? null : details.text.trim());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(uiText(context,
                'Thank you. The report was sent to our review team.'))));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    } finally {
      details.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Brand(), actions: [
          IconButton(
              tooltip: uiText(context, 'Save home'),
              onPressed: () async {
                final session = ref.read(authProvider);
                if (session == null) {
                  context.push('/account');
                  return;
                }
                try {
                  await ref.read(favoritesProvider.notifier).toggle(widget.id);
                } catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(apiMessage(error))));
                  }
                }
              },
              icon: Icon(
                  ref.watch(favoritesProvider).contains(widget.id)
                      ? Icons.favorite
                      : Icons.favorite_border,
                  color: brandGreen)),
          PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'report') _request.then(_report);
              },
              itemBuilder: (_) => [
                    PopupMenuItem(
                        value: 'report',
                        child: Text(uiText(context, 'Report listing')))
                  ]),
          const BrandActions(),
        ]),
        body: FutureBuilder<Property>(
            future: _request,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                    child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: InlineNotice(
                            apiMessage(snapshot.error!,
                                'This home is not available right now.'),
                            icon: Icons.home_work_outlined)));
              }
              if (!snapshot.hasData) return const LoadingPane();
              final property = snapshot.data!;
              return SingleChildScrollView(
                  child: ConstrainedPage(
                      maxWidth: 1100,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            PropertyGallery(
                                images: property.images,
                                videos: property.videos),
                            const SizedBox(height: 24),
                            Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                runSpacing: 12,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  SizedBox(
                                      width: MediaQuery.sizeOf(context).width >
                                              700
                                          ? 720
                                          : MediaQuery.sizeOf(context).width -
                                              80,
                                      child: Text(property.title,
                                          style: Theme.of(context)
                                              .textTheme
                                              .headlineSmall
                                              ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                  color: brandInk))),
                                  if (property.verified) const VerifiedBadge(),
                                ]),
                            const SizedBox(height: 7),
                            Row(children: [
                              const Icon(Icons.location_on_outlined,
                                  size: 18, color: brandGreen),
                              const SizedBox(width: 5),
                              Expanded(
                                  child: Text(_publicLocation(property),
                                      style: const TextStyle(
                                          color: Colors.blueGrey,
                                          fontSize: 16)))
                            ]),
                            const SizedBox(height: 12),
                            Row(children: [
                              Text(
                                  '${bdt(property.rent)} / ${uiText(context, 'month')}',
                                  style: const TextStyle(
                                      color: brandGreen,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(width: 12),
                              if (!property.available)
                                Chip(
                                    label: Text(uiText(context, 'Unavailable')))
                            ]),
                            const SizedBox(height: 12),
                            Text(
                                property.availableFrom == null
                                    ? tr(context).availableNow
                                    : uiText(context, 'Available from {date}', {
                                        'date':
                                            humanDate(property.availableFrom)
                                      }),
                                style: const TextStyle(color: Colors.blueGrey)),
                            const SizedBox(height: 22),
                            Wrap(spacing: 10, runSpacing: 8, children: [
                              _Stat(Icons.bed_outlined,
                                  '${property.beds} ${tr(context).bedrooms.toLowerCase()}'),
                              _Stat(Icons.bathtub_outlined,
                                  '${property.baths} ${tr(context).bathrooms.toLowerCase()}'),
                              _Stat(Icons.square_foot,
                                  '${numberFormat.format(property.sqft)} ${uiText(context, 'sqft')}'),
                              _Stat(
                                  Icons.apartment_outlined,
                                  property.floorNumber == null
                                      ? uiText(context, 'Floor not specified')
                                      : uiText(context, 'Floor {floor}',
                                          {'floor': property.floorNumber})),
                              _Stat(Icons.balcony_outlined,
                                  '${property.balconies} ${uiText(context, 'Balconies')}'),
                              _Stat(Icons.chair_outlined,
                                  uiText(context, property.furnishing)),
                              _Stat(Icons.home_outlined,
                                  uiText(context, property.category)),
                            ]),
                            const SizedBox(height: 26),
                            _SectionCard(
                                title: tr(context).costs,
                                child: Column(children: [
                                  _CostRow(tr(context).rent,
                                      '${bdt(property.rent)} / ${uiText(context, 'month')}'),
                                  _CostRow(uiText(context, 'Advance payment'),
                                      bdt(property.advance)),
                                  _CostRow(
                                      uiText(context, 'Security deposit'),
                                      property.deposit == null
                                          ? uiText(context, 'Not specified')
                                          : bdt(property.deposit!)),
                                  _CostRow(
                                      uiText(context, 'Monthly service charge'),
                                      bdt(property.serviceCharge)),
                                  _CostRow(
                                      uiText(context, 'Electricity'),
                                      _optionalCost(
                                          property.electricityCharge)),
                                  _CostRow(uiText(context, 'Gas'),
                                      _optionalCost(property.gasCharge)),
                                  _CostRow(uiText(context, 'Water'),
                                      _optionalCost(property.waterCharge)),
                                  _CostRow(uiText(context, 'Other charges'),
                                      _optionalCost(property.otherCharges)),
                                ])),
                            const SizedBox(height: 20),
                            _SectionCard(
                                title: tr(context).facilities,
                                child: property.facilities.isEmpty
                                    ? Text(uiText(context,
                                        'The owner has not added any facilities.'))
                                    : Wrap(
                                        spacing: 9,
                                        runSpacing: 8,
                                        children: property.facilities
                                            .map((facility) => Chip(
                                                avatar: Icon(
                                                    _facilityIcon(facility),
                                                    size: 17,
                                                    color: brandGreen),
                                                label: Text(
                                                    uiText(context, facility))))
                                            .toList())),
                            const SizedBox(height: 20),
                            _SectionCard(
                                title: tr(context).description,
                                child: Text(property.description,
                                    style: const TextStyle(
                                        height: 1.65, fontSize: 15))),
                            const SizedBox(height: 20),
                            _SectionCard(
                                title: tr(context).location,
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(_publicLocation(property),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600)),
                                      const SizedBox(height: 12),
                                      _PropertyMap(property: property),
                                    ])),
                            const SizedBox(height: 20),
                            _SectionCard(
                                title: uiText(context, 'Property owner'),
                                child: Row(children: [
                                  const CircleAvatar(
                                      backgroundColor: Color(0xffe9f1ed),
                                      child: Icon(Icons.person_outline,
                                          color: brandGreen)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(property.ownerName,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700)),
                                        const SizedBox(height: 4),
                                        Text(
                                            property.ownerVerified
                                                ? uiText(context,
                                                    'Identity verified')
                                                : uiText(context,
                                                    'Property contact'),
                                            style: const TextStyle(
                                                color: Colors.blueGrey))
                                      ])),
                                  if (property.ownerVerified)
                                    const VerifiedBadge(small: true),
                                ])),
                            const SizedBox(height: 90),
                          ])));
            }),
        bottomNavigationBar: SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: ConstrainedPage(
                    maxWidth: 1000,
                    padding: EdgeInsets.zero,
                    child: Row(children: [
                      Expanded(
                          child: OutlinedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _requestVisitFromFuture(),
                              icon: const Icon(Icons.calendar_month_outlined),
                              label: Text(tr(context).requestVisit),
                              style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(50)))),
                      const SizedBox(width: 10),
                      Expanded(
                          child: FilledButton.icon(
                              onPressed:
                                  _busy ? null : () => _contactFromFuture(),
                              icon: _busy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2))
                                  : const Icon(Icons.chat_bubble_outline),
                              label: Text(tr(context).contactOwner),
                              style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(50)))),
                    ])))),
      );

  Future<void> _contactFromFuture() async {
    final property = await _request;
    if (mounted) await _contact(property);
  }

  Future<void> _requestVisitFromFuture() async {
    final property = await _request;
    if (mounted) await _requestVisit(property);
  }

  String _publicLocation(Property p) =>
      [p.publicAddress, p.neighborhood, p.area, p.city]
          .whereType<String>()
          .where((x) => x.trim().isNotEmpty)
          .toSet()
          .join(', ');
  String _optionalCost(int? value) =>
      value == null ? uiText(context, 'Not specified') : bdt(value);
}

class PropertyGallery extends StatefulWidget {
  const PropertyGallery(
      {super.key, required this.images, required this.videos});
  final List<String> images, videos;
  @override
  State<PropertyGallery> createState() => _PropertyGalleryState();
}

class _PropertyGalleryState extends State<PropertyGallery> {
  int _index = 0;
  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    return SizedBox(
        height: MediaQuery.sizeOf(context).width > 700 ? 450 : 290,
        child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(fit: StackFit.expand, children: [
              if (images.isEmpty)
                const PropertyImage()
              else
                PageView.builder(
                    itemCount: images.length,
                    onPageChanged: (index) => setState(() => _index = index),
                    itemBuilder: (_, index) => GestureDetector(
                        onTap: () => _showGallery(context, index),
                        child: PropertyImage(url: images[index]))),
              if (images.isNotEmpty)
                Positioned(
                    right: 14,
                    bottom: 14,
                    child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20)),
                        child: Text('${_index + 1} / ${images.length}',
                            style: const TextStyle(color: Colors.white)))),
              if (widget.videos.isNotEmpty)
                Positioned(
                    left: 14,
                    bottom: 14,
                    child: FilledButton.tonalIcon(
                        onPressed: () => launchUrl(
                            Uri.parse(widget.videos.first),
                            mode: LaunchMode.externalApplication),
                        icon: const Icon(Icons.play_circle_outline),
                        label: Text(uiText(context, 'Watch walkthrough')))),
            ])));
  }

  void _showGallery(BuildContext context, int initial) => showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (context) => Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(children: [
            PageView.builder(
                controller: PageController(initialPage: initial),
                itemCount: widget.images.length,
                itemBuilder: (_, i) => InteractiveViewer(
                    child: Center(
                        child: PropertyImage(
                            url: widget.images[i], fit: BoxFit.contain)))),
            Positioned(
                top: 12,
                right: 12,
                child: IconButton(
                    color: Colors.white,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close))),
          ])));
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Chip(
      avatar: Icon(icon, size: 17, color: brandGreen),
      label: Text(uiText(context, text)));
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(uiText(context, title),
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800, color: brandInk)),
            const SizedBox(height: 14),
            child
          ])));
}

class _CostRow extends StatelessWidget {
  const _CostRow(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(
            child: Text(uiText(context, label),
                style: const TextStyle(color: Colors.blueGrey))),
        Text(value,
            style:
                const TextStyle(fontWeight: FontWeight.w700, color: brandInk))
      ]));
}

class _PropertyMap extends StatelessWidget {
  const _PropertyMap({required this.property});
  final Property property;
  @override
  Widget build(BuildContext context) {
    final lat = property.latitude, lng = property.longitude;
    final hasCoordinates = lat != null && lng != null;
    final address = [property.publicAddress, property.area, property.city]
        .whereType<String>()
        .where((part) => part.isNotEmpty)
        .join(', ');
    final search = Uri.https('www.google.com', '/maps/search/',
        {'api': '1', 'query': hasCoordinates ? '$lat,$lng' : address});
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (hasCoordinates && AmarGhorApi.googleMapsApiKey.isNotEmpty)
        ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
                height: 300,
                child: GoogleMap(
                  initialCameraPosition:
                      CameraPosition(target: LatLng(lat, lng), zoom: 15),
                  markers: {
                    Marker(
                        markerId: const MarkerId('property'),
                        position: LatLng(lat, lng))
                  },
                  zoomControlsEnabled: false,
                  myLocationButtonEnabled: false,
                )))
      else
        Container(
            height: 170,
            width: double.infinity,
            decoration: BoxDecoration(
                color: const Color(0xffe9f1ed),
                borderRadius: BorderRadius.circular(16)),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.map_outlined, size: 42, color: brandGreen),
              const SizedBox(height: 8),
              Text(
                  uiText(context,
                      hasCoordinates ? 'Map preview' : 'Public area only'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(
                  uiText(context,
                      'The exact address is shared by the property owner.'),
                  style: TextStyle(color: Colors.blueGrey))
            ])),
      Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
              onPressed: address.isEmpty
                  ? null
                  : () =>
                      launchUrl(search, mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new),
              label: Text(uiText(context, 'Open map')))),
      if (hasCoordinates && AmarGhorApi.googleMapsApiKey.isEmpty)
        Text(
            uiText(context,
                'Add a Google Maps API key to show the interactive map.'),
            style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
    ]);
  }
}

IconData _facilityIcon(String facility) {
  final value = facility.toLowerCase();
  if (value.contains('lift')) return Icons.elevator_outlined;
  if (value.contains('park')) return Icons.local_parking_outlined;
  if (value.contains('balcony')) return Icons.balcony_outlined;
  if (value.contains('security')) return Icons.security_outlined;
  if (value.contains('water')) return Icons.water_drop_outlined;
  if (value.contains('gas')) return Icons.local_fire_department_outlined;
  if (value.contains('furnish')) return Icons.chair_outlined;
  return Icons.check_circle_outline;
}
