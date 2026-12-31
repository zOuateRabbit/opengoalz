import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/multiverse/multiverse.dart';
import 'package:opengoalz/pages/multiverse_page.dart';
import 'package:opengoalz/widgets/error_text_widget.dart';
import 'package:opengoalz/widgets/live_builder.dart';

Color getMultiverseSyncColor(Multiverse multiverse) {
  if (multiverse.error != null) {
    return Colors.red;
  }
  if (multiverse.dateDelete != null) {
    return Colors.amber;
  }
  if (multiverse.dateHandling.isBefore(DateTime.now())) {
    return Colors.orange;
  }
  return Colors.green;
}

Widget getMultiverseIconFromMultiverse(Multiverse multiverse) {
  Color syncColor = getMultiverseSyncColor(multiverse);
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (syncColor != Colors.green)
        Tooltip(
          message: 'Last run: ${formatDate(multiverse.lastRun)}',
          child: Icon(
            Icons.sync_problem,
            color: syncColor,
          ),
        ),
      getMultiverseSpeedRow(multiverse),
    ],
  );
}

Widget getMultiverseSpeedRow(Multiverse multiverse) {
  return Tooltip(
    message:
        'Multiverse Speed: ${getMultiverseSpeedDescription(multiverse.speed)}',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(iconMultiverseSpeed,
            color: getMultiverseSyncColor(multiverse), size: iconSizeMedium),
        formSpacer3,
        Text('x', style: TextStyle(fontSize: fontSizeMedium)),
        Text(
          multiverse.speed.toString(),
          style: TextStyle(
            fontSize: fontSizeMedium,
            fontWeight: FontWeight.bold,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    ),
  );
}

Widget getMultiverseIconFromId_Clickable(
    BuildContext context, int idMultiverse) {
  return LiveBuilder<Multiverse?>(
    id: idMultiverse,
    open: () => Multiverse.streamFromId(idMultiverse),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return SizedBox(
          width: 60,
          child: Row(
            children: [
              Icon(iconMultiverseSpeed),
              formSpacer6,
              Expanded(child: LinearProgressIndicator()),
            ],
          ),
        );
      } else if (snapshot.hasError) {
        return ErrorTextWidget(snapshot.error.toString());
      } else if (snapshot.hasData && snapshot.data != null) {
        return getMultiverseIconFromMultiverse_Clickable(
            context, snapshot.data!); // Display the multiverse widget
      } else {
        return ErrorTextWidget('No data available');
      }
    },
  );
}

Widget getMultiverseIconFromMultiverse_Clickable(
    BuildContext context, Multiverse multiverse) {
  return InkWell(
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => MultiversePage(idMultiverse: multiverse.id),
        ),
      );
    },
    child: getMultiverseIconFromMultiverse(multiverse),
  );
}

Widget getMultiverseListTileFromMultiverse(
    BuildContext context, Multiverse multiverse) {
  return ListTile(
    shape: shapePersoRoundedBorder(),
    leading: Icon(
      iconMultiverseSpeed,
      size: iconSizeMedium,
      color: Colors.green,
    ),
    title: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text('Multiverse: ${multiverse.name}',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: fontSizeMedium, fontWeight: FontWeight.bold)),
        ),
        getMultiverseIconFromMultiverse(multiverse),
      ],
    ),
    subtitle: Text(getMultiverseSpeedDescription(multiverse.speed),
        style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall)),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => MultiversePage(idMultiverse: multiverse.id),
        ),
      );
    },
  );
}

Widget getMultiverseListTileFromId(BuildContext context, int idMultiverse) {
  return LiveBuilder<Multiverse?>(
    id: idMultiverse,
    open: () => Multiverse.streamFromId(idMultiverse),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const LinearProgressIndicator();
      } else if (snapshot.hasError) {
        return ErrorTextWidget(snapshot.error.toString());
      } else if (snapshot.hasData && snapshot.data != null) {
        return getMultiverseListTileFromMultiverse(
            context, snapshot.data!); // Display the multiverse widget
      } else {
        return ErrorTextWidget('No data available');
      }
    },
  );
}

/// 2 rather than 2.0
String _formatRate(double rate) => rate == rate.roundToDouble()
    ? rate.toStringAsFixed(0)
    : rate.toStringAsFixed(1);

String getMultiverseSpeedDescription(int speed) {
  if (speed == 1) return '1 game per week';
  if (speed == 7) return '1 game per day';
  if (speed < 7) {
    return '$speed games per week';
  } else if (speed < 7 * 24) {
    return '${_formatRate(speed / 7)} games per day';
  } else {
    return '${_formatRate(speed / (7 * 24))} games per hour';
  }
}

Widget multiverseSpeedTile(Multiverse multiverse) {
  Color syncColor = getMultiverseSyncColor(multiverse);

  return ListTile(
    leading: Icon(iconMultiverseSpeed, color: syncColor, size: iconSizeMedium),
    title: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            multiverse.name,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: fontSizeMedium, fontWeight: FontWeight.bold),
          ),
        ),
        getMultiverseSpeedRow(multiverse),
      ],
    ),
    subtitle: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.speed, size: iconSizeSmall, color: Colors.green),
            formSpacer3,
            Text(getMultiverseSpeedDescription(multiverse.speed),
                style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall)),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              multiverse.dateDelete != null
                  ? Icons.delete_forever
                  : Icons.check_circle,
              color: syncColor,
              size: iconSizeSmall,
            ),
            formSpacer3,
            Text(
                multiverse.dateDelete != null
                    ? 'Deleting: ${formatDate(multiverse.dateDelete!)}'
                    : 'Active',
                style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall)),
          ],
        ),
      ],
    ),
    shape: shapePersoRoundedBorder(),
  );
}

Widget multiverseSeasonTile(Multiverse multiverse) {
  return ListTile(
    leading:
        Icon(Icons.calendar_today, size: iconSizeMedium, color: Colors.green),
    title: Text('Currently playing season ${multiverse.seasonNumber}',
        style: TextStyle(fontSize: fontSizeMedium)),
    subtitle: Text('Week ${multiverse.weekNumber} Day ${multiverse.dayNumber}',
        style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall)),
    shape: shapePersoRoundedBorder(),
  );
}

Widget multiverseDateRangeTile(Multiverse multiverse) {
  return ListTile(
    leading: Icon(Icons.date_range, size: iconSizeMedium, color: Colors.green),
    title: Text(
        'From ${formatDate(multiverse.dateSeasonStart)} to ${formatDate(multiverse.dateSeasonEnd)}',
        style: TextStyle(fontSize: fontSizeMedium)),
    subtitle: Text(
        multiverse.dateSeasonEnd.difference(DateTime.now()).inDays > 0
            ? 'Ends in ${multiverse.dateSeasonEnd.difference(DateTime.now()).inDays} days'
            : 'Ends in ${multiverse.dateSeasonEnd.difference(DateTime.now()).inHours} hours',
        style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall)),
    shape: shapePersoRoundedBorder(),
  );
}

Widget multiverseCashTile(Multiverse multiverse) {
  return ListTile(
    leading: Icon(iconMoney, size: iconSizeMedium, color: Colors.green),
    title: Text(persoFormatCurrency(multiverse.cashPrinted),
        style: TextStyle(fontSize: fontSizeMedium)),
    subtitle: Text('Amount of fixed money circulating in the multiverse',
        style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall)),
    shape: shapePersoRoundedBorder(),
  );
}
