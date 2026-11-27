import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../providers.dart';
import 'ui.dart';

class PublishScreen extends ConsumerStatefulWidget {
  const PublishScreen({super.key, this.listingId});
  final int? listingId;
  @override
  ConsumerState<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends ConsumerState<PublishScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{};
  final _picker = ImagePicker();
  final _photos = <XFile>[];
  final _facilities = <String>{};
  bool _busy = false, _loading = false, _isAvailableNow = true;
  String _category = 'Family', _type = 'Apartment', _furnishing = 'Unfurnished';
  DateTime? _availableFrom;
  String? _error;
  static const _facilityOptions = [
    'Lift',
    'Parking',
    'Balcony',
    'Generator',
    'Security',
    'Pipeline gas',
    'Cylinder gas',
    'Water'
  ];
  static const _numberKeys = {
    'rent_bdt',
    'advance_bdt',
    'deposit_bdt',
    'service_charge_bdt',
    'electricity_charge_bdt',
    'gas_charge_bdt',
    'water_charge_bdt',
    'other_charges_bdt',
    'bedrooms',
    'bathrooms',
    'floor_area_sqft',
    'floor_number',
    'balconies'
  };

  TextEditingController _field(String key) =>
      _fields.putIfAbsent(key, () => TextEditingController());

  @override
  void initState() {
    super.initState();
    for (final key in [
      'title',
      'description',
      'division',
      'district',
      'city',
      'thana',
      'area',
      'neighborhood',
      'public_address',
      'latitude',
      'longitude',
      ..._numberKeys
    ]) {
      _field(key);
    }
    _field('rent_bdt').text = '25000';
    _field('bedrooms').text = '2';
    _field('bathrooms').text = '1';
    _field('floor_area_sqft').text = '900';
    if (widget.listingId != null) {
      _loading = true;
      _loadListing();
    }
  }

  Future<void> _loadListing() async {
    try {
      final p = await ref.read(apiProvider).property(widget.listingId!);
      final values = <String, Object?>{
        'title': p.title,
        'description': p.description,
        'division': p.division,
        'district': p.district,
        'city': p.city,
        'thana': p.thana,
        'area': p.area,
        'neighborhood': p.neighborhood,
        'public_address': p.publicAddress,
        'latitude': p.latitude,
        'longitude': p.longitude,
        'rent_bdt': p.rent,
        'advance_bdt': p.advance,
        'deposit_bdt': p.deposit,
        'service_charge_bdt': p.serviceCharge,
        'electricity_charge_bdt': p.electricityCharge,
        'gas_charge_bdt': p.gasCharge,
        'water_charge_bdt': p.waterCharge,
        'other_charges_bdt': p.otherCharges,
        'bedrooms': p.beds,
        'bathrooms': p.baths,
        'floor_area_sqft': p.sqft,
        'floor_number': p.floorNumber,
        'balconies': p.balconies,
      };
      for (final entry in values.entries) {
        _field(entry.key).text = entry.value?.toString() ?? '';
      }
      _category = p.category;
      _type = p.propertyType;
      _furnishing = p.furnishing;
      _facilities.addAll(p.facilities);
      _availableFrom = p.availableFrom;
      _isAvailableNow = p.availableFrom == null;
    } catch (error) {
      _error =
          apiMessage(error, 'The listing could not be loaded for editing.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validate(String? value, String key) {
    final text = value?.trim() ?? '';
    if (key == 'title' && text.length < 8) {
      return 'Enter a title of at least 8 characters.';
    }
    if (key == 'description' && text.length < 30) {
      return 'Add at least 30 characters describing the home.';
    }
    if (['division', 'district', 'city', 'area'].contains(key) &&
        text.length < 2) {
      return 'This location field is required.';
    }
    if (_numberKeys.contains(key) &&
        text.isNotEmpty &&
        num.tryParse(text) == null) {
      return 'Enter a valid number.';
    }
    if (['rent_bdt', 'bedrooms', 'bathrooms', 'floor_area_sqft']
            .contains(key) &&
        text.isEmpty) {
      return 'This field is required.';
    }
    if (key == 'rent_bdt' && (int.tryParse(text) ?? 0) <= 0) {
      return 'Rent must be greater than zero.';
    }
    if (key == 'floor_area_sqft' && (int.tryParse(text) ?? 0) <= 0) {
      return 'Area must be greater than zero.';
    }
    if (key == 'latitude' &&
        text.isNotEmpty &&
        ((double.tryParse(text) ?? 999) < -90 ||
            (double.tryParse(text) ?? 999) > 90)) {
      return 'Latitude must be between -90 and 90.';
    }
    if (key == 'longitude' &&
        text.isNotEmpty &&
        ((double.tryParse(text) ?? 999) < -180 ||
            (double.tryParse(text) ?? 999) > 180)) {
      return 'Longitude must be between -180 and 180.';
    }
    return null;
  }

  Widget _input(String key, String label, {int lines = 1, String? hint}) =>
      TextFormField(
        controller: _field(key),
        maxLines: lines,
        keyboardType:
            _numberKeys.contains(key) || key == 'latitude' || key == 'longitude'
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
        validator: (value) => _validate(value, key),
        decoration: InputDecoration(
            labelText: uiText(context, label),
            hintText: hint == null ? null : uiText(context, hint)),
      );

  Widget _pair(BuildContext context, String a, String b, String labelA,
          String labelB) =>
      LayoutBuilder(builder: (context, box) {
        final children = <Widget>[_input(a, labelA), _input(b, labelB)];
        return box.maxWidth < 540
            ? Column(children: [
                children[0],
                const SizedBox(height: 10),
                children[1]
              ])
            : Row(children: [
                Expanded(child: children[0]),
                const SizedBox(width: 12),
                Expanded(child: children[1])
              ]);
      });

  Future<void> _selectPhotos() async {
    final images =
        await _picker.pickMultiImage(imageQuality: 88, maxWidth: 2400);
    if (images.isEmpty || !mounted) return;
    final total = _photos.length + images.length;
    setState(() => _photos
        .addAll(images.take((30 - _photos.length).clamp(0, 30).toInt())));
    if (total > 30 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              uiText(context, 'A listing can include at most 30 images.'))));
    }
  }

  String _mime(XFile file) {
    final type = file.mimeType;
    if (type == 'image/png' || type == 'image/webp') return type!;
    if (file.name.toLowerCase().endsWith('.png')) return 'image/png';
    if (file.name.toLowerCase().endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  int? _nullableInt(String key) => int.tryParse(_field(key).text.trim());
  double? _nullableDouble(String key) =>
      double.tryParse(_field(key).text.trim());

  void _setMapLocation(LatLng location) {
    _field('latitude').text = location.latitude.toStringAsFixed(6);
    _field('longitude').text = location.longitude.toStringAsFixed(6);
    setState(() {});
  }

  Widget _locationPicker() {
    if (AmarGhorApi.googleMapsApiKey.isEmpty) {
      return InlineNotice(
        uiText(
            context, 'Add a Google Maps API key to show the interactive map.'),
        icon: Icons.map_outlined,
      );
    }
    final latitude = _nullableDouble('latitude');
    final longitude = _nullableDouble('longitude');
    final location = latitude != null && longitude != null
        ? LatLng(latitude, longitude)
        : const LatLng(23.8103, 90.4125);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
          uiText(context,
              'Tap the map or drag the pin to mark the property location.'),
          style: const TextStyle(color: Colors.blueGrey)),
      const SizedBox(height: 8),
      SizedBox(
        height: 260,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: GoogleMap(
            initialCameraPosition: CameraPosition(
                target: location, zoom: latitude == null ? 11 : 15),
            mapToolbarEnabled: false,
            myLocationButtonEnabled: false,
            markers: latitude == null || longitude == null
                ? const {}
                : {
                    Marker(
                        markerId: const MarkerId('property-location'),
                        position: location,
                        draggable: true,
                        onDragEnd: _setMapLocation)
                  },
            onTap: _setMapLocation,
          ),
        ),
      ),
      const SizedBox(height: 8),
      if (latitude != null && longitude != null)
        Text('${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}',
            style: const TextStyle(color: Colors.blueGrey)),
    ]);
  }

  Map<String, dynamic> _payload() => {
        for (final key in [
          'title',
          'description',
          'division',
          'district',
          'city',
          'area'
        ])
          key: _field(key).text.trim(),
        'thana': _field('thana').text.trim(),
        'neighborhood': _field('neighborhood').text.trim(),
        'public_address': _field('public_address').text.trim().isEmpty
            ? null
            : _field('public_address').text.trim(),
        'latitude': _nullableDouble('latitude'),
        'longitude': _nullableDouble('longitude'),
        'property_type': _type,
        'category': _category,
        'rent_bdt': _nullableInt('rent_bdt'),
        'advance_bdt': _nullableInt('advance_bdt') ?? 0,
        'deposit_bdt': _nullableInt('deposit_bdt'),
        'service_charge_bdt': _nullableInt('service_charge_bdt') ?? 0,
        'electricity_charge_bdt': _nullableInt('electricity_charge_bdt'),
        'gas_charge_bdt': _nullableInt('gas_charge_bdt'),
        'water_charge_bdt': _nullableInt('water_charge_bdt'),
        'other_charges_bdt': _nullableInt('other_charges_bdt'),
        'bedrooms': _nullableInt('bedrooms'),
        'bathrooms': _nullableInt('bathrooms'),
        'floor_area_sqft': _nullableInt('floor_area_sqft'),
        'floor_number': _nullableInt('floor_number'),
        'balconies': _nullableInt('balconies') ?? 0,
        'furnishing': _furnishing,
        'facilities': _facilities.toList(),
        'available_from': _isAvailableNow
            ? null
            : _availableFrom?.toIso8601String().substring(0, 10),
      };

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final session = ref.read(authProvider);
    if (session == null ||
        !session.user.roles
            .any((role) => role == 'landlord' || role == 'agent')) {
      setState(() => _error = uiText(context,
          'Sign in with a landlord or agent account to publish a home.'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final values = _payload();
      final property = widget.listingId == null
          ? await ref.read(apiProvider).createListing(values)
          : await ref
              .read(apiProvider)
              .updateListing(widget.listingId!, values);
      var uploaded = 0;
      for (final image in _photos) {
        final sign =
            await ref.read(apiProvider).signUpload(image, _mime(image));
        await ref.read(apiProvider).uploadSigned(image, sign);
        await ref.read(apiProvider).attachMedia(property.id, sign,
            video: false,
            cover: uploaded == 0 && property.images.isEmpty,
            position: property.images.length + uploaded);
        uploaded++;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(uploaded == 0
              ? 'Listing submitted for review.'
              : 'Listing and $uploaded photo${uploaded == 1 ? '' : 's'} submitted for review.')));
      context.go('/manage');
    } catch (error) {
      if (mounted) {
        setState(() =>
            _error = apiMessage(error, 'Check each field and try again.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAvailableDate() async {
    final day = await showDatePicker(
        context: context,
        initialDate: _availableFrom ?? DateTime.now(),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)));
    if (day != null) {
      setState(() {
        _availableFrom = day;
        _isAvailableNow = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(
                widget.listingId == null ? 'Publish a home' : 'Edit listing'),
            actions: const [BrandActions()]),
        body: _loading
            ? const LoadingPane()
            : Center(
                child: ConstrainedPage(
                    maxWidth: 760,
                    padding: const EdgeInsets.all(20),
                    child: Form(
                        key: _formKey,
                        child: ListView(children: [
                          Text(
                              widget.listingId == null
                                  ? uiText(
                                      context, 'Tell renters about your place')
                                  : uiText(context, 'Update property details'),
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: brandInk)),
                          const SizedBox(height: 7),
                          Text(uiText(context,
                              'New and edited listings are reviewed before renters see the updated details.')),
                          const SizedBox(height: 22),
                          _FormHeading(uiText(context, 'Property information')),
                          _input('title', 'Listing title',
                              hint: 'Sunny 2-bedroom home near Mirpur 10'),
                          const SizedBox(height: 12),
                          _input('description', 'Full description', lines: 5),
                          const SizedBox(height: 18),
                          _FormHeading(uiText(context, 'Location')),
                          _pair(context, 'division', 'district', 'Division',
                              'District'),
                          const SizedBox(height: 10),
                          _pair(context, 'city', 'thana', 'City',
                              'Thana / Upazila'),
                          const SizedBox(height: 10),
                          _pair(context, 'area', 'neighborhood', 'Area',
                              'Neighbourhood'),
                          const SizedBox(height: 10),
                          _input('public_address', 'Public address (optional)'),
                          const SizedBox(height: 10),
                          _pair(context, 'latitude', 'longitude',
                              'Latitude (optional)', 'Longitude (optional)'),
                          const SizedBox(height: 10),
                          _locationPicker(),
                          const SizedBox(height: 18),
                          _FormHeading(uiText(
                              context, 'Rent and separate charges (BDT)')),
                          _pair(context, 'rent_bdt', 'advance_bdt',
                              'Monthly rent*', 'Advance payment'),
                          const SizedBox(height: 10),
                          _pair(
                              context,
                              'deposit_bdt',
                              'service_charge_bdt',
                              'Security deposit (optional)',
                              'Monthly service charge'),
                          const SizedBox(height: 10),
                          _pair(
                              context,
                              'electricity_charge_bdt',
                              'gas_charge_bdt',
                              'Electricity (optional)',
                              'Gas (optional)'),
                          const SizedBox(height: 10),
                          _pair(
                              context,
                              'water_charge_bdt',
                              'other_charges_bdt',
                              'Water (optional)',
                              'Other charges'),
                          const SizedBox(height: 18),
                          _FormHeading(uiText(context, 'Home details')),
                          Wrap(spacing: 12, runSpacing: 10, children: [
                            _selectField(
                                'Rental category',
                                _category,
                                const [
                                  'Family',
                                  'Bachelor',
                                  'Sublet',
                                  'Shared Room'
                                ],
                                (value) => setState(
                                    () => _category = value ?? _category)),
                            _selectField(
                                'Property type',
                                _type,
                                const [
                                  'Apartment',
                                  'Independent House',
                                  'Room',
                                  'Shared Room',
                                  'Studio',
                                  'Other'
                                ],
                                (value) =>
                                    setState(() => _type = value ?? _type)),
                            _selectField(
                                'Furnishing',
                                _furnishing,
                                const [
                                  'Furnished',
                                  'Semi-furnished',
                                  'Unfurnished'
                                ],
                                (value) => setState(
                                    () => _furnishing = value ?? _furnishing)),
                          ]),
                          const SizedBox(height: 10),
                          _pair(context, 'bedrooms', 'bathrooms', 'Bedrooms*',
                              'Bathrooms*'),
                          const SizedBox(height: 10),
                          _pair(context, 'floor_area_sqft', 'floor_number',
                              'Floor area (sq ft)*', 'Floor number'),
                          const SizedBox(height: 10),
                          _input('balconies', 'Balconies'),
                          const SizedBox(height: 10),
                          Align(
                              alignment: Alignment.centerLeft,
                              child: Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: _facilityOptions
                                      .map((facility) => FilterChip(
                                          label:
                                              Text(uiText(context, facility)),
                                          selected:
                                              _facilities.contains(facility),
                                          onSelected: (enabled) => setState(() {
                                                enabled
                                                    ? _facilities.add(facility)
                                                    : _facilities
                                                        .remove(facility);
                                              })))
                                      .toList())),
                          const SizedBox(height: 18),
                          _FormHeading(
                              uiText(context, 'Availability and photos')),
                          CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(uiText(context, 'Available now')),
                              value: _isAvailableNow,
                              onChanged: (value) => setState(() {
                                    _isAvailableNow = value ?? true;
                                    if (_isAvailableNow) _availableFrom = null;
                                  })),
                          if (!_isAvailableNow)
                            Align(
                                alignment: Alignment.centerLeft,
                                child: OutlinedButton.icon(
                                    onPressed: _pickAvailableDate,
                                    icon: const Icon(
                                        Icons.calendar_month_outlined),
                                    label: Text(_availableFrom == null
                                        ? uiText(
                                            context, 'Choose available date')
                                        : uiText(
                                            context, 'Available from {date}', {
                                            'date': humanDate(_availableFrom)
                                          })))),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                              onPressed: _busy ? null : _selectPhotos,
                              icon: const Icon(
                                  Icons.add_photo_alternate_outlined),
                              label: Text(uiText(
                                  context,
                                  'Add photos ({count}/30)',
                                  {'count': _photos.length}))),
                          if (_photos.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            ..._photos.asMap().entries.map((entry) => ListTile(
                                dense: true,
                                leading: const Icon(Icons.image_outlined,
                                    color: brandGreen),
                                title: Text(entry.value.name),
                                trailing: IconButton(
                                    onPressed: () => setState(
                                        () => _photos.removeAt(entry.key)),
                                    icon: const Icon(Icons.close)))),
                          ],
                          if (_error != null)
                            Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: InlineNotice(uiText(context, _error!),
                                    icon: Icons.error_outline)),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                              onPressed: _busy ? null : _submit,
                              icon: _busy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2))
                                  : const Icon(Icons.send_outlined),
                              label: Text(uiText(
                                  context,
                                  _busy
                                      ? 'Saving listing…'
                                      : 'Submit for review')),
                              style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(52))),
                          const SizedBox(height: 24),
                        ])))),
      );

  Widget _selectField(String label, String value, List<String> values,
          ValueChanged<String?> onChanged) =>
      SizedBox(
          width: 225,
          child: DropdownButtonFormField<String>(
              initialValue: value,
              isExpanded: true,
              decoration: InputDecoration(labelText: uiText(context, label)),
              items: values
                  .map((item) => DropdownMenuItem(
                      value: item, child: Text(uiText(context, item))))
                  .toList(),
              onChanged: onChanged));
}

class _FormHeading extends StatelessWidget {
  const _FormHeading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(uiText(context, text),
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800, color: brandGreen)));
}
