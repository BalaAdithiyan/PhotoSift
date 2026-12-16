import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';
import 'core/model.dart';
import 'services/library.dart';
part 'features/browse.dart';
part 'features/review.dart';

void main() => runApp(const ProviderScope(child: PhotoSift()));
const pine = Color(0xff006454);
const lime = Color(0xffd2fa88);
const icons = [
  Icons.camera_alt_outlined,
  Icons.chat_outlined,
  Icons.photo_camera_back_outlined,
  Icons.send_outlined,
  Icons.public,
  Icons.screenshot,
  Icons.download,
  Icons.article_outlined,
  Icons.folder_outlined,
];

void toast(BuildContext c, String text) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));
void open(BuildContext c, Widget page) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => page));
Future<bool> confirm(
  BuildContext c,
  String title,
  String body,
  String action,
) async =>
    await showDialog<bool>(
      context: c,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

class PhotoSift extends ConsumerStatefulWidget {
  const PhotoSift({super.key});
  @override
  ConsumerState<PhotoSift> createState() => _App();
}

class _App extends ConsumerState<PhotoSift> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    final l = ref.read(library);
    if (s == AppLifecycleState.paused) l.pause();
    if (s == AppLifecycleState.resumed) l.resume();
  }

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: pine, brightness: b),
      scaffoldBackgroundColor: b == Brightness.light
          ? const Color(0xfff6f8f5)
          : null,
      useMaterial3: true,
    );
    return MaterialApp(
      title: 'PhotoSift',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: const Shell(),
      builder: (context, child) => Consumer(
        builder: (context, ref, _) {
          final l = ref.watch(library);
          if (!l.ready) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (l.locked) {
            return Scaffold(
              body: Center(
                child: FilledButton.icon(
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('Unlock PhotoSift'),
                  onPressed: () async {
                    if (await l.authenticate()) {
                      l.locked = false;
                      await l.refresh();
                    }
                  },
                ),
              ),
            );
          }
          if (!l.allowed) {
            return Scaffold(
              body: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.filter_vintage_rounded,
                          color: pine,
                          size: 80,
                        ),
                        Text(
                          'PhotoSift',
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Find your best shots. Clear the clutter.\nYour photos are analyzed on this device.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 28),
                        if (l.loading)
                          const CircularProgressIndicator()
                        else ...[
                          FilledButton(
                            onPressed: () => l.refresh(request: true),
                            child: const Text('Choose photo access'),
                          ),
                          TextButton(
                            onPressed: PhotoManager.openSetting,
                            child: const Text('Open settings'),
                          ),
                          Text(l.status),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          return child!;
        },
      ),
    );
  }
}

class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});
  @override
  ConsumerState<Shell> createState() => _Shell();
}

class _Shell extends ConsumerState<Shell> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: [
        const Home(),
        const Browse('Gallery'),
        const Sessions(),
        const Browse('Favorites'),
      ][tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.grid_view), label: 'Gallery'),
          NavigationDestination(icon: Icon(Icons.swipe), label: 'Swipe'),
          NavigationDestination(
            icon: Icon(Icons.favorite_border),
            label: 'Favorites',
          ),
        ],
      ),
    );
  }
}

class Home extends ConsumerWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(library);
    final all = l.items.values;
    final now = DateTime.now();
    final counts = <String, int>{}, sizes = <String, int>{};
    for (final p in all) {
      counts[p.source] = (counts[p.source] ?? 0) + 1;
      sizes[p.source] = (sizes[p.source] ?? 0) + p.size;
    }
    final categories = sources.toList()
      ..sort((a, b) => (sizes[b] ?? 0).compareTo(sizes[a] ?? 0));
    final dup = groups(all, exact: true);
    final savings = dup
        .expand((g) => g.skip(1))
        .where((p) => !p.protected)
        .fold(0, (n, p) => n + p.size);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'PhotoSift',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -1),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: l.loading ? null : () => l.refresh(),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => open(context, const Settings()),
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          Text(
            'Good ${now.hour < 12
                ? "morning"
                : now.hour < 18
                ? "afternoon"
                : "evening"}',
            style: text.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -1,
            ),
          ),
          Text(
            '${all.length} photos  ·  ${space(sizes.values.fold(0, (a, b) => a + b))} indexed',
          ),
          if (l.limited)
            TextButton(
              onPressed: () =>
                  PhotoManager.presentLimited(type: RequestType.image),
              child: const Text('Limited access • Manage photos'),
            ),
          if (l.status.isNotEmpty) Text(l.status, style: text.bodySmall),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(colors: [Color(0xff073e37), pine]),
            ),
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.auto_awesome, color: lime),
                    SizedBox(width: 8),
                    Text(
                      'SMART CLEANUP',
                      style: TextStyle(
                        color: lime,
                        letterSpacing: 2,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  savings > 0
                      ? 'Up to ${space(savings)} in copies'
                      : 'A little lighter, daily.',
                  style: text.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Review at your pace. You decide what goes.',
                  style: TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: lime,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () => open(context, const Sessions()),
                  label: Text(
                    l.session && l.queue.isNotEmpty
                        ? 'Resume cleanup'
                        : 'Start smart cleanup',
                  ),
                  icon: const Icon(Icons.arrow_forward),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Smart collections', style: text.titleLarge),
          for (final pair in [
            ('Exact duplicates', Icons.copy_all),
            ('Similar shots', Icons.burst_mode_outlined),
            ('Blurry photos', Icons.blur_on),
            ('Forgotten screenshots', Icons.history),
            ('On this day', Icons.auto_stories_outlined),
            ('Documents', Icons.description_outlined),
            ('Albums & tags', Icons.sell_outlined),
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(pair.$2),
              title: Text(pair.$1),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => open(context, Browse(pair.$1)),
            ),
          Text('Storage by source', style: text.titleLarge),
          const Text(
            'Automatic sources are estimates. Tap a photo to correct yours.',
          ),
          for (final s in categories)
            ListTile(
              leading: Icon(icons[sources.indexOf(s)]),
              title: Text(s),
              subtitle: LinearProgressIndicator(
                value:
                    (sizes[s] ?? 0) /
                    ((sizes.values.fold(0, (a, b) => a + b)) + 1),
              ),
              trailing: Text('${counts[s] ?? 0}  •  ${space(sizes[s] ?? 0)}'),
              onTap: () => open(context, Browse(s)),
            ),
        ],
      ),
    );
  }
}

class Settings extends ConsumerWidget {
  const Settings({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(library);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            value: l.lockEnabled,
            title: const Text('Biometric lock'),
            subtitle: const Text(
              'Protects this app only. Losing biometric access may require reinstalling and losing local organization.',
            ),
            onChanged: (v) async {
              if (await l.authenticate()) {
                l.state['lock'] = v;
                await l.persist();
              } else if (context.mounted) {
                toast(context, 'Biometrics unavailable or canceled');
              }
            },
          ),
          const ListTile(
            title: Text('Private by design'),
            subtitle: Text(
              'No account or uploads. Tags, hearts and reviews stay in this app. Uninstalling removes them. System favorites are protected separately. Cloud-only originals may be unavailable.',
            ),
          ),
          ListTile(
            title: const Text('Manage photo permissions'),
            onTap: PhotoManager.openSetting,
          ),
          ListTile(
            title: const Text('Open-source licenses'),
            onTap: () =>
                showLicensePage(context: context, applicationName: 'PhotoSift'),
          ),
        ],
      ),
    );
  }
}
