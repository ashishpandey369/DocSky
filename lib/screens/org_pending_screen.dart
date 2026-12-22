import 'package:flutter/material.dart';
import '../models/organisation.dart';
import '../services/drive_service.dart';
import '../services/org_service.dart';
import '../theme/app_theme.dart';
import 'org_home_screen.dart';

class OrgPendingScreen extends StatefulWidget {
  final String orgId;
  final String orgName;
  final String orgType;
  final String memberEmail;
  final String memberName;

  const OrgPendingScreen({
    super.key,
    required this.orgId,
    required this.orgName,
    required this.orgType,
    required this.memberEmail,
    required this.memberName,
  });

  @override
  State<OrgPendingScreen> createState() => _OrgPendingScreenState();
}

class _OrgPendingScreenState extends State<OrgPendingScreen> {
  bool _navigating = false;
  bool _cancelling = false;

  Future<void> _enterApprovedOrg(Organisation org, OrgMember member) async {
    if (_navigating) return;
    _navigating = true;
    try {
      await DriveService.init(email: widget.memberEmail);
      await OrgService.saveOrgSession(
        orgId: org.orgId,
        orgName: org.orgName,
        orgType: org.orgType,
        memberEmail: widget.memberEmail,
        memberName: member.name,
        memberRole: member.role,
        driveFolderId: org.driveFolderId,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OrgHomeScreen(
            orgId: org.orgId,
            orgName: org.orgName,
            orgType: org.orgType,
            memberEmail: widget.memberEmail,
            memberName: member.name,
            memberRole: member.role,
            driveFolderId: org.driveFolderId,
          ),
        ),
      );
    } catch (e) {
      _navigating = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Approved, but Drive init failed: $e'),
          backgroundColor: AppColors.error,
        ));
      }
    }
  }

  Future<void> _cancelRequest() async {
    setState(() => _cancelling = true);
    try {
      await OrgService.removeJoinRequest(
        orgId: widget.orgId,
        email: widget.memberEmail,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _cancelling = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to cancel request: $e'),
          backgroundColor: AppColors.error,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.bgPageDark : AppColors.bgPage,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        leading: const BackButton(color: Colors.white),
        title: const Text(
          'Approval Pending',
          style: TextStyle(
              color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: StreamBuilder<Organisation?>(
        stream: OrgService.orgStream(widget.orgId),
        builder: (context, snapshot) {
          final org = snapshot.data;
          if (org != null) {
            final approvedMember = org.memberByEmail(widget.memberEmail);
            if (approvedMember != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _enterApprovedOrg(org, approvedMember);
              });
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: AppColors.success),
                    SizedBox(height: 16),
                    Text('Request approved! Opening organisation…',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              );
            }

            final stillPending = org.pendingRequestByEmail(widget.memberEmail);
            if (stillPending == null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.block_rounded,
                          size: 64, color: AppColors.error),
                      const SizedBox(height: 16),
                      Text(
                        'Request Not Approved',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your request to join "${widget.orgName}" was declined or cancelled.',
                        textAlign: TextAlign.center,
                        style:
                            TextStyle(fontSize: 13, color: context.textSecond),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Go Back'),
                      ),
                    ],
                  ),
                ),
              );
            }
          }

          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: context.divider),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.hourglass_top_rounded,
                        color: AppColors.warning,
                        size: 40,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Waiting for Admin Approval',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: context.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Your password for "${widget.orgName}" was verified and a permission request was sent to the organisation admin.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: context.textSecond,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.blue.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.lock_clock_rounded,
                              size: 18, color: AppColors.blue),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'You will get access to documents automatically as soon as the admin approves (${widget.memberEmail}).',
                              style: const TextStyle(
                                  fontSize: 12, color: AppColors.blue),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: _cancelling ? null : _cancelRequest,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: AppColors.error),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: _cancelling
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: AppColors.error),
                              )
                            : const Text('Cancel Request'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
