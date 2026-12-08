import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lagan_staff/features/jobs/data/job_repository.dart';
import 'package:lagan_staff/features/jobs/models/category_model.dart';
import 'package:lagan_staff/features/jobs/models/job_filter_model.dart';
import 'package:lagan_staff/features/jobs/models/job_model.dart';
import 'package:lagan_staff/features/jobs/models/job_status.dart';
import 'package:lagan_staff/features/jobs/screens/worker_jobs/worker_job_detail_screen.dart';
import 'package:lagan_staff/features/worker/models/published_job.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeJobRepository implements JobRepository {
  Completer<JobModel> detailCompleter = Completer<JobModel>();
  Completer<bool> appliedCompleter = Completer<bool>();

  @override
  Future<JobModel> getJobDetail(String jobId) => detailCompleter.future;

  @override
  Future<bool> hasApplied(String id) => appliedCompleter.future;

  @override
  Future<void> applyForJob(String id) async {}

  @override
  Future<List<JobApplicant>> applicants(String id) async => const [];

  @override
  Future<void> cancelJob(String jobId, {String? reason}) async {}

  @override
  Future<void> confirmApplicant(String jobId, String workerId) async {}

  @override
  Future<List<CategoryModel>> fetchCategories() async => const [];

  @override
  Future<List<SkillModel>> fetchSkills({String? categoryId}) async => const [];

  @override
  Future<List<JobModel>> getAvailableJobsForWorker({
    JobFilterModel filter = JobFilterModel.empty,
    int limit = 20,
    int offset = 0,
  }) async =>
      const [];

  @override
  Future<List<JobModel>> getOwnerJobs({
    required String businessId,
    String? statusFilter,
    String? searchQuery,
    int limit = 40,
    int offset = 0,
  }) async =>
      const [];

  @override
  Future<Map<String, dynamic>> saveJobDraft({
    String? jobId,
    required String businessId,
    required String categoryId,
    required String title,
    String? description,
    String? venueName,
    required String reportingAddress,
    required String locality,
    String city = 'Ghazipur',
    String pincode = '233001',
    double? latitude,
    double? longitude,
    required String shiftDate,
    required String startTime,
    required String endTime,
    bool isOvernight = false,
    required int workersNeeded,
    required double wageAmount,
    String? paymentInstructions,
    bool foodProvided = false,
    String? foodDetails,
    bool transportProvided = false,
    String? transportDetails,
    String? specialInstructions,
    List<String> skillIds = const [],
  }) async =>
      const {};

  @override
  Future<Map<String, dynamic>> submitJob({
    String? jobId,
    required String businessId,
    required String categoryId,
    required String title,
    String? description,
    String? venueName,
    required String reportingAddress,
    required String locality,
    String city = 'Ghazipur',
    String pincode = '233001',
    double? latitude,
    double? longitude,
    required String shiftDate,
    required String startTime,
    required String endTime,
    bool isOvernight = false,
    required int workersNeeded,
    required double wageAmount,
    String? paymentInstructions,
    bool foodProvided = false,
    String? foodDetails,
    bool transportProvided = false,
    String? transportDetails,
    String? specialInstructions,
    List<String> skillIds = const [],
  }) async =>
      const {};

  @override
  Future<Map<String, dynamic>> updatePublishedJob({
    required String jobId,
    String? description,
    String? venueName,
    String? reportingAddress,
    String? locality,
    String? paymentInstructions,
    bool? foodProvided,
    String? foodDetails,
    bool? transportProvided,
    String? transportDetails,
    String? specialInstructions,
  }) async =>
      const {};
}

JobModel _sampleJob() {
  final tomorrow = DateTime.now().add(const Duration(days: 1));
  final shiftDate =
      '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';

  return JobModel(
    id: 'job-1',
    businessId: 'biz-1',
    businessName: 'Szene Agency',
    businessLocality: 'Jangipur',
    categoryId: 'cat-1',
    categoryName: 'Waiters',
    title: 'Marriage Hall waiter',
    reportingAddress: 'Lanka, Mishra Bazar',
    locality: 'Ghazipur',
    shiftDate: shiftDate,
    startTime: '18:00:00',
    endTime: '23:30:00',
    workersNeeded: 10,
    wageAmount: 700,
    status: JobStatus.published,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('JobModel and PublishedJob parse nested job_skills payload', () {
    final json = <String, dynamic>{
      'id': 'job-1',
      'business_id': 'biz-1',
      'category_id': 'cat-1',
      'businesses': {'name': 'Szene Agency', 'locality': 'Jangipur'},
      'categories': {'name': 'Waiters'},
      'title': 'Marriage Hall waiter',
      'reporting_address': 'Lanka, Mishra Bazar',
      'locality': 'Ghazipur',
      'shift_date': '2026-12-04',
      'start_time': '18:00:00',
      'end_time': '23:30:00',
      'workers_needed': 10,
      'wage_amount': 700,
      'status': 'published',
      'job_skills': [
        {
          'skills': {'id': 's1', 'category_id': 'cat-1', 'name': 'Table Service'}
        },
        {
          'skills': {'id': 's2', 'category_id': 'cat-1', 'name': 'Water Serving'}
        },
      ],
    };

    final model = JobModel.fromJson(json);
    expect(model.skills.map((s) => s.name), ['Table Service', 'Water Serving']);

    final published = PublishedJob.fromJson(json).toJobModel();
    expect(published.title, 'Marriage Hall waiter');
    expect(published.skills.length, 2);
  });

  testWidgets('WorkerJobDetailScreen renders initialJob immediately and keeps bottom bar bounded',
      (WidgetTester tester) async {
    final repo = _FakeJobRepository();
    final initialJob = _sampleJob();

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => WorkerJobDetailScreen(
            jobId: initialJob.id,
            initialJob: initialJob,
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          jobRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp.router(
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();

    // Body renders immediately without blocking full-screen loader.
    expect(find.text('Marriage Hall waiter'), findsOneWidget);
    expect(find.text('Szene Agency'), findsOneWidget);
    expect(find.text('₹700'), findsOneWidget);

    // Regression check: loading spinner in bottomNavigationBar must not expand over the body.
    final wageTop = tester.getTopLeft(find.text('₹700')).dy;
    final titleBottom = tester.getBottomLeft(find.text('Marriage Hall waiter')).dy;
    expect(wageTop, greaterThan(titleBottom));

    // Resolve application check and verify Apply Now button appears.
    repo.appliedCompleter.complete(false);
    repo.detailCompleter.complete(initialJob);
    await tester.pump();
    await tester.pump();

    expect(find.text('Apply Now'), findsOneWidget);
  });
}
