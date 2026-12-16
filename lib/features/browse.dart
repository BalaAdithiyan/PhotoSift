part of '../main.dart';

class Picture extends ConsumerStatefulWidget {
  final Shot photo;
  final int side;
  const Picture(this.photo, {super.key, this.side = 360});
  @override
  ConsumerState<Picture> createState() => _Picture();
}

class _Picture extends ConsumerState<Picture> {
  late Future<Uint8List?> future;
  void fetch() {
    final a = ref.read(library).assets[widget.photo.id];
    future = a == null ? Future.value(null) : preview(a, widget.side);
  }

  @override
  void initState() {
    super.initState();
    fetch();
  }

  @override
  void didUpdateWidget(Picture old) {
    super.didUpdateWidget(old);
    if (old.photo != widget.photo || widget.side != old.side) fetch();
  }

  @override
  Widget build(BuildContext c) => FutureBuilder<Uint8List?>(
    future: future,
    builder: (c, s) {
      if (s.connectionState != ConnectionState.done) {
        return ColoredBox(color: Theme.of(c).colorScheme.surfaceContainerHigh);
      }
      if (s.data == null) {
        return const Center(
          child: Tooltip(
            message: 'Original unavailable on this device',
            child: Icon(Icons.cloud_off),
          ),
        );
      }
      return Image.memory(
        s.data!,
        fit: widget.side > 500 ? BoxFit.contain : BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    },
  );
}

class Heart extends StatelessWidget {
  final Shot p;
  final Library l;
  const Heart(this.p, this.l, {super.key});
  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: p.heart ? 'Unfavorite' : 'Favorite',
    onPressed: () {
      p.data['heart'] = !p.heart;
      l.edit(p);
    },
    icon: Icon(
      p.heart ? Icons.favorite : Icons.favorite_outline,
      color: p.heart ? Colors.redAccent : null,
    ),
  );
}

Future<void> label(BuildContext context, Library l, List<Shot> photos) async {
  String input = '';
  final result = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Add to album or tag'),
      content: TextField(
        autofocus: true,
        onChanged: (v) => input = v.trim(),
        decoration: const InputDecoration(hintText: 'e.g. Weekend trips'),
      ),
      actions: [
        for (final type in ['Tag', 'Album'])
          TextButton(
            onPressed: () {
              if (input.isNotEmpty) Navigator.pop(c, '$type · $input');
            },
            child: Text(type),
          ),
      ],
    ),
  );
  if (result != null) {
    for (final p in photos) {
      if (!p.labels.contains(result)) {
        p.data['labels'] = [...p.labels, result];
        l.edit(p);
      }
    }
  }
}

Future<void> share(BuildContext context, Library l, List<Shot> photos) async {
  final box = context.findRenderObject()! as RenderBox;
  final success = await l.share(
    photos,
    box.localToGlobal(Offset.zero) & box.size,
  );
  if (!success && context.mounted) {
    toast(context, 'Could not share. Check that originals are available.');
  }
}

class Browse extends ConsumerStatefulWidget {
  final String title;
  const Browse(this.title, {super.key});
  @override
  ConsumerState<Browse> createState() => _Browse();
}

class _Browse extends ConsumerState<Browse> {
  String filter = '', sort = 'Date';
  final selected = <String>{};
  @override
  Widget build(BuildContext context) {
    final l = ref.watch(library);
    final t = widget.title;
    final now = DateTime.now();
    final grouped = t == 'Exact duplicates' || t == 'Similar shots';
    final sets = grouped
        ? groups(l.items.values, exact: t == 'Exact duplicates')
        : <List<Shot>>[];
    final badges = <String, String>{};
    for (int i = 0; i < sets.length; i++) {
      for (final p in sets[i]) {
        badges[p.id] = '${i + 1} ${p == sets[i].first ? "★ Best" : ""}';
      }
    }
    final list = (grouped ? sets.expand((g) => g) : l.items.values)
        .where(
          (p) =>
              p.matches(filter) &&
              switch (t) {
                'Gallery' || 'Exact duplicates' || 'Similar shots' => true,
                'Favorites' => p.heart,
                'Blurry photos' => p.blurry,
                'Documents' => p.source == t || p.data['doc'] == true,
                'Forgotten screenshots' =>
                  p.source == 'Screenshots' &&
                      now.difference(p.date).inDays > 30,
                'On this day' =>
                  p.date.year < now.year &&
                      p.date.month == now.month &&
                      p.date.day == now.day,
                _ => p.source == t || p.labels.contains(t),
              },
        )
        .toList();
    if (!grouped) {
      list.sort(
        (a, b) => switch (sort) {
          'Size' => b.size.compareTo(a.size),
          'Source' => a.source.compareTo(b.source),
          'Resolution' => b.pixels.compareTo(a.pixels),
          _ => b.date.compareTo(a.date),
        },
      );
    }
    final picked = selected.map((k) => l.items[k]).whereType<Shot>().toList();
    final labels =
        l.items.values.expand((p) => p.labels.cast<String>()).toSet().toList()
          ..sort();
    void toggle(Shot p) => setState(() {
      if (!selected.add(p.id)) selected.remove(p.id);
    });
    if (t == 'Albums & tags') {
      return Scaffold(
        appBar: AppBar(title: Text(t)),
        body: ListView(
          children: [
            const ListTile(
              title: Text(
                'Long press photos in Gallery, then tap the tag icon to create an album or tag.',
              ),
            ),
            for (final name in labels)
              ListTile(
                title: Text(name),
                onTap: () => open(context, Browse(name)),
              ),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(picked.isEmpty ? t : '${picked.length} selected'),
        actions: [
          if (picked.isNotEmpty) ...[
            IconButton(
              tooltip: 'Add label',
              onPressed: () => label(context, l, picked),
              icon: const Icon(Icons.sell_outlined),
            ),
            IconButton(
              tooltip: 'Share',
              onPressed: () => share(context, l, picked),
              icon: const Icon(Icons.share),
            ),
            IconButton(
              tooltip: 'Clear',
              onPressed: () => setState(selected.clear),
              icon: const Icon(Icons.close),
            ),
          ] else ...[
            if (!grouped)
              PopupMenuButton<String>(
                tooltip: 'Sort by $sort',
                icon: const Icon(Icons.sort),
                onSelected: (v) => setState(() => sort = v),
                itemBuilder: (_) => [
                  for (final key in ['Date', 'Size', 'Source', 'Resolution'])
                    PopupMenuItem(value: key, child: Text(key)),
                ],
              ),
            IconButton(
              tooltip: 'Review these photos',
              onPressed: list.isEmpty ? null : () => begin(context, l, list, t),
              icon: const Icon(Icons.swipe),
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: TextField(
              onChanged: (v) => setState(() => filter = v),
              decoration: InputDecoration(
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                prefixIcon: const Icon(Icons.search),
                hintText: 'Name, tag, source or YYYY-MM-DD',
              ),
            ),
          ),
          if (grouped)
            const Padding(
              padding: EdgeInsets.all(10),
              child: Text(
                'Matching numbers form a group. ★ suggests a keeper. Compare before removing anything.',
              ),
            ),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Text(
                      l.status.isEmpty ? 'No photos here yet' : l.status,
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(6),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 165,
                          crossAxisSpacing: 4,
                          mainAxisSpacing: 4,
                        ),
                    itemCount: list.length,
                    itemBuilder: (c, i) {
                      final p = list[i];
                      return InkWell(
                        onLongPress: () => toggle(p),
                        onTap: () => picked.isEmpty
                            ? open(context, Viewer(p.id))
                            : toggle(p),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Picture(p),
                              if (selected.contains(p.id))
                                const ColoredBox(
                                  color: Color(0x88005748),
                                  child: Icon(
                                    Icons.check_circle,
                                    color: Colors.white,
                                  ),
                                ),
                              Align(
                                alignment: Alignment.topRight,
                                child: Heart(p, l),
                              ),
                              if (grouped)
                                Align(
                                  alignment: Alignment.bottomLeft,
                                  child: ColoredBox(
                                    color: Colors.black87,
                                    child: Text(
                                      ' ${badges[p.id]} ',
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class Viewer extends ConsumerWidget {
  final String id;
  const Viewer(this.id, {super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(library);
    final p = l.items[id];
    if (p == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Photo unavailable')),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(p.name),
        actions: [
          Heart(p, l),
          IconButton(
            tooltip: 'Label',
            onPressed: () => label(context, l, [p]),
            icon: const Icon(Icons.sell_outlined),
          ),
          IconButton(
            tooltip: 'Share',
            onPressed: () => share(context, l, [p]),
            icon: const Icon(Icons.share),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: InteractiveViewer(
                maxScale: 6,
                child: Picture(p, side: 2400),
              ),
            ),
            Text(
              '${p.day}  •  ${p.size == 0 ? "Size unknown" : space(p.size)}${p.system ? "  •  System favorite" : ""}',
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(p.data['manual'] == null ? 'Likely source  ' : 'Source  '),
                DropdownButton<String>(
                  value: p.source,
                  items: [
                    for (final v in sources)
                      DropdownMenuItem(value: v, child: Text(v)),
                  ],
                  onChanged: (v) {
                    p.data['manual'] = v;
                    l.edit(p);
                  },
                ),
              ],
            ),
            if (p.labels.isNotEmpty)
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final name in p.labels)
                      InputChip(
                        label: Text(name),
                        onDeleted: () {
                          p.labels.remove(name);
                          l.edit(p);
                        },
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
