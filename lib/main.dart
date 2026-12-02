import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const _apiBase = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:3000/api',
);

void main() {
  runApp(const FacultySchedulerApp());
}

class FacultySchedulerApp extends StatelessWidget {
  const FacultySchedulerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Faculty Consultation Scheduler',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF174A8B),
          surface: const Color(0xFFF7F9FC),
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F9FC),
      ),
      home: const SchedulerHome(),
    );
  }
}

class SchedulerHome extends StatefulWidget {
  const SchedulerHome({super.key, this.api});

  final SchedulerApi? api;

  @override
  State<SchedulerHome> createState() => _SchedulerHomeState();
}

class _SchedulerHomeState extends State<SchedulerHome> {
  late final SchedulerApi _api;
  late int _week;
  bool _checkingApi = true;
  bool _apiAvailable = false;
  bool _loadingRecords = false;
  int _section = 0;
  String? _token;
  String? _userName;
  String? _role;
  String? _error;
  List<Map<String, dynamic>> _slots = [];
  List<Map<String, dynamic>> _appointments = [];

  static const _milestones = <int, _Milestone>{
    13: _Milestone(
      'Automation Foundation',
      'Conflict-safe booking, reminder scheduling, waiting-list handling, '
          'and release of cancelled consultation slots.',
      'SA7',
    ),
    14: _Milestone(
      'Secure Integration',
      'Role-based access, protected configuration, validated requests, '
          'and safe handling of account and scheduling data.',
      'SA8 + IA5',
    ),
    15: _Milestone(
      'Testing and Hardening',
      'Traceable functional and invalid-input coverage, regression checks, '
          'and a documented review of remaining weaknesses.',
      'IA6',
    ),
    16: _Milestone(
      'Performance, Reliability and Deployment Evaluation',
      'Review workload assumptions, response-time evidence, health checks, '
          'environment configuration, and recovery readiness.',
      'Evaluation',
    ),
    17: _Milestone(
      'UAT Documentation and Evaluation',
      'Record representative user-acceptance scenarios, findings, '
          'dispositions, limitations, and maintenance guidance.',
      'SA9 + AS3',
    ),
    18: _Milestone(
      'Final Examination and Technical Defense',
      'Demonstrate the end-to-end consultation workflow and explain '
          'architecture, security, testing, deployment, and recovery.',
      'E3',
    ),
  };

  static const _previewAppointments = <Map<String, dynamic>>[
    {
      'topic': 'Capstone project consultation',
      'facultyName': 'Dr. Maria Santos',
      'startsAt': '2026-12-03T09:00:00Z',
      'status': 'confirmed',
    },
    {
      'topic': 'Database design review',
      'facultyName': 'Prof. James Rivera',
      'startsAt': '2026-12-04T13:30:00Z',
      'status': 'confirmed',
    },
  ];

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? SchedulerApi();
    // Keep the selected milestone shareable while falling back to Week 13.
    final requestedWeek = int.tryParse(Uri.base.queryParameters['week'] ?? '');
    _week = requestedWeek != null && _milestones.containsKey(requestedWeek)
        ? requestedWeek
        : 13;
    // Live data is only loaded after the API is reachable and the user signs in.
    _checkApi();
  }

  Future<void> _checkApi() async {
    final available = await _api.checkHealth();
    if (!mounted) return;
    setState(() {
      _checkingApi = false;
      _apiAvailable = available;
    });
    if (available && _token != null) {
      await _loadRecords();
    }
  }

  Future<void> _loadRecords() async {
    final token = _token;
    if (token == null) return;
    setState(() {
      _loadingRecords = true;
      _error = null;
    });
    try {
      // Fetch both authenticated views together so the screen refreshes as one.
      final values = await Future.wait([
        _api.getList('/slots', token),
        _api.getList('/appointments', token),
      ]);
      if (!mounted) return;
      setState(() {
        _slots = values[0];
        _appointments = values[1];
        _loadingRecords = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loadingRecords = false;
      });
    }
  }

  Future<void> _showAccountDialog() async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    var register = false;
    var busy = false;
    String? dialogError;
    final dialogRoute = DialogRoute<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(register ? 'Create student account' : 'Sign in'),
          content: SizedBox(
            width: 380,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (register)
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Full name'),
                      validator: (value) =>
                          (value == null || value.trim().length < 2)
                          ? 'Enter your name'
                          : null,
                    ),
                  TextFormField(
                    controller: email,
                    decoration: const InputDecoration(labelText: 'Email'),
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) =>
                        (value == null || !value.contains('@'))
                        ? 'Enter a valid email'
                        : null,
                  ),
                  TextFormField(
                    controller: password,
                    decoration: const InputDecoration(labelText: 'Password'),
                    obscureText: true,
                    validator: (value) => (value == null || value.length < 12)
                        ? 'Use at least 12 characters'
                        : null,
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      dialogError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy
                  ? null
                  : () => setDialogState(() {
                      register = !register;
                      dialogError = null;
                    }),
              child: Text(
                register ? 'I already have an account' : 'Create account',
              ),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => busy = true);
                      try {
                        // Registration creates a student, then signs them in.
                        if (register) {
                          await _api.register(
                            name: name.text.trim(),
                            email: email.text.trim(),
                            password: password.text,
                          );
                        }
                        final session = await _api.login(
                          email: email.text.trim(),
                          password: password.text,
                        );
                        if (!mounted) return;
                        setState(() {
                          _token = session['token'] as String;
                          final user = session['user'] as Map<String, dynamic>;
                          _userName = user['name'] as String;
                          _role = user['role'] as String;
                        });
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                        await _loadRecords();
                      } on ApiException catch (error) {
                        setDialogState(() {
                          busy = false;
                          dialogError = error.message;
                        });
                      }
                    },
              child: Text(
                busy
                    ? 'Please wait…'
                    : register
                    ? 'Register'
                    : 'Sign in',
              ),
            ),
          ],
        ),
      ),
    );
    await Navigator.of(context, rootNavigator: true).push(dialogRoute);
    await dialogRoute.completed;
    name.dispose();
    email.dispose();
    password.dispose();
  }

  Future<void> _bookSlot() async {
    // Booking needs an authenticated student; the API rechecks slot availability.
    if (_token == null) {
      await _showAccountDialog();
      if (!mounted || _token == null) return;
    }
    final availableSlots = _slots
        .where((slot) => slot['status'] == 'available')
        .toList();
    if (availableSlots.isEmpty) {
      _notify('There are no available consultation slots to request.');
      return;
    }
    final formKey = GlobalKey<FormState>();
    final topic = TextEditingController();
    var selectedSlot = availableSlots.first['id'];
    final dialogRoute = DialogRoute<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('Request a consultation'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<dynamic>(
                    initialValue: selectedSlot,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Available slot',
                    ),
                    items: availableSlots
                        .map(
                          (slot) => DropdownMenuItem<dynamic>(
                            value: slot['id'],
                            child: Text(
                              '${_formatDate(slot['startsAt'])} · ${slot['facultyName']}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setDialogState(() => selectedSlot = value),
                  ),
                  TextFormField(
                    controller: topic,
                    decoration: const InputDecoration(
                      labelText: 'Consultation topic',
                    ),
                    validator: (value) =>
                        (value == null || value.trim().length < 3)
                        ? 'Describe your consultation topic'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate() || selectedSlot == null) {
                  return;
                }
                try {
                  await _api.createAppointment(
                    token: _token!,
                    slotId: selectedSlot,
                    topic: topic.text.trim(),
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  await _loadRecords();
                  _notify('Consultation requested and saved.');
                } on ApiException catch (error) {
                  _notify(error.message);
                }
              },
              child: const Text('Request slot'),
            ),
          ],
        ),
      ),
    );
    await Navigator.of(context, rootNavigator: true).push(dialogRoute);
    await dialogRoute.completed;
    topic.dispose();
  }

  Future<void> _joinWaitlist() async {
    if (_token == null) {
      await _showAccountDialog();
      if (!mounted || _token == null) return;
    }
    final bookedSlots = _slots
        .where((slot) => slot['status'] == 'booked')
        .toList();
    if (bookedSlots.isEmpty) {
      _notify('There are no booked slots with a wait-list to join.');
      return;
    }
    final formKey = GlobalKey<FormState>();
    final topic = TextEditingController();
    var selectedSlot = bookedSlots.first['id'];
    final dialogRoute = DialogRoute<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('Join a consultation wait-list'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<dynamic>(
                    initialValue: selectedSlot,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Booked slot'),
                    items: bookedSlots
                        .map(
                          (slot) => DropdownMenuItem<dynamic>(
                            value: slot['id'],
                            child: Text(
                              '${_formatDate(slot['startsAt'])} · ${slot['facultyName']}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setDialogState(() => selectedSlot = value),
                  ),
                  TextFormField(
                    controller: topic,
                    decoration: const InputDecoration(
                      labelText: 'Consultation topic',
                    ),
                    validator: (value) =>
                        (value == null || value.trim().length < 3)
                        ? 'Describe your consultation topic'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate() || selectedSlot == null) {
                  return;
                }
                try {
                  await _api.joinWaitlist(
                    token: _token!,
                    slotId: selectedSlot,
                    topic: topic.text.trim(),
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  _notify('Added to the wait-list for this consultation.');
                } on ApiException catch (error) {
                  _notify(error.message);
                }
              },
              child: const Text('Join wait-list'),
            ),
          ],
        ),
      ),
    );
    await Navigator.of(context, rootNavigator: true).push(dialogRoute);
    await dialogRoute.completed;
    topic.dispose();
  }

  Future<void> _createSlot() async {
    if (_token == null || _role != 'faculty') {
      _notify('Sign in with a faculty account to publish availability.');
      return;
    }
    final start = DateTime.now().add(const Duration(days: 2));
    try {
      await _api.createSlot(
        token: _token!,
        startsAt: start,
        endsAt: start.add(const Duration(minutes: 30)),
      );
      await _loadRecords();
      _notify('A 30-minute consultation slot was published.');
    } on ApiException catch (error) {
      _notify(error.message);
    }
  }

  Future<void> _cancelAppointment(Map<String, dynamic> appointment) async {
    if (_token == null) return;
    try {
      await _api.cancelAppointment(_token!, appointment['id']);
      await _loadRecords();
      _notify(
        'Appointment cancelled. The slot was released or wait-list advanced.',
      );
    } on ApiException catch (error) {
      _notify(error.message);
    }
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final milestone = _milestones[_week]!;
    final isPreview = !_apiAvailable || _token == null;
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (MediaQuery.sizeOf(context).width >= 900) _buildSideNavigation(),
            Expanded(
              child: Column(
                children: [
                  _buildTopBar(isPreview),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1180),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildWeekCard(milestone),
                              const SizedBox(height: 24),
                              if (isPreview) _buildPreviewNotice(),
                              if (_error != null) _buildErrorNotice(_error!),
                              _buildSectionHeader(),
                              const SizedBox(height: 16),
                              _buildStats(),
                              const SizedBox(height: 24),
                              _buildMainContent(),
                              const SizedBox(height: 24),
                              _buildEvidenceCard(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (MediaQuery.sizeOf(context).width < 900)
                    NavigationBar(
                      selectedIndex: _section,
                      onDestinationSelected: (index) =>
                          setState(() => _section = index),
                      destinations: const [
                        NavigationDestination(
                          icon: Icon(Icons.dashboard_outlined),
                          label: 'Overview',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.event_note_outlined),
                          label: 'Consultations',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.calendar_month_outlined),
                          label: 'Availability',
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSideNavigation() {
    return Container(
      width: 246,
      color: const Color(0xFF102E56),
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.school_rounded, color: Colors.white, size: 35),
          const SizedBox(height: 10),
          const Text(
            'FACULTY\nCONSULTATION',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 34),
          _navItem(0, Icons.dashboard_outlined, 'Overview'),
          _navItem(1, Icons.event_note_outlined, 'Consultations'),
          _navItem(2, Icons.calendar_month_outlined, 'Availability'),
          const Spacer(),
          const Divider(color: Colors.white24),
          const Text(
            'PROJECT 13  ·  AY 2026–27',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _navItem(int index, IconData icon, String label) {
    final selected = _section == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          selected: selected,
          selectedTileColor: Colors.white.withValues(alpha: 0.14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          leading: Icon(icon, color: Colors.white),
          title: Text(label, style: const TextStyle(color: Colors.white)),
          onTap: () => setState(() => _section = index),
        ),
      ),
    );
  }

  Widget _buildTopBar(bool isPreview) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE7ECF2))),
      ),
      child: Row(
        children: [
          if (MediaQuery.sizeOf(context).width < 900)
            const Icon(Icons.school_rounded, color: Color(0xFF174A8B)),
          if (MediaQuery.sizeOf(context).width < 900) const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Faculty Consultation Scheduler',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          _statusChip(isPreview),
          const SizedBox(width: 14),
          if (_userName == null)
            OutlinedButton.icon(
              onPressed: _apiAvailable ? _showAccountDialog : null,
              icon: const Icon(Icons.login),
              label: const Text('Sign in'),
            )
          else
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'signout') {
                  setState(() {
                    _token = null;
                    _userName = null;
                    _role = null;
                    _slots = [];
                    _appointments = [];
                  });
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'account',
                  enabled: false,
                  child: Text('$_userName · $_role'),
                ),
                const PopupMenuItem(value: 'signout', child: Text('Sign out')),
              ],
              child: CircleAvatar(
                backgroundColor: const Color(0xFFDCE8F7),
                child: Text(_userName!.substring(0, 1).toUpperCase()),
              ),
            ),
        ],
      ),
    );
  }

  Widget _statusChip(bool isPreview) {
    final text = _checkingApi
        ? 'Checking API…'
        : !_apiAvailable
        ? 'API offline'
        : _token == null
        ? 'MySQL connected · sign in'
        : 'MySQL connected';
    final color = !_apiAvailable && !_checkingApi
        ? const Color(0xFF9A4B16)
        : const Color(0xFF28744B);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: isPreview ? const Color(0xFFFFF1D5) : const Color(0xFFE7F5EB),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 8, color: color),
          const SizedBox(width: 7),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekCard(_Milestone milestone) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF123C70), Color(0xFF2467A8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'WEEK $_week',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              DropdownButton<int>(
                value: _week,
                dropdownColor: const Color(0xFF123C70),
                underline: const SizedBox.shrink(),
                iconEnabledColor: Colors.white,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
                items: _milestones.keys
                    .map(
                      (week) => DropdownMenuItem(
                        value: week,
                        child: Text('Week $week'),
                      ),
                    )
                    .toList(),
                onChanged: (week) {
                  if (week != null) {
                    setState(() => _week = week);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 17),
          Text(
            milestone.title,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 9),
          Text(
            milestone.description,
            style: const TextStyle(color: Color(0xFFE3EDFA), height: 1.55),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(
                Icons.assignment_outlined,
                size: 17,
                color: Color(0xFFBDD7F5),
              ),
              const SizedBox(width: 8),
              Text(
                milestone.assessment,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                'Milestone $_week of 18',
                style: const TextStyle(color: Color(0xFFD1E2F5), fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewNotice() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E7),
        border: Border.all(color: const Color(0xFFEACD94)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Color(0xFF8A5A10)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _apiAvailable
                  ? 'You are viewing a preview. Sign in to load live MySQL records; preview data is not saved.'
                  : 'Preview data only — the MySQL API is not reachable, so changes cannot be saved.',
              style: const TextStyle(color: Color(0xFF714B0E)),
            ),
          ),
          if (!_apiAvailable)
            TextButton(onPressed: _checkApi, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildErrorNotice(String message) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEEEE),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }

  Widget _buildSectionHeader() {
    final heading = switch (_section) {
      1 => 'Consultation requests',
      2 => 'Faculty availability',
      _ => 'Your consultation workspace',
    };
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                heading,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                _userName == null
                    ? 'A clear view of upcoming appointments and faculty availability.'
                    : 'Welcome back, $_userName.',
                style: const TextStyle(color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            if (_role == 'student' &&
                _slots.any((slot) => slot['status'] == 'booked'))
              OutlinedButton.icon(
                onPressed: _joinWaitlist,
                icon: const Icon(Icons.format_list_numbered),
                label: const Text('Join wait-list'),
              ),
            if (_section == 2 && _role == 'faculty')
              FilledButton.icon(
                onPressed: _createSlot,
                icon: const Icon(Icons.add),
                label: const Text('Publish slot'),
              )
            else
              FilledButton.icon(
                onPressed: _bookSlot,
                icon: const Icon(Icons.add),
                label: const Text('Request consultation'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildStats() {
    final appointments = _token == null ? _previewAppointments : _appointments;
    final available = _token == null
        ? 4
        : _slots.where((slot) => slot['status'] == 'available').length;
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = constraints.maxWidth < 620 ? 2 : 3;
        final width = (constraints.maxWidth - 14 * (count - 1)) / count;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            SizedBox(
              width: width,
              child: _statCard(
                'Upcoming consultations',
                '${appointments.length}',
                Icons.event_available_outlined,
                const Color(0xFF2563A6),
              ),
            ),
            SizedBox(
              width: width,
              child: _statCard(
                'Open consultation slots',
                '$available',
                Icons.schedule_outlined,
                const Color(0xFF25835B),
              ),
            ),
            SizedBox(
              width: width,
              child: _statCard(
                'Booking safeguards',
                'Active',
                Icons.verified_user_outlined,
                const Color(0xFF8452A2),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8EDF3)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent() {
    final authenticated = _token != null;
    final records = authenticated ? _appointments : _previewAppointments;
    final title = _section == 2
        ? 'Available consultation slots'
        : 'Upcoming consultations';
    if (_loadingRecords) {
      return const Center(child: CircularProgressIndicator());
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 820;
        final appointmentsCard = _panel(
          title,
          records.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 30),
                  child: Center(child: Text('No upcoming consultations yet.')),
                )
              : Column(
                  children: records.map((record) {
                    final startsAt =
                        record['startsAt']?.toString() ?? 'Time not provided';
                    final topic = record['topic']?.toString() ?? 'Consultation';
                    final faculty =
                        record['facultyName']?.toString() ?? 'Faculty member';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF1FA),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.event_note_outlined,
                          color: Color(0xFF174A8B),
                        ),
                      ),
                      title: Text(
                        topic,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text('$faculty  ·  ${_formatDate(startsAt)}'),
                      trailing: authenticated && record['id'] != null
                          ? IconButton(
                              tooltip: 'Cancel consultation',
                              onPressed: () => _cancelAppointment(record),
                              icon: const Icon(Icons.close),
                            )
                          : null,
                    );
                  }).toList(),
                ),
        );
        final slots = authenticated
            ? _slots
                  .where((slot) => slot['status'] == 'available')
                  .take(4)
                  .toList()
            : <Map<String, dynamic>>[];
        final availabilityCard = _panel(
          'Faculty availability',
          authenticated
              ? slots.isEmpty
                    ? const Text('No available slots are currently published.')
                    : Column(
                        children: slots.map((slot) {
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.access_time,
                              color: Color(0xFF25835B),
                            ),
                            title: Text(
                              _formatDate(slot['startsAt']?.toString() ?? ''),
                            ),
                            subtitle: Text(
                              slot['facultyName']?.toString() ?? 'Faculty',
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios,
                              size: 15,
                            ),
                          );
                        }).toList(),
                      )
              : const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FeatureLine(
                      icon: Icons.lock_clock,
                      text: 'Book only open faculty time slots',
                    ),
                    _FeatureLine(
                      icon: Icons.sync,
                      text: 'Prevent double-booking with transactions',
                    ),
                    _FeatureLine(
                      icon: Icons.notifications_active_outlined,
                      text: 'Queue an appointment reminder',
                    ),
                    _FeatureLine(
                      icon: Icons.groups_outlined,
                      text: 'Promote the next wait-listed student',
                    ),
                  ],
                ),
        );
        // Navigation destinations show their own task; Overview combines both.
        if (_section == 1) return appointmentsCard;
        if (_section == 2) return availabilityCard;
        return narrow
            ? Column(
                children: [
                  appointmentsCard,
                  const SizedBox(height: 18),
                  availabilityCard,
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: appointmentsCard),
                  const SizedBox(width: 18),
                  Expanded(flex: 2, child: availabilityCard),
                ],
              );
      },
    );
  }

  Widget _panel(String title, Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE8EDF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 15),
          child,
        ],
      ),
    );
  }

  Widget _buildEvidenceCard() {
    final items = switch (_week) {
      13 => const [
        'Atomic booking transaction',
        '24-hour reminder queue',
        'Cancellation and wait-list promotion',
      ],
      14 => const [
        'Student, faculty, and staff roles',
        'Password hashing and short-lived tokens',
        'Request validation and protected settings',
      ],
      15 => const [
        'API validation and authentication tests',
        'Regression checks for booking conflicts',
        'Manual cross-role test cases',
      ],
      16 => const [
        'Database health endpoint',
        'Connection pool and bounded result sets',
        'Environment-based deployment configuration',
      ],
      17 => const [
        'Student sign-in and booking scenarios',
        'Faculty slot-publishing scenario',
        'Known limitations and maintenance notes',
      ],
      _ => const [
        'End-to-end booking and cancellation',
        'Architecture and data-flow walkthrough',
        'Security, testing, and recovery explanation',
      ],
    };
    return _panel(
      'Week $_week evidence checklist',
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: items
            .map(
              (item) => Chip(
                avatar: const Icon(Icons.check_circle_outline, size: 18),
                label: Text(item),
                backgroundColor: const Color(0xFFF0F5FB),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _Milestone {
  const _Milestone(this.title, this.description, this.assessment);
  final String title;
  final String description;
  final String assessment;
}

class _FeatureLine extends StatelessWidget {
  const _FeatureLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: const Color(0xFF25835B)),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(height: 1.4))),
        ],
      ),
    );
  }
}

class SchedulerApi {
  // Keep HTTP details and API error decoding out of the widget callbacks.
  Uri _uri(String path) => Uri.parse('$_apiBase$path');

  Future<bool> checkHealth() async {
    try {
      final response = await http
          .get(_uri('/health'))
          .timeout(const Duration(seconds: 3));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    return _post('/auth/login', {'email': email, 'password': password});
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _post('/auth/register', {
      'name': name,
      'email': email,
      'password': password,
    });
  }

  Future<List<Map<String, dynamic>>> getList(String path, String token) async {
    final response = await http.get(
      _uri(path),
      headers: {'Authorization': 'Bearer $token'},
    );
    final body = _decodeResponse(response);
    if (body is! List) {
      throw const ApiException('Unexpected data returned by the API.');
    }
    return body.cast<Map<String, dynamic>>();
  }

  Future<void> createAppointment({
    required String token,
    required dynamic slotId,
    required String topic,
  }) async {
    await _post('/appointments', {
      'slotId': slotId,
      'topic': topic,
    }, token: token);
  }

  Future<void> joinWaitlist({
    required String token,
    required dynamic slotId,
    required String topic,
  }) async {
    await _post('/waitlist', {'slotId': slotId, 'topic': topic}, token: token);
  }

  Future<void> createSlot({
    required String token,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async {
    await _post('/slots', {
      'startsAt': startsAt.toUtc().toIso8601String(),
      'endsAt': endsAt.toUtc().toIso8601String(),
    }, token: token);
  }

  Future<void> cancelAppointment(String token, dynamic id) async {
    final response = await http.post(
      _uri('/appointments/$id/cancel'),
      headers: {'Authorization': 'Bearer $token'},
    );
    _decodeResponse(response);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> values, {
    String? token,
  }) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (token != null) headers['Authorization'] = 'Bearer $token';
    final response = await http.post(
      _uri(path),
      headers: headers,
      body: jsonEncode(values),
    );
    final value = _decodeResponse(response);
    if (value is! Map<String, dynamic>) {
      throw const ApiException('Unexpected response returned by the API.');
    }
    return value;
  }

  dynamic _decodeResponse(http.Response response) {
    dynamic body;
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      throw const ApiException('The API returned an unreadable response.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = body is Map<String, dynamic> && body['error'] is String
          ? body['error'] as String
          : 'Request failed (${response.statusCode}).';
      throw ApiException(message);
    }
    return body;
  }
}

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
}

String _formatDate(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  final local = date.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final suffix = local.hour >= 12 ? 'PM' : 'AM';
  return '${months[local.month - 1]} ${local.day}, ${local.year} · $hour:$minute $suffix';
}
