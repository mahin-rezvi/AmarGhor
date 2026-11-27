import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../api.dart';
import '../providers.dart';
import 'ui.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initialFilters = const {}});
  final Map<String, dynamic> initialFilters;
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _fields = <String, TextEditingController>{};
  final _facilities = <String>{};
  Timer? _debounce;
  String? _category, _propertyType, _furnishing;
  String _sort = 'relevant';
  bool _availableNow = false;
  bool _mapView = false;
  int? _selectedMapPropertyId;
  DateTime? _availableFrom;
  double _sliderLow = 0, _sliderHigh = 200000;
  int _page = 1;
  late Future<PropertyPage> _request;
  static const _textFields = [
    'division',
    'district',
    'city',
    'thana',
    'area',
    'neighborhood'
  ];
  static const _facilityOptions = [
    'Lift',
    'Parking',
    'Balcony',
    'Generator',
    'Security',
    'Furnished',
    'Unfurnished',
    'Pipeline gas',
    'Cylinder gas',
    'Water'
  ];

  TextEditingController field(String key) =>
      _fields.putIfAbsent(key, () => TextEditingController());

  @override
  void initState() {
    super.initState();
    for (final key in [
      'q',
      'min_rent',
      'max_rent',
      'min_bedrooms',
      'max_bedrooms',
      'bathrooms',
      'min_area_sqft',
      'max_area_sqft',
      ..._textFields
    ]) {
      field(key).text = widget.initialFilters[key]?.toString() ?? '';
    }
    _category = widget.initialFilters['category']?.toString();
    _propertyType = widget.initialFilters['property_type']?.toString();
    _furnishing = widget.initialFilters['furnishing']?.toString();
    _sort = widget.initialFilters['sort']?.toString() ?? 'relevant';
    _availableNow =
        widget.initialFilters['available_now']?.toString() == 'true';
    _availableFrom = DateTime.tryParse(
        widget.initialFilters['available_from']?.toString() ?? '');
    final initialFacility = widget.initialFilters['facility'];
    if (initialFacility is List) {
      _facilities.addAll(initialFacility.map((e) => e.toString()));
    }
    if (initialFacility is String) _facilities.add(initialFacility);
    _sliderLow = double.tryParse(field('min_rent').text) ?? 0;
    _sliderHigh = double.tryParse(field('max_rent').text) ?? 200000;
    _request = _search();
    field('q').addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onQueryChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (mounted) {
        setState(() {
          _page = 1;
          _request = _search();
        });
      }
    });
  }

  Map<String, dynamic> get _filters => {
        if (field('q').text.trim().isNotEmpty) 'q': field('q').text.trim(),
        for (final key in [
          'min_rent',
          'max_rent',
          'min_bedrooms',
          'max_bedrooms',
          'bathrooms',
          'min_area_sqft',
          'max_area_sqft'
        ])
          if (int.tryParse(field(key).text) != null)
            key: int.parse(field(key).text),
        for (final key in _textFields)
          if (field(key).text.trim().isNotEmpty) key: field(key).text.trim(),
        if (_category != null) 'category': _category,
        if (_propertyType != null) 'property_type': _propertyType,
        if (_furnishing != null) 'furnishing': _furnishing,
        if (_facilities.isNotEmpty) 'facility': _facilities.toList(),
        if (_availableNow) 'available_now': true,
        if (_availableFrom != null)
          'available_from': _availableFrom!.toIso8601String().substring(0, 10),
        'sort': _sort,
        'page': _page,
        'page_size': _mapView ? 48 : 12,
      };

  Future<PropertyPage> _search() =>
      ref.read(apiProvider).search(filters: _filters);
  void _apply() => setState(() {
        _page = 1;
        _request = _search();
      });
  RangeValues get _sliderValues {
    final low = _sliderLow.clamp(0.0, 199999.0).toDouble();
    final high = _sliderHigh.clamp(low + 1, 200000.0).toDouble();
    return RangeValues(low, high);
  }

  void _clear() {
    _debounce?.cancel();
    for (final controller in _fields.values) {
      controller.clear();
    }
    setState(() {
      _category = null;
      _propertyType = null;
      _furnishing = null;
      _sort = 'newest';
      _availableNow = false;
      _availableFrom = null;
      _facilities.clear();
      _sliderLow = 0;
      _sliderHigh = 200000;
      _page = 1;
      _request = _search();
    });
  }

  void _toggleMapView() {
    setState(() {
      _mapView = !_mapView;
      _selectedMapPropertyId = null;
      _page = 1;
      _request = _search();
    });
  }

  void _removeFilter(String key) {
    setState(() {
      if (_textFields.contains(key) || _fields.containsKey(key)) {
        field(key).clear();
      }
      if (key == 'category') _category = null;
      if (key == 'property_type') _propertyType = null;
      if (key == 'furnishing') _furnishing = null;
      if (key == 'available_now') _availableNow = false;
      if (key == 'available_from') _availableFrom = null;
      if (key.startsWith('facility:')) _facilities.remove(key.substring(9));
      _page = 1;
      _request = _search();
    });
  }

  List<(String, String)> get _chips {
    final chips = <(String, String)>[];
    for (final key in [
      'q',
      ..._textFields,
      'min_rent',
      'max_rent',
      'min_bedrooms',
      'max_bedrooms',
      'bathrooms',
      'min_area_sqft',
      'max_area_sqft'
    ]) {
      final value = field(key).text.trim();
      if (value.isNotEmpty) {
        final label = {
              'q': 'Keyword',
              'min_rent': 'Min rent',
              'max_rent': 'Max rent',
              'min_bedrooms': 'Min bedrooms',
              'max_bedrooms': 'Max bedrooms',
              'bathrooms': 'Bathrooms',
              'min_area_sqft': 'Min sq ft',
              'max_area_sqft': 'Max sq ft',
              'division': 'Division',
              'district': 'District',
              'city': 'City',
              'thana': 'Thana',
              'area': 'Area',
              'neighborhood': 'Neighbourhood',
            }[key] ??
            key;
        chips.add((key, '${uiText(context, label)}: $value'));
      }
    }
    if (_category != null) {
      chips.add(('category', uiText(context, _category!)));
    }
    if (_propertyType != null) {
      chips.add(('property_type', uiText(context, _propertyType!)));
    }
    if (_furnishing != null) {
      chips.add(('furnishing', uiText(context, _furnishing!)));
    }
    for (final facility in _facilities) {
      chips.add(('facility:$facility', uiText(context, facility)));
    }
    if (_availableNow) {
      chips.add(('available_now', uiText(context, 'Available now')));
    }
    if (_availableFrom != null) {
      chips.add((
        'available_from',
        uiText(
            context, 'Available by {date}', {'date': humanDate(_availableFrom)})
      ));
    }
    return chips;
  }

  Future<void> _pickAvailableDate() async {
    final picked = await showDatePicker(
        context: context,
        initialDate: _availableFrom ?? DateTime.now(),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)));
    if (picked != null) {
      setState(() {
        _availableFrom = picked;
        _availableNow = false;
        _page = 1;
        _request = _search();
      });
    }
  }

  Widget _numberField(String key, String label, {double width = 132}) =>
      SizedBox(
          width: width,
          child: TextFormField(
              controller: field(key),
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: uiText(context, label)),
              onFieldSubmitted: (_) => _apply()));

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
          title: Text(loc.searchTitle,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            IconButton(
                tooltip: uiText(context, _mapView ? 'Show list' : 'Show map'),
                onPressed: _toggleMapView,
                icon: Icon(_mapView ? Icons.view_list : Icons.map_outlined)),
            TextButton(onPressed: _clear, child: Text(loc.clearAll)),
            const SizedBox(width: 8)
          ]),
      body: ConstrainedPage(
          maxWidth: 1280,
          padding: EdgeInsets.zero,
          child: Column(children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                child: Column(children: [
                  TextField(
                      controller: field('q'),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: loc.searchHint,
                          suffixIcon: IconButton(
                              onPressed: _apply,
                              icon: const Icon(Icons.search)))),
                  const SizedBox(height: 8),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Row(children: [
                      const Icon(Icons.tune, color: brandGreen),
                      const SizedBox(width: 8),
                      Text(loc.filters,
                          style: const TextStyle(fontWeight: FontWeight.w700))
                    ]),
                    childrenPadding: const EdgeInsets.only(bottom: 12),
                    children: [
                      Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(spacing: 9, runSpacing: 9, children: [
                            for (final key in _textFields)
                              SizedBox(
                                  width: 155,
                                  child: TextField(
                                      controller: field(key),
                                      decoration: InputDecoration(
                                          labelText: uiText(
                                              context,
                                              key[0].toUpperCase() +
                                                  key.substring(1))),
                                      onSubmitted: (_) => _apply())),
                          ])),
                      const SizedBox(height: 12),
                      Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                              spacing: 9,
                              runSpacing: 9,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _numberField('min_rent', 'Min rent (৳)'),
                                _numberField('max_rent', 'Max rent (৳)'),
                                _numberField('min_bedrooms', 'Min bedrooms',
                                    width: 145),
                                _numberField('max_bedrooms', 'Max bedrooms',
                                    width: 145),
                                _numberField('bathrooms', 'Bathrooms',
                                    width: 125),
                                _numberField('min_area_sqft', 'Min sq ft',
                                    width: 125),
                                _numberField('max_area_sqft', 'Max sq ft',
                                    width: 125),
                              ])),
                      if (MediaQuery.sizeOf(context).width > 520) ...[
                        const SizedBox(height: 8),
                        RangeSlider(
                            values: _sliderValues,
                            min: 0,
                            max: 200000,
                            divisions: 100,
                            labels:
                                RangeLabels(bdt(_sliderLow), bdt(_sliderHigh)),
                            onChanged: (range) => setState(() {
                                  _sliderLow = range.start;
                                  _sliderHigh = range.end;
                                }),
                            onChangeEnd: (range) {
                              field('min_rent').text = range.start.round() == 0
                                  ? ''
                                  : range.start.round().toString();
                              field('max_rent').text =
                                  range.end.round() == 200000
                                      ? ''
                                      : range.end.round().toString();
                              setState(() {
                                _page = 1;
                                _request = _search();
                              });
                            }),
                        Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                                uiText(context,
                                    'Monthly rent range: {low}–{high}', {
                                  'low': bdt(_sliderLow),
                                  'high': bdt(_sliderHigh)
                                }),
                                style:
                                    const TextStyle(color: Colors.blueGrey))),
                      ],
                      const SizedBox(height: 12),
                      Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _dropdown<String>(
                                    'category',
                                    loc.category,
                                    _category,
                                    const [
                                      'Family',
                                      'Bachelor',
                                      'Sublet',
                                      'Shared Room'
                                    ],
                                    (v) => setState(() {
                                          _category = v;
                                          _page = 1;
                                          _request = _search();
                                        })),
                                _dropdown<String>(
                                    'property_type',
                                    loc.propertyType,
                                    _propertyType,
                                    const [
                                      'Apartment',
                                      'Independent House',
                                      'Room',
                                      'Shared Room',
                                      'Studio',
                                      'Other'
                                    ],
                                    (v) => setState(() {
                                          _propertyType = v;
                                          _page = 1;
                                          _request = _search();
                                        })),
                                _dropdown<String>(
                                    'furnishing',
                                    loc.furnishing,
                                    _furnishing,
                                    const [
                                      'Furnished',
                                      'Semi-furnished',
                                      'Unfurnished'
                                    ],
                                    (v) => setState(() {
                                          _furnishing = v;
                                          _page = 1;
                                          _request = _search();
                                        })),
                                _dropdown<String>(
                                    'sort',
                                    loc.sort,
                                    _sort,
                                    const [
                                      'newest',
                                      'price_asc',
                                      'price_desc',
                                      'most_viewed',
                                      'relevant'
                                    ],
                                    (v) => setState(() {
                                          _sort = v ?? 'newest';
                                          _page = 1;
                                          _request = _search();
                                        }),
                                    labels: const [
                                      'Newest first',
                                      'Lowest price',
                                      'Highest price',
                                      'Most viewed',
                                      'Most relevant'
                                    ]),
                                FilterChip(
                                    label:
                                        Text(uiText(context, 'Available now')),
                                    selected: _availableNow,
                                    onSelected: (v) => setState(() {
                                          _availableNow = v;
                                          if (v) _availableFrom = null;
                                          _page = 1;
                                          _request = _search();
                                        })),
                                OutlinedButton.icon(
                                    onPressed: _pickAvailableDate,
                                    icon: const Icon(
                                        Icons.calendar_month_outlined),
                                    label: Text(_availableFrom == null
                                        ? uiText(context, 'Available by date')
                                        : uiText(
                                            context, 'Available by {date}', {
                                            'date': humanDate(_availableFrom)
                                          }))),
                              ])),
                      const SizedBox(height: 12),
                      Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: _facilityOptions
                                  .map((item) => FilterChip(
                                      label: Text(uiText(context, item)),
                                      selected: _facilities.contains(item),
                                      onSelected: (selected) => setState(() {
                                            selected
                                                ? _facilities.add(item)
                                                : _facilities.remove(item);
                                            _page = 1;
                                            _request = _search();
                                          })))
                                  .toList())),
                      const SizedBox(height: 10),
                      Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                              onPressed: _apply,
                              icon: const Icon(Icons.search),
                              label: Text(loc.explore))),
                    ],
                  ),
                  if (_chips.isNotEmpty)
                    Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                            spacing: 5,
                            runSpacing: 2,
                            children: _chips
                                .map((chip) => InputChip(
                                    label: Text(chip.$2),
                                    onDeleted: () => _removeFilter(chip.$1)))
                                .toList())),
                ])),
            const Divider(height: 1),
            Expanded(
                child: FutureBuilder<PropertyPage>(
                    future: _request,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return InlineNotice(
                            apiMessage(
                                snapshot.error!,
                                uiText(
                                    context, 'Could not load search results.')),
                            icon: Icons.wifi_off_rounded,
                            onRetry: _apply);
                      }
                      if (!snapshot.hasData) return const LoadingPane();
                      final page = snapshot.data!;
                      final pages = page.total == 0
                          ? 1
                          : (page.total / page.pageSize).ceil();
                      return Column(children: [
                        Padding(
                            padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                            child: Row(children: [
                              Expanded(
                                  child: Text('${page.total} ${loc.results}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: brandInk))),
                              if (pages > 1)
                                Text(
                                    uiText(context, 'Page {page} of {pages}',
                                        {'page': page.page, 'pages': pages}),
                                    style:
                                        const TextStyle(color: Colors.blueGrey))
                            ])),
                        if (page.items.isEmpty)
                          Expanded(
                              child: Center(
                                  child: Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: InlineNotice(loc.noResults,
                                          icon: Icons.search_off)))),
                        if (page.items.isNotEmpty)
                          Expanded(
                              child: _mapView
                                  ? _mapResults(page)
                                  : LayoutBuilder(builder: (context, box) {
                                      final columns = box.maxWidth > 980
                                          ? 3
                                          : box.maxWidth > 620
                                              ? 2
                                              : 1;
                                      return GridView.builder(
                                        padding: const EdgeInsets.fromLTRB(
                                            20, 4, 20, 16),
                                        itemCount: page.items.length,
                                        gridDelegate:
                                            SliverGridDelegateWithFixedCrossAxisCount(
                                                crossAxisCount: columns,
                                                crossAxisSpacing: 16,
                                                mainAxisSpacing: 16,
                                                childAspectRatio:
                                                    columns == 1 ? 1.08 : .8),
                                        itemBuilder: (_, index) => PropertyCard(
                                            property: page.items[index]),
                                      );
                                    })),
                        if (pages > 1)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    OutlinedButton.icon(
                                        onPressed: page.page <= 1
                                            ? null
                                            : () => setState(() {
                                                  _page--;
                                                  _request = _search();
                                                }),
                                        icon: const Icon(Icons.chevron_left),
                                        label:
                                            Text(uiText(context, 'Previous'))),
                                    const SizedBox(width: 12),
                                    OutlinedButton.icon(
                                        onPressed: page.page >= pages
                                            ? null
                                            : () => setState(() {
                                                  _page++;
                                                  _request = _search();
                                                }),
                                        icon: const Icon(Icons.chevron_right),
                                        label: Text(uiText(context, 'Next'))),
                                  ])),
                      ]);
                    })),
          ])),
      bottomNavigationBar: MediaQuery.sizeOf(context).width < 700
          ? const MainNavigation(selectedIndex: 1)
          : null,
    );
  }

  Widget _mapResults(PropertyPage page) {
    if (AmarGhorApi.googleMapsApiKey.isEmpty) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: InlineNotice(
                  uiText(context,
                      'Add a Google Maps API key to show the interactive map.'),
                  icon: Icons.map_outlined)));
    }
    final mapped = page.items
        .where((property) =>
            property.latitude != null && property.longitude != null)
        .toList();
    if (mapped.isEmpty) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: InlineNotice(
                  uiText(context,
                      'No homes in these results have a map location yet.'),
                  icon: Icons.location_off_outlined)));
    }
    final selected = mapped.cast<Property?>().firstWhere(
        (property) => property!.id == _selectedMapPropertyId,
        orElse: () => mapped.first);
    final selectedLocation = LatLng(selected!.latitude!, selected.longitude!);
    return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(children: [
              GoogleMap(
                initialCameraPosition: CameraPosition(
                    target: selectedLocation,
                    zoom: _selectedMapPropertyId == null ? 11 : 14),
                mapToolbarEnabled: false,
                myLocationButtonEnabled: false,
                markers: {
                  for (final property in mapped)
                    Marker(
                        markerId: MarkerId(property.id.toString()),
                        position:
                            LatLng(property.latitude!, property.longitude!),
                        infoWindow: InfoWindow(
                            title: property.title,
                            snippet: '${bdt(property.rent)} / month'),
                        onTap: () => setState(
                            () => _selectedMapPropertyId = property.id))
                },
                onTap: (_) => setState(() => _selectedMapPropertyId = null),
              ),
              if (_selectedMapPropertyId != null)
                Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(children: [
                              SizedBox(
                                  width: 76,
                                  height: 74,
                                  child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: PropertyImage(
                                          url: selected.images.isEmpty
                                              ? null
                                              : selected.images.first))),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                    Text(selected.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                    Text('${bdt(selected.rent)} / month',
                                        style: const TextStyle(
                                            color: brandGreen,
                                            fontWeight: FontWeight.w700)),
                                    Text('${selected.area}, ${selected.city}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            color: Colors.blueGrey))
                                  ])),
                              const SizedBox(width: 8),
                              FilledButton(
                                  onPressed: () =>
                                      context.push('/property/${selected.id}'),
                                  child: Text(uiText(context, 'View'))),
                              IconButton(
                                  tooltip: uiText(context, 'Close'),
                                  onPressed: () => setState(
                                      () => _selectedMapPropertyId = null),
                                  icon: const Icon(Icons.close))
                            ])))),
            ])));
  }

  Widget _dropdown<T>(String key, String label, T? value, List<T> values,
          ValueChanged<T?> onChanged,
          {List<String>? labels}) =>
      SizedBox(
          width: 180,
          child: DropdownButtonFormField<T>(
            initialValue: value,
            isExpanded: true,
            decoration: InputDecoration(labelText: uiText(context, label)),
            items: [
              for (var i = 0; i < values.length; i++)
                DropdownMenuItem<T>(
                    value: values[i],
                    child: Text(
                        uiText(context,
                            labels == null ? values[i].toString() : labels[i]),
                        overflow: TextOverflow.ellipsis))
            ],
            onChanged: onChanged,
          ));
}
