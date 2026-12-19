// Settings → Advisors: the model and effort dropdowns and the allowed-models editor,
// ported from the macOS app (ModelSelect, EffortSelect, ModelAllowlist, ModelBrowser).

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../api/models.dart';
import '../theme/tokens.dart';
import 'components.dart';

const _effortOrder = ['none', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max'];

int effortRank(String e) {
  final i = _effortOrder.indexOf(e);
  return i < 0 ? 99 : i;
}

/// Efforts the chosen model supports (ChatGPT reports them); otherwise the usual levels.
List<String> effortsFor(String app, String model, List<ModelOption> options) {
  final lower = model.toLowerCase();
  for (final o in options) {
    if (o.id.toLowerCase() == lower && o.efforts.isNotEmpty) return o.efforts;
  }
  if (model.isEmpty && app == 'codex') {
    final all = {for (final o in options) ...o.efforts}.toList()..sort((a, b) => effortRank(a).compareTo(effortRank(b)));
    if (all.isNotEmpty) return all;
  }
  return app == 'claude' ? const ['low', 'medium', 'high', 'xhigh', 'max'] : const ['minimal', 'low', 'medium', 'high', 'xhigh'];
}

/// A dropdown of models: "Default" plus the models offered. With many models (OpenCode lists
/// hundreds) it opens a searchable list with a provider filter instead.
class ModelSelect extends StatelessWidget {
  final String value;
  final List<ModelOption> options;
  final ValueChanged<String> onChanged;
  final String advisor;
  final Future<List<ModelOption>> Function()? reload;
  const ModelSelect({super.key, required this.value, required this.options, required this.onChanged, required this.advisor, this.reload});

  @override
  Widget build(BuildContext context) {
    if (options.length <= 25) {
      final items = <(String, String)>[
        ('', 'Default'),
        for (final o in options) (o.id, o.name != o.id ? '${o.id} — ${o.name}' : o.id),
        if (value.isNotEmpty && !options.any((o) => o.id == value)) (value, '$value (not in the list)'),
      ];
      return Dropdown<String>(value: value, options: items, onChanged: onChanged);
    }
    return Btn(
      value.isEmpty ? 'Default' : value,
      icon: LucideIcons.chevronsUpDown,
      onPressed: () async {
        final r = await showDialog<List<String>>(
          context: context,
          builder: (_) => ModelBrowser(
            title: 'Default $advisor model',
            options: options,
            selection: value.isEmpty ? const [] : [value],
            single: true,
            reload: reload,
          ),
        );
        if (r != null) onChanged(r.isEmpty ? '' : r.first);
      },
    );
  }
}

/// A dropdown of reasoning efforts: "Default" plus the levels the model supports.
class EffortSelect extends StatelessWidget {
  final String value;
  final List<String> efforts;
  final ValueChanged<String> onChanged;
  const EffortSelect({super.key, required this.value, required this.efforts, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final seen = <String>{''};
    final items = <(String, String)>[('', 'Default')];
    for (final e in efforts) {
      if (seen.add(e)) items.add((e, e));
    }
    if (!seen.contains(value)) items.add((value, '$value (not offered)'));
    return Dropdown<String>(value: value, options: items, onChanged: onChanged);
  }
}

/// Allowed models of one advisor: chips you can remove, a searchable list of every model the
/// advisor offers, and any name you type.
class ModelAllowlist extends StatefulWidget {
  final List<String> selection;
  final List<ModelOption> options;
  final ValueChanged<List<String>> onChanged;
  final String advisor;
  final Future<List<ModelOption>> Function()? reload;
  const ModelAllowlist({super.key, required this.selection, required this.options, required this.onChanged, required this.advisor, this.reload});

  @override
  State<ModelAllowlist> createState() => _ModelAllowlistState();
}

class _ModelAllowlistState extends State<ModelAllowlist> {
  final _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _add() {
    final v = _custom.text.trim();
    if (v.isEmpty) return;
    if (!widget.selection.contains(v)) widget.onChanged([...widget.selection, v]);
    _custom.clear();
    setState(() {});
  }

  Future<void> _browse() async {
    await showDialog<List<String>>(
      context: context,
      builder: (_) => ModelBrowser(
        title: 'Allowed ${widget.advisor} models',
        options: widget.options,
        selection: widget.selection,
        onChanged: widget.onChanged,
        reload: widget.reload,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final sel = widget.selection;
    return SizedBox(
      width: 480,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sel.isNotEmpty) ...[
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final id in sel)
                  Container(
                    padding: const EdgeInsets.fromLTRB(8, 3, 4, 3),
                    decoration: BoxDecoration(color: t.text.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(id, style: T.mono.copyWith(fontSize: 11)),
                        const SizedBox(width: 3),
                        Tooltip(
                          message: 'Remove',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => widget.onChanged(sel.where((x) => x != id).toList()),
                            child: Padding(
                              padding: const EdgeInsets.all(1),
                              child: Icon(LucideIcons.circleX, size: 12, color: t.text3),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Btn(
                widget.options.isEmpty ? 'No model list' : 'Choose from ${widget.options.length} models…',
                icon: LucideIcons.list,
                onPressed: widget.options.isEmpty ? null : _browse,
              ),
              SizedBox(
                width: 170,
                child: TextField(
                  controller: _custom,
                  style: T.callout,
                  decoration: const InputDecoration(hintText: 'or type a name'),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _add(),
                ),
              ),
              Btn('Add', onPressed: _custom.text.trim().isEmpty ? null : _add),
              if (sel.isNotEmpty) LinkText('Clear', onTap: () => widget.onChanged(<String>[])),
            ],
          ),
        ],
      ),
    );
  }
}

/// The model list: search, provider filter, one checkbox per model (or, with [single], pick one).
/// With [onChanged] every change applies at once, as in the macOS app; with [single] the dialog
/// returns the chosen id (an empty list for "Default").
class ModelBrowser extends StatefulWidget {
  final String title;
  final List<ModelOption> options;
  final List<String> selection;
  final bool single;
  final ValueChanged<List<String>>? onChanged;
  final Future<List<ModelOption>> Function()? reload;
  const ModelBrowser({super.key, required this.title, required this.options, required this.selection, this.single = false, this.onChanged, this.reload});

  @override
  State<ModelBrowser> createState() => _ModelBrowserState();
}

class _ModelBrowserState extends State<ModelBrowser> {
  late List<ModelOption> options = widget.options;
  late List<String> selection = [...widget.selection];
  String query = '';
  String provider = '';
  bool onlySelected = false;
  bool refreshing = false;

  List<(String, int)> get providers {
    final counts = <String, int>{};
    for (final o in options) {
      if (o.provider.isNotEmpty) counts[o.provider] = (counts[o.provider] ?? 0) + 1;
    }
    final keys = counts.keys.toList()..sort();
    return [for (final k in keys) (k, counts[k]!)];
  }

  List<ModelOption> get shown {
    final q = query.trim().toLowerCase();
    return options
        .where(
          (m) =>
              (provider.isEmpty || m.provider == provider) &&
              (!onlySelected || selection.contains(m.id)) &&
              (q.isEmpty || m.id.toLowerCase().contains(q) || m.name.toLowerCase().contains(q)),
        )
        .toList();
  }

  void _set(List<String> next) {
    setState(() => selection = next);
    widget.onChanged?.call(next);
  }

  void _tap(ModelOption? m) {
    if (widget.single) {
      Navigator.pop(context, m == null ? <String>[] : <String>[m.id]);
      return;
    }
    if (m == null) return;
    _set(selection.contains(m.id) ? selection.where((x) => x != m.id).toList() : [...selection, m.id]);
  }

  Future<void> _reload() async {
    final r = widget.reload;
    if (r == null) return;
    setState(() => refreshing = true);
    try {
      final next = await r();
      if (mounted) {
        setState(() {
          options = next;
          if (provider.isNotEmpty && !next.any((m) => m.provider == provider)) provider = '';
        });
      }
    } catch (_) {
      // keep the list we have
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final list = shown;
    final provs = providers;
    final single = widget.single;
    final offset = single ? 1 : 0; // row 0 is "Default" when picking one
    return Dialog(
      backgroundColor: t.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: SizedBox(
        width: 600,
        height: 560,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(widget.title, style: T.title3)),
                  IconBtn(LucideIcons.x, tooltip: 'Close', onPressed: () => Navigator.pop(context)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      autofocus: true,
                      style: T.callout,
                      decoration: const InputDecoration(hintText: 'Search models', prefixIcon: Icon(LucideIcons.search, size: 14)),
                      onChanged: (v) => setState(() => query = v),
                    ),
                  ),
                  if (provs.length > 1) ...[
                    const SizedBox(width: 8),
                    Dropdown<String>(
                      value: provs.any((p) => p.$1 == provider) ? provider : '',
                      options: [('', 'All providers (${options.length})'), for (final (p, n) in provs) (p, '$p ($n)')],
                      onChanged: (v) => setState(() => provider = v),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (!single) ...[
                    Checkbox(
                      value: onlySelected,
                      visualDensity: VisualDensity.compact,
                      onChanged: (v) => setState(() => onlySelected = v ?? false),
                    ),
                    const Text('Only selected', style: T.callout),
                  ],
                  const Spacer(),
                  Text(
                    single ? '${list.length} shown' : '${list.length} shown · ${selection.length} selected',
                    style: T.caption.copyWith(color: t.text3),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: t.cardBorder),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: list.isEmpty && !single
                      ? Center(
                          child: Text(options.isEmpty ? 'No models listed.' : 'Nothing matches.', style: T.callout.copyWith(color: t.text3)),
                        )
                      : ListView.builder(
                          itemCount: list.length + offset,
                          itemExtent: 30,
                          itemBuilder: (context, i) {
                            if (single && i == 0) return _row(context, null, selection.isEmpty);
                            final m = list[i - offset];
                            return _row(context, m, selection.contains(m.id));
                          },
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (!single) ...[
                    Btn(
                      'Select shown',
                      onPressed: list.isEmpty
                          ? null
                          : () => _set([
                              ...selection,
                              for (final m in list)
                                if (!selection.contains(m.id)) m.id,
                            ]),
                    ),
                    const SizedBox(width: 8),
                    Btn(
                      'Unselect shown',
                      onPressed: list.isEmpty
                          ? null
                          : () {
                              final ids = {for (final m in list) m.id};
                              _set(selection.where((x) => !ids.contains(x)).toList());
                            },
                    ),
                  ],
                  const Spacer(),
                  if (widget.reload != null) ...[
                    if (refreshing)
                      const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    else
                      Tooltip(
                        message: "Ask the advisor's CLI again for its models",
                        child: Btn('Reload list', icon: LucideIcons.rotateCw, onPressed: _reload),
                      ),
                    const SizedBox(width: 8),
                  ],
                  Btn(single ? 'Cancel' : 'Done', primary: !single, onPressed: () => Navigator.pop(context)),
                ],
              ),
              if (!single)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Remember to Save changes in Settings.', style: T.caption.copyWith(color: t.text3)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, ModelOption? m, bool on) {
    final t = context.t;
    final IconData icon = widget.single
        ? (on ? LucideIcons.circleCheck : LucideIcons.circle)
        : (on ? LucideIcons.squareCheck : LucideIcons.square);
    return InkWell(
      onTap: () => _tap(m),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            Icon(icon, size: 14, color: on ? t.accent : t.text3),
            const SizedBox(width: 8),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      m?.id ?? 'Default',
                      style: m == null ? T.callout : T.mono.copyWith(fontSize: 12),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (m != null && m.name != m.id) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        m.name,
                        style: T.caption.copyWith(color: t.text3),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (m != null && m.efforts.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(m.efforts.join(' · '), style: T.caption2.copyWith(color: t.text3)),
            ],
          ],
        ),
      ),
    );
  }
}
