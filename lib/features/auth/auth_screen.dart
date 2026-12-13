import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/core/routing/repository_scope.dart';
import 'package:chiragtimepass/core/theme/app_theme.dart';
import 'package:chiragtimepass/l10n/app_localizations.dart';
import 'package:chiragtimepass/shared/models/marketplace_models.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isRegisterMode = false;
  UserRole _registerRole = UserRole.customer;
  bool _consentAccepted = true;
  bool _busy = false;
  String? _error;

  final _phoneCtrl = TextEditingController(text: '+91 98250 11223');
  final _passCtrl = TextEditingController(text: 'demo1234');
  final _nameCtrl = TextEditingController();
  final _cityCtrl = TextEditingController(text: 'Rajkot');
  final _licenceCtrl = TextEditingController();
  final _vehicleRegCtrl = TextEditingController();
  String _vehicleType = 'Open Truck';
  final _capacityCtrl = TextEditingController(text: '5');

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    _cityCtrl.dispose();
    _licenceCtrl.dispose();
    _vehicleRegCtrl.dispose();
    _capacityCtrl.dispose();
    super.dispose();
  }

  Future<void> _loginDemo(String userId) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await RepositoryScope.of(context).signInDemoAccount(userId);
    } on MarketplaceException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitAuth() async {
    final repo = RepositoryScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!_isRegisterMode) {
        await repo.signInWithCredentials(
          phoneOrEmail: _phoneCtrl.text,
          password: _passCtrl.text,
        );
      } else {
        if (!_consentAccepted) {
          throw const MarketplaceException(
            'Please accept data & privacy terms to create an account.',
          );
        }
        await repo.registerPublicUser(
          fullName: _nameCtrl.text,
          phone: _phoneCtrl.text,
          city: _cityCtrl.text,
          role: _registerRole,
          licenceNumber: _registerRole == UserRole.driver ? _licenceCtrl.text : null,
          vehicleRegNumber:
              _registerRole == UserRole.driver ? _vehicleRegCtrl.text : null,
          vehicleType: _registerRole == UserRole.driver ? _vehicleType : null,
          capacityTonnes: _registerRole == UserRole.driver
              ? double.tryParse(_capacityCtrl.text) ?? 5.0
              : null,
        );
      }
    } on MarketplaceException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = RepositoryScope.of(context);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlue,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.local_shipping_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.appTitle,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              l10n.appSubtitle,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final lang in [
                        ('en', l10n.english),
                        ('hi', l10n.hindi),
                        ('gu', l10n.gujarati),
                      ])
                        ChoiceChip(
                          label: Text(lang.$2),
                          selected: repo.localeCode == lang.$1,
                          onSelected: (_) => repo.setLocaleCode(lang.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SegmentedButton<bool>(
                            segments: [
                              ButtonSegment(
                                value: false,
                                label: Text(l10n.signIn),
                                icon: const Icon(Icons.login),
                              ),
                              ButtonSegment(
                                value: true,
                                label: Text(l10n.createAccount),
                                icon: const Icon(Icons.person_add_alt),
                              ),
                            ],
                            selected: {_isRegisterMode},
                            onSelectionChanged: (s) {
                              setState(() {
                                _isRegisterMode = s.first;
                                _error = null;
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                          if (_isRegisterMode) ...[
                            Text(
                              'Select role (Admin accounts are provisioned only)',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SegmentedButton<UserRole>(
                              segments: [
                                ButtonSegment(
                                  value: UserRole.customer,
                                  label: Text(l10n.customerRole),
                                  icon: const Icon(Icons.inventory_2_outlined),
                                ),
                                ButtonSegment(
                                  value: UserRole.driver,
                                  label: Text(l10n.driverRole),
                                  icon: const Icon(Icons.local_shipping_outlined),
                                ),
                              ],
                              selected: {_registerRole},
                              onSelectionChanged: (s) {
                                setState(() => _registerRole = s.first);
                              },
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Full name *',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _cityCtrl,
                              decoration: const InputDecoration(
                                labelText: 'City *',
                                prefixIcon: Icon(Icons.location_city_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Phone number *',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (!_isRegisterMode)
                            TextField(
                              controller: _passCtrl,
                              obscureText: true,
                              decoration: const InputDecoration(
                                labelText: 'Password',
                                prefixIcon: Icon(Icons.lock_outline),
                              ),
                            ),
                          if (_isRegisterMode && _registerRole == UserRole.driver) ...[
                            TextField(
                              controller: _licenceCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Driving Licence Number',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _vehicleRegCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Truck Registration (e.g. GJ-03-XX-1234)',
                                prefixIcon: Icon(Icons.directions_car_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    initialValue: _vehicleType,
                                    decoration: const InputDecoration(
                                      labelText: 'Truck type',
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                          value: 'Open Truck',
                                          child: Text('Open Truck')),
                                      DropdownMenuItem(
                                          value: 'Container 14ft',
                                          child: Text('Container 14ft')),
                                      DropdownMenuItem(
                                          value: 'Mini Truck (Eicher)',
                                          child: Text('Mini Truck')),
                                      DropdownMenuItem(
                                          value: 'Trailer 18T',
                                          child: Text('Trailer 18T')),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) setState(() => _vehicleType = v);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  width: 110,
                                  child: TextField(
                                    controller: _capacityCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Tonnes',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (_isRegisterMode)
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: _consentAccepted,
                              onChanged: (v) =>
                                  setState(() => _consentAccepted = v ?? false),
                              title: const Text(
                                'I agree to privacy policy & trip data consent',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                          if (_error != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.destructiveRedSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: AppColors.destructiveRed,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          ElevatedButton(
                            onPressed: _busy ? null : _submitAuth,
                            child: _busy
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(_isRegisterMode ? l10n.createAccount : l10n.signIn),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!repo.isLiveBackend) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'Quick Role Preview (Local Sandbox)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _DemoRoleTile(
                      title: 'Customer: Chirag Patel',
                      subtitle: 'Rajkot • Send Goods, negotiate, track & pay',
                      icon: Icons.inventory_2_rounded,
                      color: AppColors.primaryBlue,
                      onTap: _busy ? null : () => _loginDemo('cust-1'),
                    ),
                    const SizedBox(height: 8),
                    _DemoRoleTile(
                      title: 'Verified Driver: Ramesh Jadeja',
                      subtitle: 'GJ-03-BT-4521 • Find Loads, counteroffer & trips',
                      icon: Icons.local_shipping_rounded,
                      color: AppColors.successGreen,
                      onTap: _busy ? null : () => _loginDemo('drv-1'),
                    ),
                    const SizedBox(height: 8),
                    _DemoRoleTile(
                      title: 'Verified Driver B: Mahesh Gohil',
                      subtitle: 'GJ-36-T-8801 • Active Rajkot → Surat trip',
                      icon: Icons.route_rounded,
                      color: AppColors.primaryBlueDark,
                      onTap: _busy ? null : () => _loginDemo('drv-2'),
                    ),
                    const SizedBox(height: 8),
                    _DemoRoleTile(
                      title: 'Pending Driver: Kiran Parmar',
                      subtitle: 'Awaiting admin verification • Restricted loads',
                      icon: Icons.hourglass_top_rounded,
                      color: AppColors.warningAmber,
                      onTap: _busy ? null : () => _loginDemo('drv-3'),
                    ),
                    const SizedBox(height: 8),
                    _DemoRoleTile(
                      title: 'Admin: Platform Admin',
                      subtitle: 'Verify drivers, monitor trips, finance & audit log',
                      icon: Icons.admin_panel_settings_rounded,
                      color: AppColors.textPrimary,
                      onTap: _busy ? null : () => _loginDemo('adm-1'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoRoleTile extends StatelessWidget {
  const _DemoRoleTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        minVerticalPadding: 12,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
        onTap: onTap,
      ),
    );
  }
}
