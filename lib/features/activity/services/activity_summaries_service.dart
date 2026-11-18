import 'package:strivara/core/config/api_endpoints.dart';
import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/services/api_client.dart';
import 'package:strivara/features/activity/models/activity_week_summary.dart';

/// Fetches activity period summaries from the server (JWT session).
class ActivitySummariesService {
  ActivitySummariesService({
    required ApiClient apiClient,
    ApiEndpoints endpoints = ApiEndpoints.defaults,
  }) : _apiClient = apiClient,
       _endpoints = endpoints;

  final ApiClient _apiClient;
  final ApiEndpoints _endpoints;

  /// Current-week summary for all activity types (no `type` filter).
  Future<ActivityWeekSummary> fetchWeekSummary({
    required DateTime anchorDate,
  }) async {
    final local = DateTime(anchorDate.year, anchorDate.month, anchorDate.day);
    final date =
        '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
    final endpoint =
        '${_endpoints.activitySummariesEndpoint}?period=week&date=$date';
    final json = await _apiClient.getJsonObject(
      endpoint,
      failureCode: AppErrorCode.activitySummaryFailed,
    );
    return ActivityWeekSummary.fromJson(json);
  }
}
