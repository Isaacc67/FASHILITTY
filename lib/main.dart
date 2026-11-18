import 'package:material_ui/material_ui.dart';

void main() => runApp(const TarCareApp());

class TarCareApp extends StatelessWidget {
  const TarCareApp({super.key});

  static const navy = Color(0xFF123B45);
  static const teal = Color(0xFF1B7F79);
  static const amber = Color(0xFFF4B942);
  static const canvas = Color(0xFFF4F7F5);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TARCare',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: teal,
          primary: teal,
          secondary: amber,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: canvas,
          foregroundColor: navy,
          elevation: 0,
        ),
        cardTheme: const CardThemeData(color: Colors.white, elevation: 0),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDCE6E2)),
          ),
        ),
      ),
      home: const PrototypeShell(),
    );
  }
}

class PrototypeShell extends StatefulWidget {
  const PrototypeShell({super.key});

  @override
  State<PrototypeShell> createState() => _PrototypeShellState();
}

class _PrototypeShellState extends State<PrototypeShell> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = switch (Uri.base.queryParameters['screen']) {
      'create' => 1,
      'timeline' => 2,
      'admin' => 3,
      _ => 0,
    };
  }

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      ReporterHome(onCreate: () => setState(() => _selectedIndex = 1)),
      const CreateReportScreen(),
      const ReportTimelineScreen(),
      const AdminDashboardScreen(),
    ];
    return Scaffold(
      body: SafeArea(child: screens[_selectedIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (value) =>
            setState(() => _selectedIndex = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Report',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Track',
          ),
          NavigationDestination(
            icon: Icon(Icons.admin_panel_settings_outlined),
            selectedIcon: Icon(Icons.admin_panel_settings),
            label: 'Admin',
          ),
        ],
      ),
    );
  }
}

class ReporterHome extends StatelessWidget {
  const ReporterHome({super.key, required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        const BrandHeader(role: 'Reporter'),
        const SizedBox(height: 28),
        Text(
          'Good afternoon, Isaac',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800, color: TarCareApp.navy),
        ),
        const SizedBox(height: 6),
        Text(
          'Report a campus issue and follow its progress.',
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: const Color(0xFF5D716B)),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [TarCareApp.navy, TarCareApp.teal],
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.campaign_rounded, color: Colors.white, size: 34),
              const SizedBox(height: 18),
              const Text(
                'Something needs attention?',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Send the location, details and a photo directly to Facilities Maintenance.',
                style: TextStyle(color: Color(0xFFDCEBE8), height: 1.4),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: const Text('Create report'),
                style: FilledButton.styleFrom(
                  backgroundColor: TarCareApp.amber,
                  foregroundColor: TarCareApp.navy,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionTitle(title: 'Your reports', action: 'View all'),
        const SizedBox(height: 12),
        const ReportCard(
          icon: Icons.ac_unit,
          title: 'Air conditioner not cooling',
          location: 'Block A · Room A204',
          status: 'In progress',
          statusColor: Color(0xFF2D6FA3),
        ),
        const SizedBox(height: 12),
        const ReportCard(
          icon: Icons.chair_alt_outlined,
          title: 'Broken classroom chair',
          location: 'Block C · Room C101',
          status: 'Resolved',
          statusColor: TarCareApp.teal,
        ),
      ],
    );
  }
}

class CreateReportScreen extends StatelessWidget {
  const CreateReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        const BrandHeader(role: 'New report'),
        const SizedBox(height: 24),
        Text(
          'What needs fixing?',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800, color: TarCareApp.navy),
        ),
        const SizedBox(height: 8),
        const Text(
          'Give Facilities Maintenance enough detail to act quickly.',
          style: TextStyle(color: Color(0xFF5D716B)),
        ),
        const SizedBox(height: 22),
        const TextField(
          decoration: InputDecoration(
            labelText: 'Issue title',
            hintText: 'e.g. Water leaking near sink',
          ),
        ),
        const SizedBox(height: 14),
        const TextField(
          decoration: InputDecoration(
            labelText: 'Description',
            hintText: 'Describe the problem and when you noticed it',
          ),
          maxLines: 4,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: 'plumbing',
                items: const [
                  DropdownMenuItem(value: 'plumbing', child: Text('Plumbing')),
                ],
                onChanged: (_) {},
                decoration: const InputDecoration(labelText: 'Category'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: 'A204',
                items: const [
                  DropdownMenuItem(value: 'A204', child: Text('A204')),
                ],
                onChanged: (_) {},
                decoration: const InputDecoration(labelText: 'Room'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          height: 128,
          decoration: BoxDecoration(
            color: const Color(0xFFE7F1EE),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFBFD7D1)),
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.add_a_photo_outlined,
                color: TarCareApp.teal,
                size: 34,
              ),
              SizedBox(height: 8),
              Text(
                'Add photo evidence',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: TarCareApp.navy,
                ),
              ),
              Text(
                'Camera or gallery',
                style: TextStyle(color: Color(0xFF6A7F79)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF6E2),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            children: [
              Icon(Icons.cloud_done_outlined, color: Color(0xFFA76B00)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Online · Your report will be submitted securely.',
                  style: TextStyle(color: Color(0xFF6E520F)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        FilledButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.send_rounded),
          label: const Text('Submit report'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      ],
    );
  }
}

class ReportTimelineScreen extends StatelessWidget {
  const ReportTimelineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        const BrandHeader(role: 'Report #TC-1042'),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.ac_unit, color: TarCareApp.teal),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Air conditioner not cooling',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: TarCareApp.navy,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12),
              Text(
                'Block A · Room A204',
                style: TextStyle(color: Color(0xFF60746E)),
              ),
              SizedBox(height: 14),
              StatusPill(label: 'In progress', color: Color(0xFF2D6FA3)),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionTitle(title: 'Progress timeline'),
        const SizedBox(height: 12),
        const TimelineItem(
          title: 'Work started',
          detail: 'Assigned technician began inspection.',
          time: 'Today · 2:10 PM',
          active: true,
        ),
        const TimelineItem(
          title: 'Assigned',
          detail: 'Assigned to M. Hafiz · HVAC team.',
          time: 'Today · 11:25 AM',
        ),
        const TimelineItem(
          title: 'Under review',
          detail: 'Facilities Maintenance reviewed the report.',
          time: 'Yesterday · 4:40 PM',
        ),
        const TimelineItem(
          title: 'Submitted',
          detail: 'Your report and photo were received.',
          time: 'Yesterday · 3:52 PM',
          last: true,
        ),
      ],
    );
  }
}

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        const BrandHeader(role: 'Administrator'),
        const SizedBox(height: 24),
        Text(
          'Maintenance overview',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800, color: TarCareApp.navy),
        ),
        const SizedBox(height: 18),
        const Row(
          children: [
            Expanded(
              child: MetricTile(
                value: '18',
                label: 'Open',
                color: Color(0xFF2D6FA3),
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: MetricTile(
                value: '6',
                label: 'Urgent',
                color: Color(0xFFBE4B3E),
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: MetricTile(
                value: '12',
                label: 'Resolved',
                color: TarCareApp.teal,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const SectionTitle(title: 'Needs attention', action: 'Filter'),
        const SizedBox(height: 12),
        const AdminReportCard(
          title: 'Water leaking near sink',
          location: 'Block B · Lab B305',
          priority: 'Urgent',
          status: 'Unassigned',
          color: Color(0xFFBE4B3E),
        ),
        const SizedBox(height: 12),
        const AdminReportCard(
          title: 'Projector has no signal',
          location: 'Block D · Room D201',
          priority: 'High',
          status: 'Assigned',
          color: Color(0xFFD67A22),
        ),
        const SizedBox(height: 12),
        const AdminReportCard(
          title: 'Ceiling light flickering',
          location: 'Library · Level 2',
          priority: 'Medium',
          status: 'Under review',
          color: Color(0xFF2D6FA3),
        ),
      ],
    );
  }
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, required this.role});
  final String role;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: TarCareApp.teal,
          borderRadius: BorderRadius.circular(13),
        ),
        child: const Icon(
          Icons.home_repair_service_rounded,
          color: Colors.white,
        ),
      ),
      const SizedBox(width: 12),
      const Text(
        'TARCare',
        style: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w900,
          color: TarCareApp.navy,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          role,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: const TextStyle(
            color: Color(0xFF657A74),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.action});
  final String title;
  final String? action;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: TarCareApp.navy,
          ),
        ),
      ),
      if (action != null)
        Text(
          action!,
          style: const TextStyle(
            color: TarCareApp.teal,
            fontWeight: FontWeight.w700,
          ),
        ),
    ],
  );
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
    ),
  );
}

class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.icon,
    required this.title,
    required this.location,
    required this.status,
    required this.statusColor,
  });
  final IconData icon;
  final String title;
  final String location;
  final String status;
  final Color statusColor;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: const Color(0xFFE7F1EE),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: TarCareApp.teal),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: TarCareApp.navy,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                location,
                style: const TextStyle(color: Color(0xFF697B76), fontSize: 12),
              ),
            ],
          ),
        ),
        StatusPill(label: status, color: statusColor),
      ],
    ),
  );
}

class TimelineItem extends StatelessWidget {
  const TimelineItem({
    super.key,
    required this.title,
    required this.detail,
    required this.time,
    this.active = false,
    this.last = false,
  });
  final String title;
  final String detail;
  final String time;
  final bool active;
  final bool last;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 28,
        child: Column(
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? TarCareApp.amber : TarCareApp.teal,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const [
                  BoxShadow(color: Color(0x22000000), blurRadius: 3),
                ],
              ),
            ),
            if (!last)
              Container(width: 2, height: 72, color: const Color(0xFFC6D9D4)),
          ],
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: TarCareApp.navy,
                ),
              ),
              const SizedBox(height: 3),
              Text(detail, style: const TextStyle(color: Color(0xFF5F716C))),
              const SizedBox(height: 4),
              Text(
                time,
                style: const TextStyle(fontSize: 12, color: Color(0xFF8A9995)),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.value,
    required this.label,
    required this.color,
  });
  final String value;
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF61736E),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class AdminReportCard extends StatelessWidget {
  const AdminReportCard({
    super.key,
    required this.title,
    required this.location,
    required this.priority,
    required this.status,
    required this.color,
  });
  final String title;
  final String location;
  final String priority;
  final String status;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: TarCareApp.navy,
                ),
              ),
            ),
            StatusPill(label: priority, color: color),
          ],
        ),
        const SizedBox(height: 7),
        Text(location, style: const TextStyle(color: Color(0xFF687A75))),
        const SizedBox(height: 14),
        Row(
          children: [
            const CircleAvatar(
              radius: 13,
              backgroundColor: Color(0xFFE7F1EE),
              child: Icon(
                Icons.person_outline,
                size: 16,
                color: TarCareApp.teal,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              status,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFF4F645E),
              ),
            ),
            const Spacer(),
            const Icon(Icons.chevron_right, color: Color(0xFF84938F)),
          ],
        ),
      ],
    ),
  );
}
