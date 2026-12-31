import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/club/class/club_data.dart';
import 'package:opengoalz/models/club/others/clubCashListTile.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/page_title.dart';
import 'package:opengoalz/widgets/graph_widget.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';

import '../models/club/class/club_widgets.dart';

class FinancesPage extends StatefulWidget {
  final Club club;
  const FinancesPage({super.key, required this.club});

  static Route<void> route(Club club) {
    return MaterialPageRoute(
      builder: (context) =>
          FinancesPage(club: club), // Corrected parameter name
    );
  }

  @override
  State<FinancesPage> createState() => _FinancesPageState();
}

class _FinancesPageState extends State<FinancesPage> {
  late Future<List<ClubData>> _weeks;
  bool _showCashCurve = true;
  bool _showRevenuesCurve = true;
  bool _showExpensesCurve = true;
  late int _selectedWeek;
  late int _selectedWeekMax;
  int? _revenuesSponsors;
  int? _revenuesTransfersDone;
  int? _expensesPlayers;
  int? _expensesStaff;
  int? _expensesTraining;
  int? _expensesScouts;
  int? _expensesTaxes;
  int? _expensesTransfersDone;
  int? _revenuesTotal;
  int? _expensesTotal;
  int? _weeklyTotal;
  List<ClubData> _clubDataHistory = [];

  @override
  void initState() {
    _weeks = ClubData.fetchWeeks(widget.club.id).then((data) {
      _clubDataHistory = [
        ...data,
        widget.club.clubData
      ]; // Prepend current club data

      _selectedWeekMax = _clubDataHistory.length - 1;
      return _clubDataHistory;
    });

    _selectedWeek = 0;

    super.initState();
  }

  void _showChartDialog(BuildContext context, String title, List<num> data) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        final chartData = ChartData(
          title: title,
          yValues: [data],
          typeXAxis: XAxisType.weekHistory,
        );

        return ChartDialogBox(chartData: chartData);
      },
    );
  }

  void _calculateValues(ClubData clubData) {
    // if (clubData == null) {
    //   _revenuesSponsors = null;
    //   _expensesSalaries = null;
    //   _expensesTraining = null;
    //   _expensesScouts = null;
    //   _expensesTaxes = null;
    //   _revenuesTransfersDone = null;
    //   _expensesTransfersDone = null;
    //   _revenuesTotal = null;
    //   _expensesTotal = null;
    //   _weeklyTotal = null;
    // }
    _revenuesSponsors = clubData.revenuesSponsors;
    _expensesPlayers = clubData.expensesPlayers;
    _expensesStaff = clubData.expensesStaff;
    _expensesTraining = _selectedWeek == 0
        ? clubData.expensesTrainingTarget
        : clubData.expensesTrainingApplied;
    _expensesScouts = _selectedWeek == 0
        ? clubData.expensesScoutsTarget
        : clubData.expensesScoutsApplied;
    _expensesTaxes = _selectedWeek == 0
        ? (clubData.cash * 0.05).floor()
        : clubData.expensesTax;
    _revenuesTransfersDone = clubData.revenuesTransfersDone;
    _expensesTransfersDone = clubData.expensesTransfersDone;
    _revenuesTotal = _revenuesSponsors! + _revenuesTransfersDone!;
    _expensesTotal = _expensesPlayers! +
        _expensesStaff! +
        _expensesTraining! +
        _expensesScouts! +
        _expensesTaxes! +
        _expensesTransfersDone!;
    _weeklyTotal = _revenuesTotal! - _expensesTotal!;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ClubData>>(
      future: _weeks,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return loadingCircularAndText('Loading club history...');
        } else if (snapshot.hasError) {
          return ErrorWithBackButton(errorMessage: snapshot.error.toString());
        } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return ErrorWithBackButton(errorMessage: 'No data available');
        } else {
          List<ClubData> clubDataHistory = snapshot.data!;

          /// Calculate the values to be displayed
          _calculateValues(clubDataHistory[_selectedWeekMax - _selectedWeek]);
          // Process and display the club data history as needed
          return Scaffold(
            appBar: AppBar(
              title: PageTitle('Finances',
                  about: getClubNameClickable(context, widget.club)),
              leading: goBackIconButton(context),
            ),
            body: MaxWidthContainer(
              child: DefaultTabController(
                length: 2, // The number of tabs
                child: Column(
                  children: [
                    TabBar(
                      tabs: [
                        buildTabWithIcon(icon: iconMoney, text: 'Weekly'),
                        buildTabWithIcon(icon: iconHistory, text: 'History'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _getFinances(widget.club, clubDataHistory),
                          _getFinancesHistory(widget.club, clubDataHistory),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
      },
    );
  }

  Widget _getFinances(Club club, List<ClubData> clubDataHistory) {
    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: Column(
        children: [
          /// Club cash
          getClubCashListTile(context, club),

          ListTile(
            title: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  _selectedWeek == 0
                      ? 'Current Week'
                      : _selectedWeek == 1
                          ? 'Last week'
                          : '$_selectedWeek weeks ago',
                  style: TextStyle(fontSize: fontSizeMedium),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Previous 7 weeks',
                      icon: Icon(Icons.keyboard_double_arrow_left),
                      onPressed: _selectedWeek == _selectedWeekMax
                          ? null
                          : () {
                              setState(() {
                                _selectedWeek =
                                    min(_selectedWeekMax, _selectedWeek + 7);
                                _calculateValues(clubDataHistory[
                                    _selectedWeekMax - _selectedWeek]);
                              });
                            },
                    ),
                    IconButton(
                      tooltip: 'Previous week',
                      icon: Icon(Icons.keyboard_arrow_left),
                      onPressed: _selectedWeek == _selectedWeekMax
                          ? null
                          : () {
                              setState(() {
                                _selectedWeek =
                                    min(_selectedWeekMax, _selectedWeek + 1);
                                _calculateValues(clubDataHistory[
                                    _selectedWeekMax - _selectedWeek]);
                              });
                            },
                    ),
                    IconButton(
                      tooltip: 'Next week',
                      icon: Icon(Icons.keyboard_arrow_right),
                      onPressed: _selectedWeek == 0
                          ? null
                          : () {
                              setState(() {
                                _selectedWeek = max(0, _selectedWeek - 1);
                                _calculateValues(clubDataHistory[
                                    _selectedWeekMax - _selectedWeek]);
                              });
                            },
                    ),
                    IconButton(
                      tooltip: 'Next 7 weeks',
                      icon: Icon(Icons.keyboard_double_arrow_right),
                      onPressed: _selectedWeek == 0
                          ? null
                          : () {
                              setState(() {
                                _selectedWeek = max(0, _selectedWeek - 7);
                                _calculateValues(clubDataHistory[
                                    _selectedWeekMax - _selectedWeek]);
                              });
                            },
                    ),
                  ],
                ),
              ],
            ),
            leading: Icon(Icons.more_time,
                color: Colors.green, size: iconSizeMedium),
            shape: shapePersoRoundedBorder(),
          ),

          /// Revenues and expenses, next to each other when there is room
          LayoutBuilder(builder: (context, constraints) {
            final revenues = _section('Revenues', Icons.trending_up, [
              _line(
                  'Sponsors',
                  'Last season: ${persoFormatCurrency(club.revenuesSponsorsLastSeason)}',
                  _revenuesSponsors,
                  clubDataHistory.map((e) => e.revenuesSponsors).toList(),
                  Colors.green),
              _line(
                  'Transfers',
                  'Players sold',
                  _revenuesTransfersDone,
                  clubDataHistory.map((e) => e.revenuesTransfersDone).toList(),
                  Colors.green),
              if (_selectedWeek == 0)
                _line(
                    'Transfers (expected)',
                    'Players being sold',
                    club.revenuesTransfersExpected,
                    clubDataHistory
                        .map((e) => e.revenuesTransfersDone)
                        .toList(),
                    Colors.green),
              _line(
                  'Total',
                  'Revenues of the week',
                  _revenuesTotal,
                  clubDataHistory.map((e) => e.revenuesTotal).toList(),
                  Colors.green,
                  isTotal: true),
            ]);
            final expenses = _section('Expenses', Icons.trending_down, [
              _line(
                  'Salaries',
                  'Salaries of the players',
                  _expensesPlayers,
                  clubDataHistory.map((e) => e.expensesPlayers).toList(),
                  Colors.red),
              _line(
                  'Staff',
                  'Salaries of the staff',
                  _expensesStaff,
                  clubDataHistory.map((e) => e.expensesStaff).toList(),
                  Colors.red),
              _line(
                  'Training',
                  'Training of the players',
                  _expensesTraining,
                  clubDataHistory
                      .map((e) => e.expensesTrainingApplied)
                      .toList(),
                  Colors.red),
              _line(
                  'Scouts',
                  'Scouting network',
                  _expensesScouts,
                  clubDataHistory.map((e) => e.expensesScoutsApplied).toList(),
                  Colors.red),
              _line(
                  'Taxes',
                  '5% of the cash of the club',
                  _expensesTaxes,
                  clubDataHistory.map((e) => e.expensesTax).toList(),
                  Colors.red),
              _line(
                  'Transfers',
                  'Players bought',
                  _expensesTransfersDone,
                  clubDataHistory.map((e) => e.expensesTransfersDone).toList(),
                  Colors.red),
              if (_selectedWeek == 0)
                _line(
                    'Transfers (expected)',
                    'Players being bought',
                    club.expensesTransfersExpected,
                    clubDataHistory
                        .map((e) => e.expensesTransfersDone)
                        .toList(),
                    Colors.red),
              _line(
                  'Total',
                  'Expenses of the week',
                  _expensesTotal,
                  clubDataHistory.map((e) => e.expensesTotal).toList(),
                  Colors.red,
                  isTotal: true),
            ]);
            if (constraints.maxWidth < 500) {
              return Column(children: [revenues, expenses]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: revenues),
                Expanded(child: expenses),
              ],
            );
          }),
          _section('Result', Icons.balance, [
            _line(
                'Revenues - Expenses',
                'Difference between revenues and expenses',
                _weeklyTotal,
                clubDataHistory
                    .map((e) => e.revenuesTotal - e.expensesTotal)
                    .toList(),
                (_weeklyTotal ?? 0) < 0 ? Colors.red : Colors.green,
                isTotal: true),
          ]),
        ],
      ),
    );
  }

  Widget _section(String title, IconData icon, List<Widget> lines) {
    return Card(
      margin: const EdgeInsets.all(4),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: persoRowWithIcon(icon, title, color: Colors.green),
          ),
          ...lines,
        ],
      ),
    );
  }

  Widget _line(String title, String description, int? value, List<int> history,
      Color color,
      {bool isTotal = false}) {
    return Tooltip(
      message: description,
      child: ListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        title: Text(title,
            style: TextStyle(
                fontSize: fontSizeSmall,
                fontWeight: isTotal ? FontWeight.bold : null)),
        trailing: Text(
          value == null ? '?' : persoFormatCurrency(value),
          style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
              fontSize: isTotal ? fontSizeMedium : fontSizeSmall),
        ),
        onTap: () => _showChartDialog(context, title, history),
      ),
    );
  }

  Widget _getFinancesHistory(Club club, List<ClubData> clubDataHistory) {
    List<FlSpot> cashData = [];
    List<FlSpot> revenuesData = [];
    List<FlSpot> expensesData = [];
    List<double> allValues = [];

    for (var i = 0; i < clubDataHistory.length; i++) {
      final clubData = clubDataHistory[i];
      final xValue = i.toDouble();

      if (_showCashCurve) {
        final yValue = clubData.cash.toDouble();
        cashData.add(FlSpot(xValue, yValue));
        allValues.add(yValue);
      }

      if (_showRevenuesCurve) {
        final yValue = clubData.revenuesTotal.toDouble();
        revenuesData.add(FlSpot(xValue, yValue));
        allValues.add(yValue);
      }

      if (_showExpensesCurve) {
        final yValue = clubData.expensesTotal.toDouble();
        expensesData.add(FlSpot(xValue, yValue));
        allValues.add(yValue);
      }
    }

    double minY = allValues.isNotEmpty ? allValues.reduce(min) : 0;
    minY = min(0, (minY / 1000).floorToDouble() * 1000);

    double maxY = allValues.isNotEmpty ? allValues.reduce(max) : 0;
    maxY = (maxY / 1000).ceilToDouble() * 1000;

    List<LineChartBarData> lineBarsData = [];
    if (_showCashCurve) {
      lineBarsData.add(LineChartBarData(
        spots: cashData,
        color: Colors.blue,
        aboveBarData: BarAreaData(
          show: true,
          color: Colors.red
              .withValues(alpha: 0.3), // Background color for positive cash
          cutOffY: 0,
          applyCutOffY: true,
        ),
      ));
    }
    if (_showRevenuesCurve) {
      lineBarsData.add(LineChartBarData(
        spots: revenuesData,
        color: Colors.green,
      ));
    }
    if (_showExpensesCurve) {
      lineBarsData.add(LineChartBarData(
        spots: expensesData,
        color: Colors.red,
      ));
    }

    return Column(
      children: [
        /// Curves to show
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 6,
            children: [
              _curveChip('Cash', Colors.blue, _showCashCurve,
                  (value) => _showCashCurve = value),
              _curveChip('Revenues', Colors.green, _showRevenuesCurve,
                  (value) => _showRevenuesCurve = value),
              _curveChip('Expenses', Colors.red, _showExpensesCurve,
                  (value) => _showExpensesCurve = value),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 16, 12),
            child: LineChart(
              LineChartData(
                minY: minY,
                maxY: maxY > minY ? maxY : minY + 1000,
                lineBarsData: lineBarsData,
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(drawVerticalLine: false),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipColor: (_) => Colors.blueGrey.shade900,
                    getTooltipItems: (spots) => [
                      for (final spot in spots)
                        LineTooltipItem(
                          persoFormatCurrency(spot.y.round()),
                          TextStyle(
                              color: spot.bar.color,
                              fontWeight: FontWeight.bold),
                        ),
                    ],
                  ),
                ),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                        y: 0, color: Colors.blueGrey, strokeWidth: 1),
                  ],
                ),
                titlesData: FlTitlesData(
                  leftTitles: chartLeftTitles(),
                  rightTitles: const AxisTitles(),
                  topTitles: const AxisTitles(),
                  bottomTitles: AxisTitles(
                    axisNameWidget: Text('Weeks',
                        style: styleItalicBlueGrey.copyWith(
                            fontSize: fontSizeSmall)),
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        if (value != value.roundToDouble()) {
                          return const SizedBox.shrink();
                        }
                        final int weeksAgo =
                            clubDataHistory.length - 1 - value.round();
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            weeksAgo == 0 ? 'now' : '-$weeksAgo',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.blueGrey),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _curveChip(String name, Color color, bool isShown,
      void Function(bool value) onChanged) {
    return FilterChip(
      avatar: isShown ? null : Icon(Icons.circle, size: 14, color: color),
      checkmarkColor: color,
      label: Text(name, style: TextStyle(fontSize: fontSizeSmall)),
      selected: isShown,
      onSelected: (value) => setState(() => onChanged(value)),
    );
  }
}
