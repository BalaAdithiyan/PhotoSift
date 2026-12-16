part of '../main.dart';

Future<void> begin(
  BuildContext c,
  Library l,
  Iterable<Shot> photos,
  String name,
) async {
  if (l.loading || l.deleting) {
    toast(c, 'Please wait for the library');
    return;
  }
  if (l.queue.isNotEmpty &&
      !await confirm(
        c,
        'Start a different session?',
        'Your review tray stays. The old queue and undo history will be replaced.',
        'Start',
      )) {
    return;
  }
  if (!c.mounted) return;
  l.start(photos, name);
  open(c, const Review());
}

class Sessions extends ConsumerWidget {
  const Sessions({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final l = ref.watch(library);
    final all = l.items.values;
    final months = all.map((p) => p.day.substring(0, 7)).toSet();
    return Scaffold(
      appBar: AppBar(title: const Text('Choose a cleanup')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Swipe right to keep, left to review for removal, up to favorite or down to skip. Favorites are protected.',
          ),
          const SizedBox(height: 20),
          if (l.session)
            FilledButton(
              onPressed: () => open(c, const Review()),
              child: Text(
                l.queue.isEmpty
                    ? 'Last session summary'
                    : 'Resume • ${l.queue.length} left',
              ),
            ),
          TrayLink(l),
          ListTile(
            leading: const Icon(Icons.sunny),
            title: const Text('Daily 20'),
            subtitle: const Text('Up to 20 unreviewed photos'),
            onTap: () => begin(
              c,
              l,
              all
                  .where(
                    (p) =>
                        !p.protected &&
                        p.data['reviewed'] != true &&
                        !l.tray.contains(p.id),
                  )
                  .take(20),
              'Daily 20',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Entire gallery'),
            onTap: () => begin(c, l, all, 'All photos'),
          ),
          ExpansionTile(
            title: const Text('By source'),
            children: [
              for (final s in sources)
                ListTile(
                  title: Text(s),
                  onTap: () => begin(c, l, all.where((p) => p.source == s), s),
                ),
            ],
          ),
          ExpansionTile(
            title: const Text('By month'),
            children: [
              for (final m in months)
                ListTile(
                  title: Text(m),
                  onTap: () =>
                      begin(c, l, all.where((p) => p.day.startsWith(m)), m),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class TrayLink extends StatelessWidget {
  final Library l;
  const TrayLink(this.l, {super.key});
  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.delete_outline),
    onPressed: () => open(context, const Tray()),
    label: Text('Review pending removals (${l.pending.length})'),
  );
}

class Review extends ConsumerStatefulWidget {
  const Review({super.key});
  @override
  ConsumerState<Review> createState() => _Review();
}

class _Review extends ConsumerState<Review> {
  Offset delta = Offset.zero;
  bool zoom = false;
  @override
  Widget build(BuildContext c) {
    final l = ref.watch(library);
    final p = l.current;
    final int total = l.state['total'] ?? 0;
    final done = total - l.queue.length;
    String direction() => delta.dx.abs() > delta.dy.abs()
        ? (delta.dx > 0 ? 'Keep' : 'Remove')
        : (delta.dy > 0 ? 'Skip' : 'Favorite');
    void act(String action) {
      setState(() {
        delta = Offset.zero;
        zoom = false;
      });
      l.decide(action);
    }

    final bytes = l.pending.fold(0, (s, p) => s + p.size);
    return Scaffold(
      appBar: AppBar(
        title: Text('$done of $total'),
        actions: [
          IconButton(
            tooltip: 'Undo',
            onPressed: l.history.isEmpty
                ? null
                : () {
                    setState(() => zoom = false);
                    l.undo();
                  },
            icon: const Icon(Icons.undo),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(value: total == 0 ? 1 : done / total),
            if (p == null)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.task_alt, size: 70, color: pine),
                      Text(
                        total == 0 ? 'No eligible photos' : 'Session complete',
                        style: Theme.of(c).textTheme.headlineSmall,
                      ),
                      Text('$done reviewed  •  ${l.pending.length} in tray'),
                      Text('${space(bytes)} estimated across the tray'),
                    ],
                  ),
                ),
              )
            else ...[
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: GestureDetector(
                    onDoubleTap: () => setState(() => zoom = !zoom),
                    onPanUpdate: zoom
                        ? null
                        : (d) => setState(() => delta += d.delta),
                    onPanCancel: () => setState(() => delta = Offset.zero),
                    onPanEnd: zoom
                        ? null
                        : (_) {
                            if (delta.distance > 85) {
                              act(direction());
                            } else {
                              setState(() => delta = Offset.zero);
                            }
                          },
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Transform.translate(
                          offset: delta,
                          child: Transform.rotate(
                            angle: delta.dx / 1400,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: AnimatedScale(
                                scale: zoom ? 2 : 1,
                                duration: const Duration(milliseconds: 180),
                                child: Picture(p, side: 1600),
                              ),
                            ),
                          ),
                        ),
                        if (delta.distance > 40)
                          Center(child: Chip(label: Text(direction()))),
                      ],
                    ),
                  ),
                ),
              ),
              Text(
                '${p.source}  •  ${p.day}  •  ${p.size > 0 ? space(p.size) : "Size unknown"}',
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final pair in [
                    ('Remove', Icons.delete_outline),
                    ('Favorite', Icons.favorite_border),
                    ('Skip', Icons.arrow_downward),
                    ('Keep', Icons.check),
                  ])
                    Column(
                      children: [
                        IconButton.filledTonal(
                          tooltip: pair.$1,
                          onPressed: () => act(pair.$1),
                          icon: Icon(pair.$2),
                        ),
                        Text(pair.$1),
                      ],
                    ),
                ],
              ),
            ],
            TrayLink(l),
          ],
        ),
      ),
    );
  }
}

class Tray extends ConsumerWidget {
  const Tray({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final l = ref.watch(library);
    final list = l.pending;
    final batch = list.take(100).toList();
    return Scaffold(
      appBar: AppBar(title: Text('Review • ${list.length}')),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Tap a photo to inspect it. Restore anything you want to keep. Changes may sync to other devices.',
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final p = list[i];
                  return ListTile(
                    leading: SizedBox.square(dimension: 52, child: Picture(p)),
                    title: Text(p.name, maxLines: 1),
                    subtitle: Text(p.day),
                    onTap: () => open(c, Viewer(p.id)),
                    trailing: TextButton(
                      onPressed: l.deleting ? null : () => l.restore(p),
                      child: const Text('Restore'),
                    ),
                  );
                },
              ),
            ),
            FilledButton(
              onPressed: list.isEmpty || l.deleting || l.loading
                  ? null
                  : () async {
                      if (!await confirm(
                        c,
                        'Move ${batch.length} to trash?',
                        'The first ${batch.length} photos in this tray will be submitted to your photo library. This may also remove synchronized copies.',
                        'Continue',
                      )) {
                        return;
                      }
                      final message = await l.trash(
                        batch.map((p) => p.id).toList(),
                      );
                      if (c.mounted) toast(c, message);
                    },
              child: Text(
                'Move ${batch.length} to trash • ~${space(batch.fold(0, (s, p) => s + p.size))}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
