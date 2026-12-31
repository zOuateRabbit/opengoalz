import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Changes the database: a table, or a server function with 'FUNCTION'.
/// Shows the error or [messageSuccess], and returns whether it worked.
/// [onResult] receives what the server function returns
Future<bool> operationInDB(
  BuildContext context,
  String operationType,
  String tableName, {
  Map<String, Object?>? data,
  Map<String, Object>? matchCriteria,
  Map<String, List<dynamic>>? inFilterMatchCriteria,
  String? messageSuccess,
  void Function(dynamic result)? onResult,
}) async {
  // Taken now: the page or dialog can be closed before the answer
  final messenger = ScaffoldMessenger.of(context);

  /// Check if data is present for the INSERT and UPDATE operation
  if (['INSERT', 'UPDATE', 'FUNCTION'].contains(operationType.toUpperCase())) {
    if (data == null) {
      throw Exception(
          'Data is required for the $operationType operation in the operationInDB function');
    }
  }
  if (['UPDATE', 'DELETE'].contains(operationType.toUpperCase())) {
    if (inFilterMatchCriteria == null && matchCriteria == null) {
      throw Exception(
          'matchCriteria is required for the $operationType operation in the operationInDB function');
    }
  }
  try {
    switch (operationType.toUpperCase()) {
      case 'INSERT':
        await supabase.from(tableName).insert(data!);
        break;
      case 'UPDATE':
        if (inFilterMatchCriteria == null) {
          await supabase.from(tableName).update(data!).match(matchCriteria!);
        } else {
          await supabase.from(tableName).update(data!).inFilter(
              inFilterMatchCriteria.entries.first.key,
              inFilterMatchCriteria.entries.first.value);
        }
        break;
      case 'DELETE':
        if (inFilterMatchCriteria == null) {
          await supabase.from(tableName).delete().match(matchCriteria!);
        } else {
          await supabase.from(tableName).delete().inFilter(
              inFilterMatchCriteria.entries.first.key,
              inFilterMatchCriteria.entries.first.value);
        }
        break;
      case 'FUNCTION':
        final result = await supabase.rpc(tableName, params: data!);
        onResult?.call(result);
        break;
      default:
        throw Exception(
            'Invalid operation type in the operationInDB function: $operationType');
    }

    /// Show success message if provided
    if (messageSuccess != null) messenger.showSuccess(messageSuccess);
    return true;
  } on PostgrestException catch (error) {
    messenger.showError('PostgreSQL ERROR: ${error.message}',
        icon: Icon(iconPostgreSQLError));
  } catch (error) {
    messenger.showError('Unknown ERROR: $error');
  }
  return false;
}
