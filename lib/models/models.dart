import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

// ─────────────────────────────────────────────
//  APP MODE
// ─────────────────────────────────────────────
enum AppMode { official, personal }

// ─────────────────────────────────────────────
//  DRIVE ITEM
// ─────────────────────────────────────────────
class DriveItem {
  final String id;
  final String name;
  final String mimeType;
  final String? modifiedTime;
  final int? size;
  final String? webViewLink;
  final String? parents;

  const DriveItem({
    required this.id,
    required this.name,
    required this.mimeType,
    this.modifiedTime,
    this.size,
    this.webViewLink,
    this.parents,
  });

  bool get isFolder => mimeType == 'application/vnd.google-apps.folder';

  String get extension {
    if (isFolder) return 'FOLDER';
    if (!name.contains('.')) return 'FILE';
    return name.split('.').last.toUpperCase();
  }

  String get formattedSize {
    if (size == null) return '';
    if (size! < 1024) return '$size B';
    if (size! < 1024 * 1024) return '${(size! / 1024).toStringAsFixed(1)} KB';
    return '${(size! / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String get formattedDate {
    if (modifiedTime == null) return '';
    try {
      final dt = DateTime.parse(modifiedTime!);
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return modifiedTime!.length > 10
          ? modifiedTime!.substring(0, 10)
          : modifiedTime!;
    }
  }

  Color get typeColor {
    if (isFolder) return const Color(0xFFF59E0B);
    switch (mimeType) {
      case _ when mimeType.contains('pdf'):
        return AppColors.red;
      case _ when mimeType.contains('word') ||
          mimeType.contains('document'):
        return AppColors.blue;
      case _ when mimeType.contains('sheet') ||
          mimeType.contains('excel'):
        return AppColors.green;
      case _ when mimeType.contains('presentation') ||
          mimeType.contains('powerpoint'):
        return AppColors.orange;
      case _ when mimeType.contains('image'):
        return AppColors.purple;
      case _ when mimeType.contains('text'):
        return AppColors.teal;
      default:
        return AppColors.textLight;
    }
  }

  IconData get typeIcon {
    if (isFolder) return Icons.folder_rounded;
    if (mimeType.contains('pdf')) return Icons.picture_as_pdf_rounded;
    if (mimeType.contains('image')) return Icons.image_rounded;
    if (mimeType.contains('video')) return Icons.videocam_rounded;
    if (mimeType.contains('sheet') || mimeType.contains('excel')) {
      return Icons.table_chart_rounded;
    }
    if (mimeType.contains('word') || mimeType.contains('document')) {
      return Icons.description_rounded;
    }
    if (mimeType.contains('presentation')) return Icons.slideshow_rounded;
    if (mimeType.contains('text')) return Icons.note_rounded;
    return Icons.insert_drive_file_rounded;
  }
}

// ─────────────────────────────────────────────
//  AICTE FOLDER
// ─────────────────────────────────────────────
class AicteFolder {
  final String folderName;
  final String displayName;
  final String description;
  final IconData icon;
  final Color color;
  final List<String> subFolders;

  const AicteFolder({
    required this.folderName,
    required this.displayName,
    required this.description,
    required this.icon,
    required this.color,
    required this.subFolders,
  });
}

// ─────────────────────────────────────────────
//  OFFICIAL — 8 categories
// ─────────────────────────────────────────────
const List<AicteFolder> officialStructure = [
  AicteFolder(
    folderName:  '01_Mandatory_Documents',
    displayName: 'Mandatory Documents',
    description: 'Approvals, NOC & affiliation',
    icon:        Icons.verified_rounded,
    color:       AppColors.red,
    subFolders:  [
      'Approval_Letters',
      'Affiliation_Documents',
      'NOC_Certificates',
      'Trust_Deed',
    ],
  ),
  AicteFolder(
    folderName:  '02_Faculty_Details',
    displayName: 'Faculty Details',
    description: 'Appointments, qualifications & experience',
    icon:        Icons.people_alt_rounded,
    color:       AppColors.indigo,
    subFolders:  [
      'Appointment_Letters',
      'Qualification_Certificates',
      'Experience_Certificates',
      'Aadhar_PAN_Copies',
    ],
  ),
  AicteFolder(
    folderName:  '03_Infrastructure',
    displayName: 'Infrastructure',
    description: 'Building, labs & library records',
    icon:        Icons.domain_rounded,
    color:       AppColors.green,
    subFolders:  [
      'Building_Plans',
      'Lab_Details',
      'Library_Records',
      'Hostel_Records',
      'Equipment_List',
    ],
  ),
  AicteFolder(
    folderName:  '04_Student_Records',
    displayName: 'Student Records',
    description: 'Admissions, scholarships & placements',
    icon:        Icons.school_rounded,
    color:       AppColors.orange,
    subFolders:  [
      'Admission_Data',
      'Scholarship_Documents',
      'Placement_Records',
      'Attendance_Records',
    ],
  ),
  AicteFolder(
    folderName:  '05_Financial_Documents',
    displayName: 'Financial Documents',
    description: 'Audits, fees & bank records',
    icon:        Icons.account_balance_rounded,
    color:       AppColors.purple,
    subFolders:  [
      'Audited_Statements',
      'Fee_Structure',
      'Endowment_Funds',
      'Bank_Details',
    ],
  ),
  AicteFolder(
    folderName:  '06_Compliance_Reports',
    displayName: 'Compliance Reports',
    description: 'EOA, annual & inspection reports',
    icon:        Icons.bar_chart_rounded,
    color:       AppColors.teal,
    subFolders:  [
      'Annual_Reports',
      'EOA_Reports',
      'Inspection_Reports',
      'Grievance_Records',
    ],
  ),
  AicteFolder(
    folderName:  '07_Student_Achievements',
    displayName: 'Student Achievements',
    description: 'Awards, ranks & competition results',
    icon:        Icons.emoji_events_rounded,
    color:       Color(0xFFE91E63),
    subFolders:  [
      'National_Awards',
      'University_Ranks',
      'Competition_Results',
      'Sports_Achievements',
      'Research_Publications',
    ],
  ),
  AicteFolder(
    folderName:  '08_Organised_Events',
    displayName: 'Organised Events',
    description: 'Seminars, workshops & cultural events',
    icon:        Icons.event_rounded,
    color:       Color(0xFF00BCD4),
    subFolders:  [
      'Seminars',
      'Workshops',
      'Cultural_Events',
      'Technical_Fests',
      'Guest_Lectures',
    ],
  ),
];

// ─────────────────────────────────────────────
//  PERSONAL — 8 categories
// ─────────────────────────────────────────────
const List<AicteFolder> personalStructure = [
  AicteFolder(
    folderName:  '01_Personal_Documents',
    displayName: 'Personal Documents',
    description: 'ID proofs, passports & personal records',
    icon:        Icons.person_rounded,
    color:       AppColors.blue,
    subFolders:  [
      'Aadhar_Card',
      'PAN_Card',
      'Passport',
      'Driving_License',
      'Voter_ID',
    ],
  ),
  AicteFolder(
    folderName:  '02_Family_Documents',
    displayName: 'Family Documents',
    description: 'Family records & certificates',
    icon:        Icons.family_restroom_rounded,
    color:       AppColors.orange,
    subFolders:  [
      'Birth_Certificates',
      'Marriage_Certificate',
      'Family_Photos',
      'Property_Documents',
    ],
  ),
  AicteFolder(
    folderName:  '03_Hospital_Documents',
    displayName: 'Hospital Documents',
    description: 'Medical records & prescriptions',
    icon:        Icons.local_hospital_rounded,
    color:       AppColors.red,
    subFolders:  [
      'Medical_Reports',
      'Prescriptions',
      'Insurance_Documents',
      'Vaccination_Records',
    ],
  ),
  AicteFolder(
    folderName:  '04_Resumes_Achievements',
    displayName: 'Resumes & Achievements',
    description: 'CVs, certificates & awards by year',
    icon:        Icons.workspace_premium_rounded,
    color:       AppColors.purple,
    subFolders:  [
      'Achievement_2017',
      'Achievement_2018',
      'Achievement_2019',
      'Achievement_2020',
      'Achievement_2021',
      'Achievement_2022',
      'Achievement_2023',
      'Achievement_2024',
      'Achievement_2025',
      'Resumes',
    ],
  ),
  AicteFolder(
    folderName:  '05_Work_Experience',
    displayName: 'Work Experience',
    description: 'Offer letters, payslips & appraisals',
    icon:        Icons.work_rounded,
    color:       AppColors.teal,
    subFolders:  [
      'Offer_Letters',
      'Experience_Letters',
      'Payslips',
      'Appraisals',
    ],
  ),
  AicteFolder(
    folderName:  '06_Background_Details',
    displayName: 'Background Details',
    description: 'Education, training & background docs',
    icon:        Icons.history_edu_rounded,
    color:       AppColors.green,
    subFolders:  [
      'Education_Certificates',
      'Training_Certificates',
      'Police_Verification',
      'Reference_Letters',
    ],
  ),
  AicteFolder(
    folderName:  '07_Projects',
    displayName: 'Projects',
    description: 'School, college & official projects',
    icon:        Icons.rocket_launch_rounded,
    color:       Color(0xFF7C3AED),
    subFolders:  [
      'Project_in_School',
      'Project_in_College',
      'Official_Project',
    ],
  ),
  AicteFolder(
    folderName:  '08_Certificates',
    displayName: 'Certificates',
    description: 'All your certificates in one place',
    icon:        Icons.card_membership_rounded,
    color:       Color(0xFFDB2777),
    subFolders:  [
      'Certificate_in_School',
      'Certificate_in_College',
      'Official_Certificate',
      'Government_Certificate',
    ],
  ),
];

// ─────────────────────────────────────────────
//  USER
// ─────────────────────────────────────────────
class AppUser {
  final String name;
  final String email;
  final String? photoUrl;
  final AppMode mode;

  // NEW
  final String? workspaceName;
  final String? rootFolderId;

  const AppUser({
    required this.name,
    required this.email,
    this.photoUrl,
    required this.mode,

    this.workspaceName,
    this.rootFolderId,
  });

  AppUser copyWith({
    String? workspaceName,
    String? rootFolderId,
  }) {
    return AppUser(
      name: name,
      email: email,
      photoUrl: photoUrl,
      mode: mode,
      workspaceName: workspaceName ?? this.workspaceName,
      rootFolderId: rootFolderId ?? this.rootFolderId,
    );
  }
}

// ─────────────────────────────────────────────
//  PERSONAL WORKSPACE
// ─────────────────────────────────────────────
class PersonalWorkspace {
  final String id;
  final String name;
  final String driveFolderId;
  final DateTime createdAt;

  const PersonalWorkspace({
    required this.id,
    required this.name,
    required this.driveFolderId,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'driveFolderId': driveFolderId,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PersonalWorkspace.fromMap(Map<String, dynamic> map) {
    return PersonalWorkspace(
      id: map['id'] as String,
      name: map['name'] as String,
      driveFolderId: map['driveFolderId'] as String,
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }
}