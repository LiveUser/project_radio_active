// ignore_for_file: use_build_context_synchronously

import 'package:material_ui/material_ui.dart';
import 'package:project_radio_active/functions.dart';
import 'package:project_radio_active/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toastification/toastification.dart';

const String _callSignPrefsKey = "callSign";

// Sticky last-entry prefs keys
const String _lastBandKey = "lastContestBand";
const String _lastModeKey = "lastContestMode";
const String _lastFrequencyKey = "lastContestFrequency";
const String _lastPowerKey = "lastContestPower";
const String _lastStationTypeKey = "lastContestStationType";

String _two(int n) => n.toString().padLeft(2, "0");

DateTime _parseDate(dynamic v) =>
    (v is DateTime ? v : DateTime.parse(v.toString())).toLocal();

// -----------------------------------------------------------------------------
// Date/time formatting helpers (local 12h + Zulu 24h)
// -----------------------------------------------------------------------------

/// 12-hour time-of-day label, e.g. "2:30 PM". Minutes are zero-padded,
/// hours are not (standard clock convention).
String _formatLocalTime(DateTime local) {
  final int h = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final String period = local.hour < 12 ? "AM" : "PM";
  return "$h:${_two(local.minute)} $period";
}

String _formatLocal(DateTime local) =>
    "${humanizeMonth(local.month)}/${local.day}/${local.year} "
    "${_formatLocalTime(local)}";

/// Zulu (UTC) is always shown in 24-hour form, e.g. "19:30Z".
String _formatZulu(DateTime utc) =>
    "${humanizeMonth(utc.month)}/${utc.day}/${utc.year} "
    "${_two(utc.hour)}:${_two(utc.minute)}Z";

/// Returns a single string that shows both the local time and its Zulu
/// equivalent. When the UTC date differs from the local date (e.g. crossing
/// midnight), the full UTC date is shown so the reader isn't misled.
String _formatBoth(DateTime local) {
  final DateTime utc = local.toUtc();
  final bool sameDay = local.year == utc.year &&
      local.month == utc.month &&
      local.day == utc.day;
  if (sameDay) {
    return "${_formatLocal(local)} local • "
        "${_two(utc.hour)}:${_two(utc.minute)}Z";
  }
  return "${_formatLocal(local)} local • ${_formatZulu(utc)}";
}

// -----------------------------------------------------------------------------
// Call-sign → country inference
// -----------------------------------------------------------------------------
// NOTE: Pragmatic ITU-style prefix table covering the most common contest
// entities. For production use, load the full ITU prefix list from a bundled
// JSON/asset and keep this function unchanged.
const Map<String, String> _callsignPrefixToCountry = {
  // --- North America ---
  "K": "United States", "W": "United States", "N": "United States",
  "AA": "United States", "AB": "United States", "AC": "United States",
  "AD": "United States", "AE": "United States", "AF": "United States",
  "AG": "United States", "AH": "United States", "AI": "United States",
  "AJ": "United States", "AK": "United States",
  "KA": "United States", "KB": "United States", "KC": "United States",
  "KD": "United States", "KE": "United States", "KF": "United States",
  "KG": "United States", "KH6": "Hawaii", "KH7": "Hawaii",
  "KL": "Alaska",
  "KP4": "Puerto Rico", "KP2": "US Virgin Islands",
  "VE": "Canada", "VA": "Canada", "VO": "Canada", "VY": "Canada",
  "XE": "Mexico",
  "TG": "Guatemala", "TI": "Costa Rica", "HP": "Panama",
  "YN": "Nicaragua", "HR": "Honduras", "YS": "El Salvador",
  "CO": "Cuba", "HI": "Dominican Republic", "HH": "Haiti", "6Y": "Jamaica",
  // --- South America ---
  "PY": "Brazil", "PP": "Brazil", "PQ": "Brazil", "PR": "Brazil",
  "PS": "Brazil", "PT": "Brazil", "PU": "Brazil",
  "LU": "Argentina", "AY": "Argentina",
  "CE": "Chile", "CA": "Chile", "CB": "Chile", "CC": "Chile", "CD": "Chile",
  "HK": "Colombia", "HJ": "Colombia", "5J": "Colombia",
  "OA": "Peru", "OB": "Peru", "OC": "Peru",
  "YV": "Venezuela", "YW": "Venezuela", "YX": "Venezuela",
  "YY": "Venezuela", "YZ": "Venezuela",
  "HC": "Ecuador", "HD": "Ecuador",
  "CP": "Bolivia", "ZP": "Paraguay", "CX": "Uruguay", "FY": "French Guiana",
  // --- Europe ---
  "G": "England", "M": "England", "2E": "England",
  "GM": "Scotland", "MM": "Scotland", "2M": "Scotland",
  "GW": "Wales", "MW": "Wales", "2W": "Wales",
  "GI": "Northern Ireland", "MI": "Northern Ireland", "2I": "Northern Ireland",
  "GD": "Isle of Man", "MD": "Isle of Man",
  "GJ": "Jersey", "MJ": "Jersey", "2J": "Jersey",
  "GU": "Guernsey", "MU": "Guernsey", "2U": "Guernsey",
  "EI": "Ireland", "EJ": "Ireland",
  "DL": "Germany", "DA": "Germany", "DB": "Germany", "DC": "Germany",
  "DD": "Germany", "DF": "Germany", "DG": "Germany", "DH": "Germany",
  "DJ": "Germany", "DK": "Germany", "DM": "Germany", "DN": "Germany",
  "DO": "Germany", "DP": "Germany", "DQ": "Germany", "DR": "Germany",
  "F": "France", "TM": "France", "TO": "France", "TP": "France",
  "I": "Italy", "IK": "Italy", "IZ": "Italy", "IU": "Italy",
  "IW": "Italy", "IX": "Italy", "IY": "Italy", "IO": "Italy",
  "EA": "Spain", "EB": "Spain", "EC": "Spain", "ED": "Spain",
  "EE": "Spain", "EF": "Spain", "EG": "Spain", "EH": "Spain",
  "CT": "Portugal", "CR": "Portugal", "CS": "Portugal",
  "PA": "Netherlands", "PB": "Netherlands", "PC": "Netherlands",
  "PD": "Netherlands", "PE": "Netherlands", "PF": "Netherlands",
  "PG": "Netherlands", "PH": "Netherlands", "PI": "Netherlands",
  "ON": "Belgium", "OO": "Belgium", "OP": "Belgium", "OQ": "Belgium",
  "OR": "Belgium", "OS": "Belgium", "OT": "Belgium",
  "OZ": "Denmark", "OU": "Denmark", "OV": "Denmark", "OW": "Denmark",
  "SM": "Sweden", "SA": "Sweden", "SB": "Sweden", "SC": "Sweden",
  "SD": "Sweden", "SE": "Sweden", "SF": "Sweden", "SG": "Sweden",
  "SH": "Sweden", "SI": "Sweden", "SJ": "Sweden", "SK": "Sweden", "SL": "Sweden",
  "LA": "Norway", "LB": "Norway", "LC": "Norway", "LD": "Norway",
  "LE": "Norway", "LF": "Norway", "LG": "Norway", "LH": "Norway",
  "LI": "Norway", "LJ": "Norway", "LK": "Norway", "LL": "Norway",
  "LM": "Norway", "LN": "Norway",
  "OH": "Finland", "OF": "Finland", "OG": "Finland", "OI": "Finland",
  "OY": "Faroe Islands", "TF": "Iceland",
  "SP": "Poland", "SN": "Poland", "SO": "Poland", "SQ": "Poland", "SR": "Poland",
  "OK": "Czech Republic", "OL": "Czech Republic",
  "OM": "Slovakia",
  "HA": "Hungary", "HG": "Hungary",
  "YO": "Romania", "YP": "Romania", "YQ": "Romania", "YR": "Romania",
  "LZ": "Bulgaria",
  "SV": "Greece", "SX": "Greece", "SY": "Greece", "SZ": "Greece",
  "YU": "Serbia", "YT": "Serbia",
  "S5": "Slovenia",
  "E7": "Bosnia and Herzegovina",
  "Z3": "North Macedonia",
  "ZA": "Albania", "9A": "Croatia", "4O": "Montenegro",
  "9H": "Malta", "T7": "San Marino", "HV": "Vatican City",
  "3A": "Monaco",
  "HB": "Switzerland", "HB0": "Liechtenstein",
  "OE": "Austria", "LX": "Luxembourg",
  "ER": "Moldova",
  "EU": "Belarus", "EV": "Belarus", "EW": "Belarus",
  "ES": "Estonia", "YL": "Latvia", "LY": "Lithuania",
  "UR": "Ukraine", "US": "Ukraine", "UT": "Ukraine", "UU": "Ukraine",
  "UV": "Ukraine", "UW": "Ukraine", "UX": "Ukraine", "UY": "Ukraine", "UZ": "Ukraine",
  "R": "Russia", "UA": "Russia", "UB": "Russia", "UC": "Russia",
  "UD": "Russia", "UE": "Russia", "UF": "Russia", "UG": "Russia",
  "UH": "Russia", "UI": "Russia", "UJ": "Russia", "UK": "Russia",
  "UL": "Russia", "UM": "Russia", "UN": "Russia", "UO": "Russia",
  "UP": "Russia", "UQ": "Russia",
  // --- Asia ---
  "JA": "Japan", "JB": "Japan", "JC": "Japan", "JD": "Japan",
  "JE": "Japan", "JF": "Japan", "JG": "Japan", "JH": "Japan",
  "JI": "Japan", "JJ": "Japan", "JK": "Japan", "JL": "Japan",
  "JM": "Japan", "JN": "Japan", "JO": "Japan", "JP": "Japan",
  "JQ": "Japan", "JR": "Japan", "JS": "Japan",
  "7J": "Japan", "7K": "Japan", "7L": "Japan", "7M": "Japan",
  "7N": "Japan", "8J": "Japan", "8K": "Japan", "8L": "Japan",
  "8M": "Japan", "8N": "Japan",
  "BY": "China", "BA": "China", "BD": "China", "BG": "China",
  "BH": "China", "BI": "China",
  "BV": "Taiwan", "BU": "Taiwan", "BW": "Taiwan", "BX": "Taiwan",
  "HL": "South Korea", "DS": "South Korea", "DT": "South Korea",
  "6K": "South Korea", "6L": "South Korea", "6M": "South Korea", "6N": "South Korea",
  "P5": "North Korea",
  "VU": "India",
  "4S": "Sri Lanka", "AP": "Pakistan", "S2": "Bangladesh",
  "9N": "Nepal", "A5": "Bhutan",
  "XU": "Cambodia", "XW": "Laos",
  "HS": "Thailand", "E2": "Thailand",
  "XV": "Vietnam", "3W": "Vietnam",
  "9M": "Malaysia", "9M2": "West Malaysia", "9M6": "East Malaysia",
  "YB": "Indonesia", "YC": "Indonesia", "YD": "Indonesia", "YE": "Indonesia",
  "YF": "Indonesia", "YG": "Indonesia", "YH": "Indonesia",
  "DU": "Philippines", "DV": "Philippines", "DW": "Philippines",
  "DX": "Philippines", "DY": "Philippines", "DZ": "Philippines",
  "9V": "Singapore", "V8": "Brunei",
  // --- Oceania ---
  "VK": "Australia", "VK9": "Australia", "VK0": "Antarctica",
  "ZL": "New Zealand",
  "KH0": "Mariana Islands", "KH1": "Baker Island", "KH2": "Guam",
  "KH3": "Johnston Island", "KH4": "Midway Island", "KH5": "Palmyra Island",
  "KH8": "American Samoa", "KH9": "Wake Island",
  "FO": "French Polynesia", "FK": "New Caledonia",
  "FW": "Wallis and Futuna",
  "A3": "Tonga", "3D2": "Fiji",
  "T2": "Tuvalu", "T30": "Kiribati", "T31": "Kiribati",
  "T32": "Kiribati", "T33": "Kiribati",
  "5W": "Samoa",
  // --- Middle East ---
  "4X": "Israel", "4Z": "Israel",
  "JY": "Jordan", "OD": "Lebanon", "YK": "Syria", "YI": "Iraq",
  "EP": "Iran", "EQ": "Iran",
  "TA": "Turkey", "TB": "Turkey", "TC": "Turkey", "YM": "Turkey",
  "5B": "Cyprus",
  "HZ": "Saudi Arabia", "7Z": "Saudi Arabia",
  "A4": "Oman", "A6": "United Arab Emirates", "A7": "Qatar",
  "A9": "Bahrain", "9K": "Kuwait",
  // --- Africa ---
  "ZS": "South Africa", "ZR": "South Africa", "ZT": "South Africa",
  "ZU": "South Africa",
  "5N": "Nigeria", "5A": "Libya", "SU": "Egypt", "ST": "Sudan",
  "ET": "Ethiopia", "5Z": "Kenya", "5H": "Tanzania",
  "5U": "Niger", "5V": "Togo", "5X": "Uganda", "5R": "Madagascar",
  "6W": "Senegal", "6V": "Senegal",
  "7X": "Algeria", "CN": "Morocco", "TS": "Tunisia", "3V": "Tunisia",
  "3X": "Guinea", "D2": "Angola", "D4": "Cape Verde",
  "D6": "Comoros", "3B8": "Mauritius", "3B9": "Rodrigues",
  "FR": "Reunion",
};

String? _inferCountry(String callsign) {
  final String call = callsign.toUpperCase().trim();
  if (call.isEmpty) return null;
  for (int len = 4; len >= 1; len--) {
    if (call.length < len) continue;
    final String prefix = call.substring(0, len);
    final String? country = _callsignPrefixToCountry[prefix];
    if (country != null) return country;
  }
  return null;
}

final List<String> _allCountries = (() {
  final List<String> list = _callsignPrefixToCountry.values.toSet().toList()
    ..sort();
  return list;
})();

// -----------------------------------------------------------------------------
// Sticky "last entry" values (cached in memory + persisted)
// -----------------------------------------------------------------------------
class _LastValues {
  static String band = "";
  static String mode = "";
  static String frequency = "";
  static String power = "100W";
  static String stationType = "Stationary";
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    band = prefs.getString(_lastBandKey) ?? "";
    mode = prefs.getString(_lastModeKey) ?? "";
    frequency = prefs.getString(_lastFrequencyKey) ?? "";
    power = prefs.getString(_lastPowerKey) ?? "100W";
    stationType = prefs.getString(_lastStationTypeKey) ?? "Stationary";
    _loaded = true;
  }

  static void update({
    required String newBand,
    required String newMode,
    required String newFrequency,
    required String newPower,
    required String newStationType,
  }) {
    band = newBand;
    mode = newMode;
    frequency = newFrequency;
    power = newPower;
    stationType = newStationType;
  }

  static Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastBandKey, band);
    await prefs.setString(_lastModeKey, mode);
    await prefs.setString(_lastFrequencyKey, frequency);
    await prefs.setString(_lastPowerKey, power);
    await prefs.setString(_lastStationTypeKey, stationType);
  }
}

// Shared lookup lists for the entry form.
const List<String> _bandsList = [
  "160m", "80m", "60m", "40m", "30m", "20m", "17m", "15m", "12m", "10m",
  "6m", "2m", "1.25m", "70cm", "33cm", "23cm",
];

const List<String> _modesList = [
  "SSB", "USB", "LSB", "CW", "FM", "AM", "RTTY", "FT8", "FT4",
  "PSK31", "PSK63", "JT65", "JT9", "MFSK", "OLIVIA", "CONTESTIA",
  "DIGITAL", "OTHER",
];

const List<String> _powersList = [
  "5W", "10W", "25W", "50W", "75W", "100W", "150W", "200W",
  "250W", "400W", "500W", "750W", "1000W", "1200W", "1500W",
];

const Map<String, List<String>> _commonFrequencies = {
  "160m": ["1.800", "1.810", "1.820", "1.830", "1.840", "1.850",
           "1.860", "1.870", "1.880", "1.890", "1.900"],
  "80m":  ["3.500", "3.525", "3.550", "3.575", "3.600", "3.625",
           "3.650", "3.675", "3.700", "3.725", "3.750", "3.775",
           "3.800", "3.825", "3.850", "3.875", "3.900"],
  "60m":  ["5.332", "5.348", "5.358", "5.373", "5.405"],
  "40m":  ["7.000", "7.010", "7.020", "7.030", "7.040", "7.050",
           "7.060", "7.070", "7.080", "7.090", "7.100", "7.125",
           "7.150", "7.175", "7.200", "7.225", "7.250", "7.275", "7.300"],
  "30m":  ["10.100", "10.110", "10.120", "10.130", "10.140", "10.150"],
  "20m":  ["14.000", "14.010", "14.020", "14.025", "14.030", "14.040",
           "14.050", "14.060", "14.070", "14.080", "14.090", "14.100",
           "14.150", "14.175", "14.200", "14.225", "14.250", "14.275",
           "14.300", "14.325", "14.350"],
  "17m":  ["18.068", "18.075", "18.080", "18.090", "18.100", "18.110",
           "18.120", "18.130", "18.140", "18.150", "18.160", "18.168"],
  "15m":  ["21.000", "21.010", "21.020", "21.025", "21.030", "21.040",
           "21.050", "21.060", "21.070", "21.080", "21.090", "21.100",
           "21.150", "21.200", "21.225", "21.250", "21.275", "21.300",
           "21.325", "21.350", "21.375", "21.400", "21.425", "21.450"],
  "12m":  ["24.890", "24.900", "24.910", "24.920", "24.930", "24.940",
           "24.950", "24.960", "24.970", "24.980", "24.990"],
  "10m":  ["28.000", "28.010", "28.020", "28.030", "28.040", "28.050",
           "28.060", "28.070", "28.080", "28.090", "28.100", "28.120",
           "28.150", "28.200", "28.250", "28.300", "28.350", "28.400",
           "28.450", "28.500", "28.550", "28.600", "28.650", "28.700"],
  "6m":   ["50.100", "50.110", "50.120", "50.125", "50.130", "50.140",
           "50.150", "50.200", "50.250", "50.300"],
  "2m":   ["144.100", "144.150", "144.200", "144.250", "144.300",
           "145.000", "145.500", "146.520", "146.550"],
  "1.25m": ["222.100", "223.500", "223.850"],
  "70cm": ["432.100", "432.200", "433.000", "433.500", "435.000"],
  "33cm": ["902.100", "903.100", "904.000"],
  "23cm": ["1296.100", "1296.200", "1296.500", "1297.000"],
};

class ContestEntriesPage extends StatefulWidget {
  const ContestEntriesPage({
    super.key,
    required this.contest,
  });
  final Map<String, dynamic> contest;

  @override
  State<ContestEntriesPage> createState() => _ContestEntriesPageState();
}

class _ContestEntriesPageState extends State<ContestEntriesPage> {
  String? callSign;
  Future<List<Map<String, dynamic>>>? entriesFuture;

  final TextEditingController searchController = TextEditingController();
  String searchQuery = "";
  bool newestFirst = true;

  String get contestUUID => widget.contest["uuid"];

  bool get submissionOpen {
    DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    final DateTime now = day(DateTime.now().toUtc());
    final DateTime from = day(DateTime.parse(widget.contest["from"]).toUtc());
    final DateTime to = day(DateTime.parse(widget.contest["to"]).toUtc());
    return !now.isBefore(from) && !now.isAfter(to);
  }

  @override
  void initState() {
    super.initState();
    _loadCallSign();
    _LastValues.load();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  void _showError(Object error) {
    toastification.show(
      context: context,
      type: ToastificationType.error,
      title: Text(error.toString()),
      autoCloseDuration: const Duration(seconds: 3),
    );
  }

  Future<void> _loadCallSign() async {
    final prefs = await SharedPreferences.getInstance();
    final String? saved = prefs.getString(_callSignPrefsKey);
    if (!mounted) return;

    if (saved != null && saved.isNotEmpty) {
      _applyCallSign(saved);
      return;
    }

    final String? entered = await _promptCallSign(required: true);
    if (!mounted) return;
    if (entered == null) {
      Navigator.pop(context);
      return;
    }
    await prefs.setString(_callSignPrefsKey, entered);
    _applyCallSign(entered);
  }

  void _applyCallSign(String newCallSign) {
    setState(() {
      callSign = newCallSign;
      entriesFuture = getUserEntries(
        contestUUID: contestUUID,
        callSign: newCallSign,
      );
    });
  }

  Future<void> _changeCallSign() async {
    final String? entered = await _promptCallSign(required: false);
    if (!mounted || entered == null || entered == callSign) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_callSignPrefsKey, entered);
    _applyCallSign(entered);
  }

  Future<String?> _promptCallSign({required bool required}) {
    final controller = TextEditingController(text: required ? "" : callSign);
    String? errorText;

    return showDialog<String>(
      context: context,
      barrierDismissible: !required,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void submit() {
            final String value = controller.text.trim().toUpperCase();
            if (value.isEmpty) {
              setDialogState(() => errorText = "Call sign cannot be empty");
              return;
            }
            Navigator.pop(context, value);
          }

          return AlertDialog(
            title: const Text("Enter your call sign"),
            content: TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              onSubmitted: (_) => submit(),
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                label: const Text("Call sign"),
                errorText: errorText,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(required ? "Back" : "Cancel"),
              ),
              TextButton(
                onPressed: submit,
                child: const Text("Continue"),
              ),
            ],
          );
        },
      ),
    );
  }

  void reload() {
    if (callSign == null) return;
    setState(() {
      entriesFuture = getUserEntries(
        contestUUID: contestUUID,
        callSign: callSign!,
      );
    });
  }

  Future<void> _openEntryForm({Map<String, dynamic>? entry}) async {
    final Map<String, dynamic>? result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _EntryFormDialog(
        existingEntry: entry,
        ownCallSign: callSign!,
      ),
    );
    if (result == null || !mounted) return;

    try {
      if (entry == null) {
        await createEntry(
          contestUUID: contestUUID,
          callSign: callSign!,
          newEntry: result,
        );
      } else {
        await modifyEntry(
          entryUUID: entry["uuid"],
          contestUUID: contestUUID,
          updatedEntry: result,
        );
      }
      if (!mounted) return;
      reload();
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    }
  }

  List<Map<String, dynamic>> _filterAndSort(List<Map<String, dynamic>> all) {
    final String q = searchQuery.trim().toLowerCase();

    final List<Map<String, dynamic>> result = all.where((entry) {
      if (q.isEmpty) return true;
      for (final key in const [
        "callSign",
        "band",
        "mode",
        "frequency",
        "country",
        "power",
      ]) {
        if ((entry[key] ?? "").toString().toLowerCase().contains(q)) {
          return true;
        }
      }
      return false;
    }).toList();

    result.sort((a, b) {
      final int cmp =
          _parseDate(a["dateTime"]).compareTo(_parseDate(b["dateTime"]));
      return newestFirst ? -cmp : cmp;
    });

    return result;
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text(
          widget.contest["contestName"] ?? "Contest",
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        Row(
          spacing: 10,
          children: [
            Expanded(child: Text("Logging as $callSign")),
            TextButton(
              onPressed: _changeCallSign,
              child: const Text("Change"),
            ),
          ],
        ),
        if (!submissionOpen)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            color: Colors.orange.shade100,
            child: const Text(
              "This contest is outside its submission window. Adding and editing entries will be rejected.",
              style: TextStyle(color: Colors.black),
            ),
          ),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: TextField(
                controller: searchController,
                onChanged: (value) => setState(() => searchQuery = value),
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: "Search entries",
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: "Clear",
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            searchController.clear();
                            setState(() => searchQuery = "");
                          },
                        ),
                ),
              ),
            ),
            IconButton(
              tooltip: newestFirst
                  ? "Sorted newest first (tap for oldest first)"
                  : "Sorted oldest first (tap for newest first)",
              icon: Icon(
                newestFirst ? Icons.arrow_downward : Icons.arrow_upward,
                color: Colors.redAccent,
              ),
              onPressed: () => setState(() => newestFirst = !newestFirst),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEntries() {
    return RefreshIndicator(
      onRefresh: () async {
        reload();
        try {
          await entriesFuture;
        } catch (_) {}
      },
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: entriesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  "Failed to load entries:\n${snapshot.error}",
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: reload,
                  child: const Text("Retry"),
                ),
              ],
            );
          }

          final allEntries = snapshot.data ?? [];
          if (allEntries.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: const [
                Text(
                  "No entries yet. Tap + to add one.",
                  textAlign: TextAlign.center,
                ),
              ],
            );
          }

          final entries = _filterAndSort(allEntries);
          if (entries.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: const [
                Text(
                  "No entries match your search.",
                  textAlign: TextAlign.center,
                ),
              ],
            );
          }

          return ListView.separated(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(bottom: 90),
            itemCount: entries.length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final entry = entries[index];
              final String details = [
                entry["band"],
                entry["mode"],
                entry["frequency"],
                entry["power"],
                entry["country"],
                entry["stationType"],
              ].where((e) => e != null && e.toString().isNotEmpty).join(" • ");

              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Text(
                    (entry["callSign"] ?? "Unknown").toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    [
                      _formatBoth(_parseDate(entry["dateTime"])),
                      if (details.isNotEmpty) details,
                    ].join("\n"),
                  ),
                  isThreeLine: details.isNotEmpty,
                  trailing: const Icon(Icons.edit),
                  onTap: () => _openEntryForm(entry: entry),
                ),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(),
      floatingActionButton: callSign == null
          ? null
          : FloatingActionButton(
              onPressed: () => _openEntryForm(),
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.black,
              child: const Icon(Icons.add),
            ),
      body: SafeArea(
        child: callSign == null
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  spacing: 10,
                  children: [
                    _buildHeader(),
                    Expanded(child: _buildEntries()),
                  ],
                ),
              ),
      ),
    );
  }
}

/// A searchable dropdown backed by [DropdownMenu].
class _SearchableDropdown extends StatelessWidget {
  const _SearchableDropdown({
    required this.label,
    required this.options,
    required this.controller,
    this.hintText,
  });

  final String label;
  final List<String> options;
  final TextEditingController controller;
  final String? hintText;

  @override
  Widget build(BuildContext context) {
    return DropdownMenu<String>(
      controller: controller,
      initialSelection:
          controller.text.isNotEmpty && options.contains(controller.text)
              ? controller.text
              : null,
      enableFilter: true,
      requestFocusOnTap: true,
      label: Text(label),
      hintText: hintText,
      expandedInsets: EdgeInsets.zero,
      dropdownMenuEntries: options
          .map((o) => DropdownMenuEntry(value: o, label: o))
          .toList(),
      onSelected: (value) {
        if (value != null) controller.text = value;
      },
    );
  }
}

/// Free-text-capable searchable dropdown (used for frequency).
class _FrequencyAutocomplete extends StatelessWidget {
  const _FrequencyAutocomplete({
    required this.controller,
    required this.options,
  });

  final TextEditingController controller;
  final List<String> options;

  @override
  Widget build(BuildContext context) {
    return Autocomplete<String>(
      initialValue: TextEditingValue(text: controller.text),
      optionsBuilder: (TextEditingValue value) {
        if (value.text.isEmpty) return options;
        final String q = value.text.toLowerCase();
        return options.where((o) => o.toLowerCase().contains(q));
      },
      onSelected: (value) => controller.text = value,
      fieldViewBuilder:
          (context, textController, focusNode, onFieldSubmitted) {
        return TextField(
          controller: textController,
          focusNode: focusNode,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            labelText: "Frequency",
            hintText: "e.g. 14.250",
          ),
          onChanged: (v) => controller.text = v,
        );
      },
      optionsViewBuilder: (context, onSelected, opts) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxHeight: 250, maxWidth: 320),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: opts.length,
                itemBuilder: (context, i) {
                  final String opt = opts.elementAt(i);
                  return ListTile(
                    dense: true,
                    title: Text(opt),
                    onTap: () => onSelected(opt),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Dialog for creating or editing a single entry. Pops with the entry map.
class _EntryFormDialog extends StatefulWidget {
  const _EntryFormDialog({
    this.existingEntry,
    required this.ownCallSign,
  });
  final Map<String, dynamic>? existingEntry;
  final String ownCallSign;

  @override
  State<_EntryFormDialog> createState() => _EntryFormDialogState();
}

class _EntryFormDialogState extends State<_EntryFormDialog> {
  final contactCallSign = TextEditingController();
  final countryController = TextEditingController();
  final bandController = TextEditingController();
  final modeController = TextEditingController();
  final frequencyController = TextEditingController();
  final powerController = TextEditingController();

  late DateTime dateTime;
  String stationType = "Stationary";
  String? errorText;

  bool get isEditing => widget.existingEntry != null;

  List<String> get _frequencyOptions =>
      _commonFrequencies[bandController.text] ?? const [];

  @override
  void initState() {
    super.initState();

    final e = widget.existingEntry;
    if (e != null) {
      contactCallSign.text = (e["callSign"] ?? "").toString();
      countryController.text = (e["country"] ?? "").toString();
      bandController.text = (e["band"] ?? "").toString();
      modeController.text = (e["mode"] ?? "").toString();
      frequencyController.text = (e["frequency"] ?? "").toString();
      powerController.text = (e["power"] ?? "").toString();
      stationType = (e["stationType"] ?? "Stationary").toString();
      dateTime = _parseDate(e["dateTime"]);

      if (countryController.text.isEmpty) {
        final inferred = _inferCountry(contactCallSign.text);
        if (inferred != null) countryController.text = inferred;
      }
    } else {
      dateTime = DateTime.now();
      bandController.text = _LastValues.band;
      modeController.text = _LastValues.mode;
      frequencyController.text = _LastValues.frequency;
      powerController.text = _LastValues.power;
      stationType = _LastValues.stationType;
    }

    contactCallSign.addListener(_onCallSignChanged);
  }

  void _onCallSignChanged() {
    final String? inferred = _inferCountry(contactCallSign.text);
    if (inferred == null) return;
    if (countryController.text == inferred) return;
    setState(() => countryController.text = inferred);
  }

  @override
  void dispose() {
    contactCallSign.removeListener(_onCallSignChanged);
    contactCallSign.dispose();
    countryController.dispose();
    bandController.dispose();
    modeController.dispose();
    frequencyController.dispose();
    powerController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: dateTime,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1825)),
    );
    if (picked == null) return;
    setState(() {
      dateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        dateTime.hour,
        dateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(dateTime),
    );
    if (picked == null) return;
    setState(() {
      dateTime = DateTime(
        dateTime.year,
        dateTime.month,
        dateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _submit() async {
    final String contact = contactCallSign.text.trim().toUpperCase();
    if (contact.isEmpty) {
      setState(() => errorText = "Contact call sign cannot be empty");
      return;
    }
    if (contact == widget.ownCallSign) {
      setState(() => errorText = "You can't log a contact with yourself");
      return;
    }

    _LastValues.update(
      newBand: bandController.text.trim(),
      newMode: modeController.text.trim().toUpperCase(),
      newFrequency: frequencyController.text.trim(),
      newPower: powerController.text.trim(),
      newStationType: stationType,
    );
    await _LastValues.save();
    if (!mounted) return;

    Navigator.pop(context, {
      "callSign": contact,
      "country": countryController.text.trim(),
      "dateTime": dateTime.toUtc().toIso8601String(),
      "band": bandController.text.trim(),
      "mode": modeController.text.trim().toUpperCase(),
      "frequency": frequencyController.text.trim(),
      "power": powerController.text.trim(),
      "stationType": stationType,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(isEditing ? "Edit entry" : "New entry"),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              const SizedBox(height: 4),
              TextField(
                controller: contactCallSign,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  label: const Text("Contact call sign"),
                  errorText: errorText,
                ),
              ),
              _SearchableDropdown(
                label: "Country",
                options: _allCountries,
                controller: countryController,
                hintText: "Auto-inferred from call sign",
              ),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: _SearchableDropdown(
                      label: "Band",
                      options: _bandsList,
                      controller: bandController,
                      hintText: "e.g. 20m",
                    ),
                  ),
                  Expanded(
                    child: _SearchableDropdown(
                      label: "Mode",
                      options: _modesList,
                      controller: modeController,
                      hintText: "e.g. SSB",
                    ),
                  ),
                ],
              ),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: _FrequencyAutocomplete(
                      controller: frequencyController,
                      options: _frequencyOptions,
                    ),
                  ),
                  Expanded(
                    child: _SearchableDropdown(
                      label: "Power",
                      options: _powersList,
                      controller: powerController,
                      hintText: "e.g. 100W",
                    ),
                  ),
                ],
              ),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                        "${humanizeMonth(dateTime.month)}/${dateTime.day}/${dateTime.year}",
                      ),
                    ),
                  ),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.access_time),
                      // Now shows 12-hour local time, e.g. "2:30 PM"
                      label: Text(_formatLocalTime(dateTime)),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Local: ${_formatLocal(dateTime)}",
                    style: const TextStyle(fontSize: 12),
                  ),
                  Text(
                    "Zulu: ${_formatZulu(dateTime.toUtc())}",
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment<String>(
                      value: "Stationary",
                      label: Text("Stationary"),
                      icon: Icon(Icons.home),
                    ),
                    ButtonSegment<String>(
                      value: "Mobile",
                      label: Text("Mobile"),
                      icon: Icon(Icons.directions_car),
                    ),
                  ],
                  selected: {stationType},
                  onSelectionChanged: (Set<String> selection) {
                    setState(() => stationType = selection.first);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(isEditing ? "Save" : "Add"),
        ),
      ],
    );
  }
}