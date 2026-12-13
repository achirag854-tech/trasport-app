import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/core/utils/formatters.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

/// Three-step customer request form matching Specification Section 3:
/// 1. Location  2. Goods  3. Price and date -> Review & Publish
class CreateRequestScreen extends StatefulWidget {
  const CreateRequestScreen({super.key});

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  static const _draftKey = 'unsent_request_draft_v1';

  int _step = 0;
  bool _submitting = false;
  String? _error;

  // Step 1: Location
  final _pickupCityCtrl = TextEditingController();
  final _deliveryCityCtrl = TextEditingController();
  final _pickupAddrCtrl = TextEditingController();
  final _deliveryAddrCtrl = TextEditingController();
  final _senderNameCtrl = TextEditingController();
  final _senderPhoneCtrl = TextEditingController();
  final _receiverNameCtrl = TextEditingController();
  final _receiverPhoneCtrl = TextEditingController();
  bool _pickupPinSet = false;
  bool _deliveryPinSet = false;

  // Step 2: Goods
  String _goodsType = 'Ceramic Tiles';
  final _descCtrl = TextEditingController();
  final _weightCtrl = TextEditingController(text: '5');
  String _weightUnit = 'tonnes';
  final _qtyCtrl = TextEditingController(text: '100');
  final _dimensionsCtrl = TextEditingController(text: 'Standard pallets');
  String _vehicleType = 'Open Truck';
  bool _loadingUnloading = true;
  final _handlingCtrl = TextEditingController();
  final List<String> _photos = [];

  // Step 3: Price & Date
  DateTime _pickupAt = DateTime.now().add(const Duration(days: 1));
  DateTime _deadlineAt = DateTime.now().add(const Duration(days: 2));
  final _priceCtrl = TextEditingController(text: '8000');

  @override
  void initState() {
    super.initState();
    _loadDraft();
  }

  Future<void> _loadDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pickupCity = prefs.getString('${_draftKey}_pickupCity');
      if (pickupCity != null && mounted) {
        setState(() {
          _pickupCityCtrl.text = pickupCity;
          _deliveryCityCtrl.text = prefs.getString('${_draftKey}_deliveryCity') ?? '';
          _pickupAddrCtrl.text = prefs.getString('${_draftKey}_pickupAddr') ?? '';
          _deliveryAddrCtrl.text = prefs.getString('${_draftKey}_deliveryAddr') ?? '';
          _priceCtrl.text = prefs.getString('${_draftKey}_price') ?? '8000';
        });
      }
    } catch (_) {
      // Ignore draft storage errors in headless tests.
    }
  }

  Future<void> _saveDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('${_draftKey}_pickupCity', _pickupCityCtrl.text);
      await prefs.setString('${_draftKey}_deliveryCity', _deliveryCityCtrl.text);
      await prefs.setString('${_draftKey}_pickupAddr', _pickupAddrCtrl.text);
      await prefs.setString('${_draftKey}_deliveryAddr', _deliveryAddrCtrl.text);
      await prefs.setString('${_draftKey}_price', _priceCtrl.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Draft saved locally.')),
        );
      }
    } catch (_) {}
  }

  Future<void> _clearDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('${_draftKey}_pickupCity');
      await prefs.remove('${_draftKey}_deliveryCity');
      await prefs.remove('${_draftKey}_pickupAddr');
      await prefs.remove('${_draftKey}_deliveryAddr');
      await prefs.remove('${_draftKey}_price');
    } catch (_) {}
  }

  @override
  void dispose() {
    _pickupCityCtrl.dispose();
    _deliveryCityCtrl.dispose();
    _pickupAddrCtrl.dispose();
    _deliveryAddrCtrl.dispose();
    _senderNameCtrl.dispose();
    _senderPhoneCtrl.dispose();
    _receiverNameCtrl.dispose();
    _receiverPhoneCtrl.dispose();
    _descCtrl.dispose();
    _weightCtrl.dispose();
    _qtyCtrl.dispose();
    _dimensionsCtrl.dispose();
    _handlingCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  String? _validateStep(int step) {
    if (step == 0) {
      if (_pickupCityCtrl.text.trim().isEmpty ||
          _deliveryCityCtrl.text.trim().isEmpty) {
        return 'Please enter pickup and delivery cities.';
      }
      if (_pickupAddrCtrl.text.trim().isEmpty ||
          _deliveryAddrCtrl.text.trim().isEmpty) {
        return 'Please enter full pickup and delivery addresses.';
      }
      if (_senderNameCtrl.text.trim().isEmpty ||
          _senderPhoneCtrl.text.trim().length < 8 ||
          _receiverNameCtrl.text.trim().isEmpty ||
          _receiverPhoneCtrl.text.trim().length < 8) {
        return 'Please enter valid sender and receiver names and phone numbers.';
      }
    } else if (step == 1) {
      final w = double.tryParse(_weightCtrl.text.trim());
      final q = int.tryParse(_qtyCtrl.text.trim());
      if (w == null || w <= 0) {
        return 'Weight must be a positive number.';
      }
      if (q == null || q <= 0) {
        return 'Quantity must be a positive whole number.';
      }
    } else if (step == 2) {
      final pricePaise = CurrencyFormatter.parseRupeesToPaise(_priceCtrl.text);
      if (pricePaise == null || pricePaise <= 0) {
        return 'Please enter a valid offered price in INR.';
      }
      if (!_deadlineAt.isAfter(_pickupAt)) {
        return 'Delivery deadline must be after pickup date/time.';
      }
    }
    return null;
  }

  void _nextStep() {
    final err = _validateStep(_step);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _error = null;
      if (_step < 3) _step += 1;
    });
  }

  Future<void> _pickDate({required bool isPickup}) async {
    final base = isPickup ? _pickupAt : _deadlineAt;
    final picked = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (picked == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    final dt = DateTime(
      picked.year,
      picked.month,
      picked.day,
      time?.hour ?? base.hour,
      time?.minute ?? base.minute,
    );
    setState(() {
      if (isPickup) {
        _pickupAt = dt;
        if (!_deadlineAt.isAfter(_pickupAt)) {
          _deadlineAt = _pickupAt.add(const Duration(days: 1));
        }
      } else {
        _deadlineAt = dt;
      }
    });
  }

  Future<void> _publish() async {
    for (var s = 0; s <= 2; s++) {
      final err = _validateStep(s);
      if (err != null) {
        setState(() {
          _step = s;
          _error = err;
        });
        return;
      }
    }

    final repo = RepositoryScope.of(context);
    final pricePaise = CurrencyFormatter.parseRupeesToPaise(_priceCtrl.text)!;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await repo.createTransportRequest(
        CreateRequestInput(
          pickupCity: _pickupCityCtrl.text,
          deliveryCity: _deliveryCityCtrl.text,
          pickupAddressPrivate: _pickupAddrCtrl.text,
          deliveryAddressPrivate: _deliveryAddrCtrl.text,
          senderNamePrivate: _senderNameCtrl.text,
          senderPhonePrivate: _senderPhoneCtrl.text,
          receiverNamePrivate: _receiverNameCtrl.text,
          receiverPhonePrivate: _receiverPhoneCtrl.text,
          pickupAt: _pickupAt,
          deliveryDeadline: _deadlineAt,
          offeredPricePaise: pricePaise,
          goods: GoodsDetails(
            goodsType: _goodsType,
            description: _descCtrl.text.trim(),
            weightValue: double.parse(_weightCtrl.text.trim()),
            weightUnit: _weightUnit,
            quantity: int.parse(_qtyCtrl.text.trim()),
            dimensionsText: _dimensionsCtrl.text.trim(),
            vehicleTypeRequired: _vehicleType,
            loadingUnloadingNeeded: _loadingUnloading,
            handlingInstructions: _handlingCtrl.text.trim(),
            photoLabels: List.unmodifiable(_photos),
          ),
        ),
      );
      await _clearDraft();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.successGreen,
            content: Text('Load published! Verified drivers can now respond.'),
          ),
        );
        Navigator.of(context).pop(true);
      }
    } on MarketplaceException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final user = RepositoryScope.of(context).currentUser;
    if (_senderNameCtrl.text.isEmpty && user != null) {
      _senderNameCtrl.text = user.fullName;
      _senderPhoneCtrl.text = user.phone;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.sendGoodsTitle),
        actions: [
          TextButton.icon(
            onPressed: _saveDraft,
            icon: const Icon(Icons.save_outlined),
            label: Text(l10n.saveDraft),
          ),
        ],
      ),
      body: Column(
        children: [
          _StepHeader(currentStep: _step),
          if (_error != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.destructiveRedSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.destructiveRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: switch (_step) {
                0 => _buildLocationStep(),
                1 => _buildGoodsStep(),
                2 => _buildPriceAndDateStep(),
                _ => _buildReviewStep(),
              },
            ),
          ),
          SafeArea(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppColors.surfaceWhite,
                border: Border(top: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: Row(
                children: [
                  if (_step > 0) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _submitting
                            ? null
                            : () => setState(() {
                                  _error = null;
                                  _step -= 1;
                                }),
                        child: Text(l10n.back),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _submitting
                          ? null
                          : (_step < 3 ? _nextStep : _publish),
                      child: _submitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_step < 3 ? l10n.next : l10n.reviewAndPublish),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '1. Pickup & Delivery Location',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Only cities appear on public load cards. Exact street addresses and phone numbers stay hidden until you confirm a driver.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _pickupCityCtrl,
                decoration: const InputDecoration(labelText: 'Pickup City *'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _deliveryCityCtrl,
                decoration: const InputDecoration(labelText: 'Delivery City *'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _pickupAddrCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Full Pickup Address (private until booked) *',
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => setState(() => _pickupPinSet = !_pickupPinSet),
          icon: Icon(_pickupPinSet ? Icons.check_circle : Icons.add_location_alt_outlined),
          label: Text(_pickupPinSet ? 'Pickup Map Pin Confirmed' : 'Set Pickup Map Pin'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _deliveryAddrCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Full Delivery Address (private until booked) *',
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => setState(() => _deliveryPinSet = !_deliveryPinSet),
          icon: Icon(_deliveryPinSet ? Icons.check_circle : Icons.add_location_alt_outlined),
          label: Text(_deliveryPinSet ? 'Delivery Map Pin Confirmed' : 'Set Delivery Map Pin'),
        ),
        const SizedBox(height: 14),
        const Text('Sender & Receiver Contacts',
            style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _senderNameCtrl,
                decoration: const InputDecoration(labelText: 'Sender Name *'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _senderPhoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Sender Phone *'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _receiverNameCtrl,
                decoration: const InputDecoration(labelText: 'Receiver Name *'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _receiverPhoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Receiver Phone *'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGoodsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '2. Goods & Truck Details',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          initialValue: _goodsType,
          decoration: const InputDecoration(labelText: 'Goods Type *'),
          items: const [
            DropdownMenuItem(value: 'Ceramic Tiles', child: Text('Ceramic Tiles')),
            DropdownMenuItem(value: 'Auto Parts', child: Text('Auto Parts')),
            DropdownMenuItem(value: 'Cotton Bales', child: Text('Cotton Bales')),
            DropdownMenuItem(value: 'Sanitaryware', child: Text('Sanitaryware')),
            DropdownMenuItem(value: 'Agri Produce', child: Text('Agri Produce')),
            DropdownMenuItem(value: 'Machinery', child: Text('Machinery')),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _goodsType = v);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _descCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Description (e.g. palletized boxes, crates)',
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: TextField(
                controller: _weightCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Weight *'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _weightUnit,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: const [
                  DropdownMenuItem(value: 'tonnes', child: Text('tonnes')),
                  DropdownMenuItem(value: 'kg', child: Text('kg')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _weightUnit = v);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Qty *'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _dimensionsCtrl,
          decoration: const InputDecoration(labelText: 'Dimensions / Packaging'),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _vehicleType,
          decoration: const InputDecoration(labelText: 'Vehicle Type Needed *'),
          items: const [
            DropdownMenuItem(value: 'Open Truck', child: Text('Open Truck')),
            DropdownMenuItem(value: 'Container 14ft', child: Text('Container 14ft')),
            DropdownMenuItem(
                value: 'Mini Truck (Eicher)', child: Text('Mini Truck (Eicher)')),
            DropdownMenuItem(value: 'Trailer 18T', child: Text('Trailer 18T')),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _vehicleType = v);
          },
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _loadingUnloading,
          onChanged: (v) => setState(() => _loadingUnloading = v),
          title: const Text('Loading / Unloading help needed'),
        ),
        TextField(
          controller: _handlingCtrl,
          decoration: const InputDecoration(
            labelText: 'Special handling instructions',
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {
            setState(() {
              _photos.add('goods_photo_${_photos.length + 1}.jpg');
            });
          },
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text('Attach Goods Photo (${_photos.length} attached)'),
        ),
        if (_photos.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: _photos
                .map(
                  (p) => Chip(
                    label: Text(p),
                    onDeleted: () => setState(() => _photos.remove(p)),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildPriceAndDateStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '3. Price & Schedule',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: const Icon(Icons.event_available_outlined,
                color: AppColors.primaryBlue),
            title: const Text('Pickup Date & Time'),
            subtitle: Text(DateFormatter.shortDateTime(_pickupAt)),
            trailing: const Text('Change'),
            onTap: () => _pickDate(isPickup: true),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: const Icon(Icons.flag_outlined, color: AppColors.primaryBlue),
            title: const Text('Delivery Deadline'),
            subtitle: Text(DateFormatter.shortDateTime(_deadlineAt)),
            trailing: const Text('Change'),
            onTap: () => _pickDate(isPickup: false),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _priceCtrl,
          keyboardType: TextInputType.number,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          decoration: const InputDecoration(
            labelText: 'Offered Price (INR) *',
            prefixText: '₹ ',
            helperText: 'Verified drivers can accept this price or send a counteroffer.',
          ),
        ),
      ],
    );
  }

  Widget _buildReviewStep() {
    final pricePaise = CurrencyFormatter.parseRupeesToPaise(_priceCtrl.text) ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Review Before Publishing',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_pickupCityCtrl.text.trim()} → ${_deliveryCityCtrl.text.trim()}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  '${CurrencyFormatter.formatPaise(pricePaise)} • $_goodsType (${_weightCtrl.text} $_weightUnit)',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const Divider(height: 22),
                Text('Truck needed: $_vehicleType'),
                Text('Pickup: ${DateFormatter.shortDateTime(_pickupAt)}'),
                Text('Deadline: ${DateFormatter.shortDateTime(_deadlineAt)}'),
                Text('Quantity: ${_qtyCtrl.text} • ${_dimensionsCtrl.text}'),
                if (_handlingCtrl.text.isNotEmpty)
                  Text('Handling: ${_handlingCtrl.text}'),
                const Divider(height: 22),
                const Text(
                  'Private Details (Only shared with confirmed driver)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text('From: ${_pickupAddrCtrl.text} (${_senderNameCtrl.text})'),
                Text('To: ${_deliveryAddrCtrl.text} (${_receiverNameCtrl.text})'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.currentStep});
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    const labels = ['Location', 'Goods', 'Price & Date', 'Review'];
    return Container(
      color: AppColors.surfaceWhite,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= currentStep
                          ? AppColors.primaryBlue
                          : AppColors.borderSubtle,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight:
                          i == currentStep ? FontWeight.w800 : FontWeight.w500,
                      color: i <= currentStep
                          ? AppColors.primaryBlue
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (i < labels.length - 1) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}
