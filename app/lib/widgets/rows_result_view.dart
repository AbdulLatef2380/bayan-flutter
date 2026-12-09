import 'package:flutter/material.dart';

String formatToolCell(dynamic cell) {
  if (cell is String) return cell;
  if (cell is List && cell.isNotEmpty) {
    if (cell.first is List) {
      return cell.map(formatToolCell).join(', ');
    }
    var fmt = cell.first.toString();
    if (!fmt.contains('{}') && cell.length == 1) return fmt;
    for (var i = 1; i < cell.length; i++) {
      fmt = fmt.replaceFirst('{}', cell[i].toString());
    }
    return fmt;
  }
  return cell?.toString() ?? '';
}

class RowsResultView extends StatelessWidget {
  final List<List<dynamic>> rows;

  const RowsResultView({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final widgets = <Widget>[];
    List<String>? tableHeaders;
    final tableRows = <List<String>>[];

    void flushTable() {
      if (tableHeaders == null) return;
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 36,
              dataRowMinHeight: 34,
              dataRowMaxHeight: 40,
              columns: tableHeaders!
                  .map((h) => DataColumn(label: Text(h, style: const TextStyle(fontWeight: FontWeight.bold))))
                  .toList(),
              rows: tableRows
                  .map(
                    (r) => DataRow(
                      cells: r
                          .map(
                            (c) => DataCell(
                              Text(
                                c,
                                style: const TextStyle(
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
      );
      tableHeaders = null;
      tableRows.clear();
    }

    for (final row in rows) {
      if (row.isEmpty) continue;
      if (row[0] == 'TABLE_HEADER') {
        flushTable();
        tableHeaders = (row[1] as List).map((e) => e.toString()).toList();
        continue;
      }
      if (row[0] == 'TABLE_ROW') {
        tableRows.add((row[1] as List).map((e) => e.toString()).toList());
        continue;
      }
      flushTable();

      final label = formatToolCell(row[0]);
      final value = row.length > 1 ? formatToolCell(row[1]) : '';
      final isMain = row.length > 2 && row[2] == true;
      final isSection = value.isEmpty;

      if (isSection) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Text(
              label,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      } else {
        widgets.add(
          Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isMain
                  ? theme.colorScheme.primary.withOpacity(0.12)
                  : theme.colorScheme.surface.withOpacity(0.6),
              borderRadius: BorderRadius.circular(10),
              border: isMain
                  ? Border.all(color: theme.colorScheme.primary.withOpacity(0.4))
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: isMain ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: isMain ? FontWeight.w700 : FontWeight.w600,
                    color: isMain ? theme.colorScheme.primary : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        );
      }
    }
    flushTable();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widgets,
    );
  }
}
