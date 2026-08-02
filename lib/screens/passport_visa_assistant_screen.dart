import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/passport_data.dart';
import '../theme/rota_theme.dart';
import '../widgets/rota_banner_ad.dart';
import 'country_detail_screen.dart';

class PassportVisaAssistantScreen extends StatefulWidget {
  final bool showBannerAd;
  const PassportVisaAssistantScreen({super.key, this.showBannerAd = true});

  @override
  State<PassportVisaAssistantScreen> createState() =>
      _PassportVisaAssistantScreenState();
}

class _PassportVisaAssistantScreenState
    extends State<PassportVisaAssistantScreen> {
  static const _lastCountryKey = 'rota_visa_assistant_last_country';
  final _searchController = TextEditingController();
  Country? _selected;
  VisaStatus? _filter;
  String _query = '';
  Set<String> _checked = {};

  @override
  void initState() {
    super.initState();
    _restoreLastCountry();
  }

  Future<void> _restoreLastCountry() async {
    final preferences = await SharedPreferences.getInstance();
    final code = preferences.getString(_lastCountryKey);
    if (code == null || !mounted) return;
    Country? country;
    for (final item in passportCountries) {
      if (item.code == code) {
        country = item;
        break;
      }
    }
    if (country == null) return;
    setState(() {
      _selected = country;
      _checked = (preferences.getStringList(_storageKey(country!)) ?? const [])
          .toSet();
    });
  }

  List<Country> get _countries {
    final normalized = _query.trim().toLowerCase();
    return passportCountries
        .where((country) {
          if (country.code == 'TR') return false;
          if (_filter != null && country.visaStatus != _filter) return false;
          return normalized.isEmpty ||
              country.name.toLowerCase().contains(normalized) ||
              country.continent.toLowerCase().contains(normalized);
        })
        .toList(growable: false);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _selectCountry(Country country) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_lastCountryKey, country.code);
    if (!mounted) return;
    setState(() {
      _selected = country;
      _checked = (preferences.getStringList(_storageKey(country)) ?? const [])
          .toSet();
    });
  }

  String _storageKey(Country country) => 'rota_visa_checklist_${country.code}';

  Future<void> _toggleChecklist(String id, bool selected) async {
    final country = _selected;
    if (country == null) return;
    setState(() {
      if (selected) {
        _checked.add(id);
      } else {
        _checked.remove(id);
      }
    });
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      _storageKey(country),
      _checked.toList()..sort(),
    );
  }

  Future<void> _openOfficialSource() async {
    final uri = Uri.parse(
      'https://www.mfa.gov.tr/turk-vatandaslarinin-tabi-oldugu-vize-uygulamalari.tr.mfa',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Resmî kaynak şu anda açılamadı.')),
      );
    }
  }

  List<_ChecklistItem> _checklist(Country country) => [
    if (country.visaStatus == VisaStatus.idOnly)
      const _ChecklistItem(
        'identity',
        'Yeni tip kimlik kartı',
        Icons.badge_rounded,
      )
    else
      const _ChecklistItem(
        'passport',
        'Geçerli pasaport',
        Icons.menu_book_rounded,
      ),
    if (country.visaStatus == VisaStatus.visaRequired)
      const _ChecklistItem('visa', 'Onaylanmış vize', Icons.approval_rounded),
    if (country.visaStatus == VisaStatus.eTA)
      const _ChecklistItem(
        'eta',
        'eTA / online izin çıktısı',
        Icons.mark_email_read_rounded,
      ),
    if (country.visaStatus == VisaStatus.visaOnArrival)
      const _ChecklistItem(
        'arrival',
        'Kapıda vize belgeleri ve ücret',
        Icons.flight_land_rounded,
      ),
    const _ChecklistItem(
      'ticket',
      'Gidiş–dönüş bileti',
      Icons.airplane_ticket_rounded,
    ),
    const _ChecklistItem('stay', 'Konaklama belgesi', Icons.hotel_rounded),
    const _ChecklistItem(
      'insurance',
      'Seyahat sağlık sigortası',
      Icons.health_and_safety_rounded,
    ),
    const _ChecklistItem(
      'finance',
      'Yeterli maddi kaynak belgesi',
      Icons.account_balance_wallet_rounded,
    ),
    const _ChecklistItem(
      'copies',
      'Belge ve kimlik kopyaları',
      Icons.file_copy_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final country = _selected;
    final checklist = country == null
        ? const <_ChecklistItem>[]
        : _checklist(country);
    return Scaffold(
      backgroundColor: RotaColors.cream,
      appBar: AppBar(title: const Text('Pasaport ve Vize Asistanı')),
      bottomNavigationBar: widget.showBannerAd ? const RotaBannerAd() : null,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _AssistantHero(country: country)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Nereye gidiyorsun? Ülke ara',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.clear_rounded),
                        ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 54,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 7,
                ),
                scrollDirection: Axis.horizontal,
                children: [
                  _VisaFilterChip(
                    label: 'Tümü',
                    selected: _filter == null,
                    onTap: () => setState(() => _filter = null),
                  ),
                  ...VisaStatus.values.map(
                    (status) => _VisaFilterChip(
                      label: visaStatusText(status),
                      selected: _filter == status,
                      color: visaStatusColor(status),
                      onTap: () => setState(() => _filter = status),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (country != null) ...[
            SliverToBoxAdapter(
              child: _SelectedCountryCard(
                country: country,
                onOpenGuide: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CountryDetailScreen(country: country),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _Checklist(
                items: checklist,
                checked: _checked,
                onChanged: _toggleChecklist,
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 9),
              child: Row(
                children: [
                  Text(
                    country == null ? 'Ülke seç' : 'Başka bir ülke seç',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: RotaColors.ink,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_countries.length} sonuç',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: RotaColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverList.separated(
            itemCount: _countries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = _countries[index];
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  0,
                  18,
                  index == _countries.length - 1 ? 8 : 0,
                ),
                child: _CountryResult(
                  country: item,
                  selected: item.code == country?.code,
                  onTap: () => _selectCountry(item),
                ),
              );
            },
          ),
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.fromLTRB(18, 18, 18, 30),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: RotaColors.paper,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: RotaColors.mist),
              ),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        color: RotaColors.forest,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Vize kuralları değişebilir. Bilet almadan önce Dışişleri Bakanlığı ve hedef ülkenin resmî makamlarından doğrula.',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            height: 1.4,
                            color: RotaColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _openOfficialSource,
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('Resmî vize bilgisini doğrula'),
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
}

class _AssistantHero extends StatelessWidget {
  final Country? country;
  const _AssistantHero({required this.country});

  @override
  Widget build(BuildContext context) {
    final color = country == null
        ? RotaColors.gold
        : visaStatusColor(country!.visaStatus);
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 10, 18, 8),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF162B3A), RotaColors.ink],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: RotaShadows.soft(),
      ),
      child: Row(
        children: [
          Container(
            width: 66,
            height: 80,
            decoration: BoxDecoration(
              color: const Color(0xFF173F3E),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: RotaColors.gold.withValues(alpha: .7)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.public_rounded, color: RotaColors.gold),
                const SizedBox(height: 6),
                Text(
                  'TR',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 17),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  country == null ? 'Seyahate hazır mısın?' : country!.name,
                  style: GoogleFonts.outfit(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  country == null
                      ? 'Ülkeni seç; giriş koşulunu ve hazırlık listesini tek ekranda gör.'
                      : '${visaStatusText(country!.visaStatus)}${country!.duration.isEmpty ? '' : ' • ${country!.duration}'}',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedCountryCard extends StatelessWidget {
  final Country country;
  final VoidCallback onOpenGuide;
  const _SelectedCountryCard({
    required this.country,
    required this.onOpenGuide,
  });

  @override
  Widget build(BuildContext context) {
    final color = visaStatusColor(country.visaStatus);
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 10, 18, 4),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(country.flag, style: const TextStyle(fontSize: 34)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      country.name,
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${country.continent} • ${visaStatusText(country.visaStatus)}',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.verified_rounded, color: color),
            ],
          ),
          if (country.notes.isNotEmpty) ...[
            const SizedBox(height: 11),
            Text(
              country.notes,
              style: GoogleFonts.inter(
                fontSize: 11,
                height: 1.4,
                color: RotaColors.textMuted,
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onOpenGuide,
              icon: const Icon(Icons.travel_explore_rounded, size: 18),
              label: const Text('Ülke rehberini aç'),
              style: FilledButton.styleFrom(backgroundColor: RotaColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _Checklist extends StatelessWidget {
  final List<_ChecklistItem> items;
  final Set<String> checked;
  final Future<void> Function(String, bool) onChanged;
  const _Checklist({
    required this.items,
    required this.checked,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final completed = items.where((item) => checked.contains(item.id)).length;
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 12, 18, 2),
      padding: const EdgeInsets.fromLTRB(17, 17, 17, 9),
      decoration: BoxDecoration(
        color: RotaColors.paper,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: RotaColors.mist),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Hazırlık listem',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              Text(
                '$completed/${items.length}',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w900,
                  color: RotaColors.forest,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: items.isEmpty ? 0 : completed / items.length,
            minHeight: 7,
            borderRadius: BorderRadius.circular(8),
            backgroundColor: RotaColors.mist,
            valueColor: const AlwaysStoppedAnimation(RotaColors.forest),
          ),
          const SizedBox(height: 8),
          ...items.map(
            (item) => CheckboxListTile(
              value: checked.contains(item.id),
              onChanged: (value) => onChanged(item.id, value ?? false),
              contentPadding: EdgeInsets.zero,
              dense: true,
              activeColor: RotaColors.forest,
              controlAffinity: ListTileControlAffinity.trailing,
              secondary: Icon(item.icon, color: RotaColors.forest, size: 20),
              title: Text(
                item.label,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountryResult extends StatelessWidget {
  final Country country;
  final bool selected;
  final VoidCallback onTap;
  const _CountryResult({
    required this.country,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = visaStatusColor(country.visaStatus);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: .1) : RotaColors.paper,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? color : RotaColors.mist),
          ),
          child: Row(
            children: [
              Text(country.flag, style: const TextStyle(fontSize: 27)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      country.name,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      country.continent,
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        color: RotaColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  visaStatusText(country.visaStatus),
                  style: GoogleFonts.inter(
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VisaFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  const _VisaFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color = RotaColors.ink,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: color,
      backgroundColor: RotaColors.paper,
      side: BorderSide(color: selected ? color : RotaColors.mist),
      labelStyle: GoogleFonts.inter(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        color: selected ? Colors.white : RotaColors.textMuted,
      ),
    ),
  );
}

class _ChecklistItem {
  final String id;
  final String label;
  final IconData icon;
  const _ChecklistItem(this.id, this.label, this.icon);
}
