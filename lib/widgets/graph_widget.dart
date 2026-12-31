import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:opengoalz/constants.dart';

enum XAxisType { weekHistory, gameMinute }

class ChartData {
  final String title;

  /// One list for each curve
  final List<List<num>> yValues;

  /// Names of the curves, shown when there are several
  final List<String>? labels;
  final XAxisType? typeXAxis;

  /// Limits of the vertical axis, chosen from the values when null
  final double? minY;
  final double? maxY;

  ChartData({
    required this.title,
    required this.yValues,
    this.labels,
    this.typeXAxis,
    this.minY,
    this.maxY,
  });
}

const chartColors = [Colors.green, Colors.red, Colors.blue];

/// 1.3M rather than 1300000, to fit next to a chart
String formatChartValue(num value) => value.abs() < 1000
    ? (value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1))
    : NumberFormat.compact(locale: 'en_US').format(value);

/// Numbers on the left of a chart. The first and last ones can be anywhere:
/// they are hidden when they are not a round step, not to cover the others
AxisTitles chartLeftTitles({String Function(double value)? format}) {
  return AxisTitles(
    sideTitles: SideTitles(
      showTitles: true,
      reservedSize: 48,
      minIncluded: false,
      maxIncluded: false,
      getTitlesWidget: (value, meta) => SideTitleWidget(
        meta: meta,
        child: Text(
          format?.call(value) ?? formatChartValue(value),
          style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
        ),
      ),
    ),
  );
}

/// Name and colour of the curves of a chart
class ChartLegend extends StatelessWidget {
  final Map<String, Color> curves;

  const ChartLegend(this.curves, {super.key});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      children: [
        for (final MapEntry(key: name, value: color) in curves.entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.circle, size: 12, color: color),
              formSpacer3,
              Text(name, style: TextStyle(fontSize: fontSizeSmall)),
            ],
          ),
      ],
    );
  }
}

class ChartDialogBox extends StatelessWidget {
  final ChartData chartData;

  const ChartDialogBox({super.key, required this.chartData});

  @override
  Widget build(BuildContext context) {
    final bool isEmpty = chartData.yValues.isEmpty ||
        chartData.yValues.any((list) => list.isEmpty);
    final Size screen = MediaQuery.sizeOf(context);
    final List<String>? labels = chartData.labels;

    return AlertDialog(
      title: Text(chartData.title,
          textAlign: TextAlign.center,
          style:
              TextStyle(fontSize: fontSizeLarge, fontWeight: FontWeight.bold)),
      insetPadding: const EdgeInsets.all(16),
      contentPadding: const EdgeInsets.fromLTRB(12, 16, 20, 0),
      content: SizedBox(
        width: min(screen.width, maxWidth * 1.4),
        height: isEmpty ? null : min(screen.height * 0.6, 420),
        child: isEmpty
            ? Text('Nothing to show yet',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: fontSizeMedium))
            : Column(
                children: [
                  if (labels != null && labels.length > 1) ...[
                    ChartLegend({
                      for (final (index, label) in labels.indexed)
                        label: chartColors[index % chartColors.length]
                    }),
                    formSpacer12,
                  ],
                  Expanded(child: _buildChart()),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Close', style: TextStyle(fontSize: fontSizeMedium)),
        ),
      ],
    );
  }

  Widget _buildChart() {
    final int length = chartData.yValues.map((list) => list.length).reduce(max);
    final double lowest =
        chartData.yValues.expand((list) => list).reduce(min).toDouble();
    // A step that leaves room for the texts under the chart
    final double step = length <= 8
        ? 1
        : chartData.typeXAxis == XAxisType.gameMinute
            ? 15
            : (length / 6 / 7).ceil() * 7;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: max(1, length - 1).toDouble(),
        // From 0, or lower for the values under 0 (a club in debt)
        minY: chartData.minY ?? min(0, lowest),
        maxY: chartData.maxY,
        lineBarsData: [
          for (final (index, values) in chartData.yValues.indexed)
            LineChartBarData(
              spots: [
                for (final (x, y) in values.indexed)
                  FlSpot(x.toDouble(), y.toDouble())
              ],
              dotData: FlDotData(show: length <= 30),
              color: chartColors[index % chartColors.length],
              barWidth: 3,
            ),
        ],
        borderData: FlBorderData(show: false),
        gridData: const FlGridData(drawVerticalLine: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => Colors.blueGrey.shade900,
            getTooltipItems: (spots) => [
              for (final (index, spot) in spots.indexed)
                LineTooltipItem(
                  '${index == 0 ? '${_describeX(spot.x, length)}\n' : ''}'
                  '${formatChartValue(spot.y)}',
                  TextStyle(
                    color: spot.bar.color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        ),
        titlesData: FlTitlesData(
          leftTitles: chartLeftTitles(),
          rightTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: 1,
              getTitlesWidget: (value, meta) {
                if (value != value.roundToDouble() || value > length - 1) {
                  return const SizedBox.shrink();
                }
                final bool isHistory =
                    chartData.typeXAxis == XAxisType.weekHistory;
                final double distance = isHistory ? length - 1 - value : value;
                if (distance % step != 0) return const SizedBox.shrink();
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    !isHistory
                        ? value.toStringAsFixed(0)
                        : distance == 0
                            ? 'now'
                            : '-${distance.toStringAsFixed(0)}w',
                    style:
                        const TextStyle(fontSize: 12, color: Colors.blueGrey),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  String _describeX(double x, int length) {
    if (chartData.typeXAxis == XAxisType.gameMinute) return "${x.round()}'";
    final int weeks = length - 1 - x.round();
    return weeks == 0 ? 'Now' : '$weeks week${weeks == 1 ? '' : 's'} ago';
  }
}
