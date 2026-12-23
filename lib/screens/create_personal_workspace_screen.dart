import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/drive_service.dart';
import '../services/workspace_service.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';

List<Map<String, dynamic>> _convertAicteFoldersToList(List<AicteFolder> folders) {
  return folders.map((folder) {
    return {
      'name': folder.folderName,
      'subs': folder.subFolders,
    };
  }).toList();
}

class CreatePersonalWorkspaceScreen extends StatefulWidget {
  final AppUser user;
  const CreatePersonalWorkspaceScreen({super.key, required this.user});

  @override
  State<CreatePersonalWorkspaceScreen> createState() =>
      _CreatePersonalWorkspaceScreenState();
}

class _CreatePersonalWorkspaceScreenState
    extends State<CreatePersonalWorkspaceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _createWorkspace() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      // Create full personal folder structure in Drive
      final folderList = _convertAicteFoldersToList(personalStructure);
      final driveFolderId = await DriveService.createOrgStructure(
        orgName: _nameCtrl.text.trim(),
        folders: folderList,
        rootAppProperties: {'docsky_type': 'personal_workspace'},
      );

      // Create PersonalWorkspace object
      final workspace = PersonalWorkspace(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: _nameCtrl.text.trim(),
        driveFolderId: driveFolderId,
        createdAt: DateTime.now(),
      );

      // Save using WorkspaceService
      await WorkspaceService.addWorkspace(
        widget.user.email,
        workspace,
      );

      if (!mounted) return;

      // Navigate to HomeScreen while keeping workspace list in back stack
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => HomeScreen(
            user: widget.user.copyWith(
              workspaceName: workspace.name,
              rootFolderId: workspace.driveFolderId,
            ),
          ),
        ),
      );
    } catch (e) {
      setState(() => _loading = false);
      _showError(e.toString().replaceAll('Exception: ', ''));
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: AppColors.error,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgPageDark : AppColors.bgPage,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Create Personal Workspace',
            style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700)),
      ),
      body: _loading
          ? _buildLoading()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Workspace Name',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : AppColors.navy)),
                    const SizedBox(height: 6),
                    const Text(
                        'This will be the name of your root folder in Google Drive.',
                        style: TextStyle(fontSize: 13, color: AppColors.textMid)),
                    const SizedBox(height: 32),

                    // Workspace name field
                    const _SectionLabel(label: 'Workspace Name'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        hintText: 'e.g. My Certificates',
                        prefixIcon: Icon(Icons.folder_special_rounded,
                            color: AppColors.textLight, size: 20),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Enter workspace name' : null,
                    ),

                    const SizedBox(height: 32),

                    // Create button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _createWorkspace,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text('Create Workspace',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppColors.blue),
            SizedBox(height: 24),
            Text('Creating your workspace…',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textMid)),
            SizedBox(height: 12),
            Text('Please wait... this may take 2-3 minutes.\nDo not close the app while we create folders.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, color: AppColors.textLight)),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  SECTION LABEL
// ─────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: context.textPrimary,
      ),
    );
  }
}
