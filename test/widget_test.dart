import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aicte_docvault/main.dart';
import 'package:aicte_docvault/models/models.dart';
import 'package:aicte_docvault/models/organisation.dart';
import 'package:aicte_docvault/services/org_service.dart';
import 'package:aicte_docvault/services/workspace_service.dart';

void main() {
  testWidgets('DocSky app renders login workspace options',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const DocSkyApp());
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('DocSky'), findsOneWidget);
    expect(find.text('Official'), findsOneWidget);
    expect(find.text('Personal'), findsOneWidget);
    expect(find.text('Join Organisation'), findsOneWidget);
    expect(find.text('Create Organisation'), findsOneWidget);
  });

  test('OrgService.generateOrgId sanitizes organisation names', () {
    expect(
      OrgService.generateOrgId('MIT Engineering College!'),
      'MIT_Engineering_College',
    );
  });

  test('Organisation model matches members and pending requests case-insensitively',
      () {
    final org = Organisation(
      orgId: 'DocSky_Org',
      orgName: 'DocSky Org',
      orgType: 'software',
      passwordHash: 'salt:hash',
      createdBy: 'Admin@Example.com',
      createdAt: DateTime(2026, 1, 1),
      driveFolderId: 'folder_123',
      members: [
        OrgMember(
          name: 'Admin',
          email: 'Admin@Example.com',
          role: 'admin',
          joinedAt: DateTime(2026, 1, 1),
        ),
      ],
      memberEmails: const ['admin@example.com'],
      pendingRequests: [
        OrgJoinRequest(
          name: 'Rahul',
          email: 'Rahul@Example.com',
          requestedAt: DateTime(2026, 1, 2),
        ),
      ],
      pendingEmails: const ['rahul@example.com'],
    );

    expect(org.memberByEmail('admin@example.com')?.isAdmin, isTrue);
    expect(org.memberByEmail('rahul@example.com'), isNull);
    expect(org.pendingRequestByEmail('RAHUL@example.com')?.name, 'Rahul');
    expect(getAicteStructureByOrgType('software').length, 8);
    expect(getAicteStructureByOrgType('hardware').length, 8);
    expect(getAicteStructureByOrgType('custom'), isEmpty);
  });

  test('WorkspaceService persists and removes JSON workspaces', () async {
    SharedPreferences.setMockInitialValues({});
    final ws = PersonalWorkspace(
      id: 'ws_1',
      name: 'Personal & Family = Docs',
      driveFolderId: 'drv_1',
      createdAt: DateTime(2026, 1, 1),
    );

    await WorkspaceService.addWorkspace('User@Example.com', ws);
    final loaded = await WorkspaceService.getWorkspaces('user@example.com');
    expect(loaded.length, 1);
    expect(loaded.first.name, 'Personal & Family = Docs');

    await WorkspaceService.removeWorkspace('user@example.com', 'ws_1');
    final afterDelete =
        await WorkspaceService.getWorkspaces('user@example.com');
    expect(afterDelete, isEmpty);
  });
}
