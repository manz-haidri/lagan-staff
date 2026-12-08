import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lagan_staff/core/localization/app_strings.dart';
import 'package:lagan_staff/features/auth/models/user_profile.dart';
import 'package:lagan_staff/features/jobs/data/job_repository.dart';
import 'package:lagan_staff/features/jobs/models/category_model.dart';
import 'package:lagan_staff/features/jobs/models/job_filter_model.dart';
import 'package:lagan_staff/features/jobs/models/job_model.dart';
import 'package:lagan_staff/features/jobs/models/job_status.dart';
import 'package:lagan_staff/features/jobs/screens/owner_jobs/owner_job_detail_screen.dart';
import 'package:lagan_staff/features/jobs/widgets/job_applicants_pill.dart';
import 'package:lagan_staff/features/notifications/notification_route.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOwnerJobRepository implements JobRepository {
  List<JobApplicant> currentApplicants = [
    (
      id: 'worker-1',
      name: 'Manzar',
      bookingStatus: null,
      phone: '+91 917052417101',
      locality: 'Jangipur',
    ),
  ];

  String? confirmedJobId;
  String? confirmedWorkerId;

  JobModel _job() {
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
      title: 'Need Waiters',
      reportingAddress: 'Lanka, Mishra Bazar',
      locality: 'Ghazipur',
      shiftDate: shiftDate,
      startTime: '19:00:00',
      endTime: '23:30:00',
      workersNeeded: 8,
      wageAmount: 800,
      status: JobStatus.published,
      foodProvided: true,
      foodDetails: 'रात का भोजन प्रदान किया जाएगा (Dinner provided)',
      skills: const [
        SkillModel(
          id: 's1',
          categoryId: 'cat-1',
          name: 'Water & Drinks Serving (पानी व पेय सेवा)',
        ),
      ],
    );
  }

  @override
  Future<JobModel> getJobDetail(String jobId) async => _job();

  @override
  Future<List<JobApplicant>> applicants(String id) async => currentApplicants;

  @override
  Future<void> confirmApplicant(String jobId, String workerId) async {
    confirmedJobId = jobId;
    confirmedWorkerId = workerId;
    currentApplicants = [
      (
        id: 'worker-1',
        name: 'Manzar',
        bookingStatus: 'confirmed',
        phone: '+91 917052417101',
        locality: 'Jangipur',
      ),
    ];
  }

  @override
  Future<void> applyForJob(String id) async {}

  @override
  Future<bool> hasApplied(String id) async => false;

  @override
  Future<void> cancelJob(String jobId, {String? reason}) async {}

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

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('notificationRoute routes owner application notifications to job details', () {
    expect(
      notificationRoute('application', 'job-1', AppUserRole.owner),
      '/jobs/detail/job-1',
    );
  });

  test('AppStrings.localizeBilingual splits Hindi and English cleanly per language', () {
    final en = AppStrings(AppLanguage.english);
    final hi = AppStrings(AppLanguage.hindi);

    expect(
      en.localizeBilingual('Water & Drinks Serving (पानी व पेय सेवा)'),
      'Water & Drinks Serving',
    );
    expect(
      hi.localizeBilingual('Water & Drinks Serving (पानी व पेय सेवा)'),
      'पानी व पेय सेवा',
    );
    expect(
      en.localizeBilingual('रात का भोजन प्रदान किया जाएगा (Dinner provided)'),
      'Dinner provided',
    );
    expect(
      hi.localizeBilingual('रात का भोजन प्रदान किया जाएगा (Dinner provided)'),
      'रात का भोजन प्रदान किया जाएगा',
    );
  });

  testWidgets('JobApplicantsPill and OwnerJobDetailScreen display and confirm applicants',
      (WidgetTester tester) async {
    final repo = _FakeOwnerJobRepository();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Column(
            children: [
              const JobApplicantsPill(jobId: 'job-1'),
              Expanded(
                child: OwnerJobDetailScreen(
                  jobId: 'job-1',
                  initialJob: repo._job(),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          jobRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 Interested'), findsOneWidget);
    expect(find.text('Interested Workers (1)'), findsOneWidget);
    expect(find.text('Manzar'), findsOneWidget);
    expect(find.text('Jangipur • +91 917052417101'), findsOneWidget);
    expect(find.text('Confirm'), findsOneWidget);
    expect(find.text('Job is Live'), findsOneWidget);
    expect(find.text('Water & Drinks Serving'), findsOneWidget);
    expect(find.text('Yes (Dinner provided)'), findsOneWidget);
    expect(find.text('View Attendance Roster'), findsOneWidget);
    expect(find.text('Update Details'), findsOneWidget);
    expect(find.text('Cancel Job'), findsOneWidget);
    expect(find.textContaining('कार्य लाइव है'), findsNothing);

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(repo.confirmedJobId, 'job-1');
    expect(repo.confirmedWorkerId, 'worker-1');
    expect(find.text('1 Applied'), findsOneWidget);
    expect(find.text('confirmed'), findsOneWidget);
  });
}
