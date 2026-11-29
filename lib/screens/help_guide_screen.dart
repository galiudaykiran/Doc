import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

class _HelpTopic {
  final String title;
  final String summary;
  final IconData icon;
  final Color color;
  final List<String> steps;
  final String tip;

  const _HelpTopic({
    required this.title,
    required this.summary,
    required this.icon,
    required this.color,
    required this.steps,
    required this.tip,
  });
}

class HelpGuideScreen extends StatefulWidget {
  const HelpGuideScreen({super.key});

  @override
  State<HelpGuideScreen> createState() => _HelpGuideScreenState();
}

class _HelpGuideScreenState extends State<HelpGuideScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  final List<_HelpTopic> _topics = const [
    _HelpTopic(
      title: 'Collections & File Management',
      summary: 'Create folders, upload files, sort, filter, and batch-manage items.',
      icon: Icons.folder_rounded,
      color: Color(0xFF3B82F6),
      steps: [
        'Tap "+ New Folder" on Home to create a collection.',
        'Inside any folder, tap the "+" button to take a photo, upload files, or scan documents.',
        'Use the Filter pill (All, Images, PDFs, Documents, Favorites) and Sort pill to narrow down files.',
        'Long-press any file to enter Multi-Select mode: Share, Extract Text (OCR), Make PDF, Archive to ZIP, or Delete in bulk.',
        'If you upload a file with a duplicate name, choose Replace, Keep Both (Rename), or Skip.',
      ],
      tip: 'Pin or favorite important folders from their 3-dot menu for faster access on Home.',
    ),
    _HelpTopic(
      title: 'Document Scanner',
      summary: 'Capture receipts, IDs, and multi-page documents with auto-crop.',
      icon: Icons.document_scanner_rounded,
      color: Color(0xFF6366F1),
      steps: [
        'Open Doc Tools -> Document Scanner (or tap "+" inside a folder -> Scan Doc).',
        'Point your camera at the document; edges are detected and perspective-corrected automatically.',
        'Scan multiple pages in one session, then save directly as images or PDF into any folder.',
      ],
      tip: 'Use good lighting and a contrasting surface behind white paper for the sharpest auto-crop.',
    ),
    _HelpTopic(
      title: 'Text Extractor (OCR)',
      summary: 'Extract editable text from single or multiple images, read aloud, or export.',
      icon: Icons.text_fields_rounded,
      color: Color(0xFF8B5CF6),
      steps: [
        'Open Doc Tools -> Extract Text (OCR), or tap OCR on any image / multi-selected images inside a folder.',
        'Pick multiple photos from Gallery or scan pages; use "+ Add Page" in the ribbon to append more pages.',
        'Toggle Split View in the top bar to compare the original image thumbnails alongside the editable text.',
        'Use "Clean Breaks" to fix OCR line breaks, "Listen" for Text-to-Speech, or Find & Replace.',
        'Copy, Share Text, Save to Notes (under Scanned), or export directly to PDF.',
      ],
      tip: 'Multi-select several receipt or note images in a folder and tap OCR in the bottom bar to extract all of them at once.',
    ),
    _HelpTopic(
      title: 'PDF Maker & PDF Suite',
      summary: 'Create, merge, split, compress, rotate, and text-format PDFs offline.',
      icon: Icons.picture_as_pdf_rounded,
      color: Color(0xFFEF4444),
      steps: [
        'PDF Maker: Select images from your gallery or folder to combine into an A4 PDF.',
        'Merge & Split PDF: Combine multiple PDFs into one document, or extract specific page ranges.',
        'PDF Suite: Reorder pages, compress file size, rotate pages, add watermarks, or password-protect PDFs.',
        'Text to PDF: Format plain text or markdown with custom fonts, margins, and headers into a clean PDF.',
      ],
      tip: 'You can save generated PDFs directly into any Document Hub folder or share them immediately.',
    ),
    _HelpTopic(
      title: 'Quick Notes & Folder Notes',
      summary: 'Write rich-text notes, checklists, and edit OCR-saved notes.',
      icon: Icons.edit_note_rounded,
      color: Color(0xFF10B981),
      steps: [
        'Tap "Notes" in Quick Actions on Home for standalone notes, or open Notes inside a folder.',
        'Use the rich-text toolbar for headings, bold, lists, and Markdown preview.',
        'Notes saved from Text Extractor (OCR) appear in Quick Notes with a "Scanned" badge.',
        'Pin important notes to keep them at the top of your list.',
      ],
      tip: 'Notes auto-save as you type, and can also be exported as PDF or text.',
    ),
    _HelpTopic(
      title: 'Tasks & Reminders (Todos)',
      summary: 'Track tasks with priorities, categories, and scheduled notifications.',
      icon: Icons.check_box_rounded,
      color: Color(0xFF0D9488),
      steps: [
        'Open Tasks & Checklist from Doc Tools (global) or from "+" -> Todos inside a folder.',
        'Set a Title, optional Description, Priority (Low, Medium, High), Category, and future Due Date + Time.',
        'When a due date & time is set, Document Hub schedules a reminder notification (even when closed).',
        'Tapping a Todo notification opens the Todo screen directly on the right tab.',
      ],
      tip: 'Make sure notifications and exact alarms are allowed in Android settings so reminders fire on time.',
    ),
    _HelpTopic(
      title: 'Password Vault & Security',
      summary: 'Protect credentials with AES-256 encryption, App PIN, Biometrics & Folder Lock.',
      icon: Icons.security_rounded,
      color: Color(0xFFF59E0B),
      steps: [
        'Open "Passwords" on Home to set up your 4-digit Vault PIN and recovery answer (School Name).',
        'Store website, banking, or ID credentials offline with copy-to-clipboard and reveal toggles.',
        'In Settings -> Security, enable App Lock (4-digit PIN) and optional Biometric Unlock (Fingerprint / Face).',
        'Enable Folder Lock to require a Folder PIN before opening sensitive collections.',
      ],
      tip: 'Biometric unlock applies strictly to App Lock on launch/resume, so file uploads never interrupt you.',
    ),
    _HelpTopic(
      title: 'Trash Bin, Recent Activity & Backup',
      summary: 'Recover deleted items, browse history, and export offline ZIP backups.',
      icon: Icons.cloud_upload_rounded,
      color: Color(0xFF64748B),
      steps: [
        'Trash Bin: Deleted files and folders stay in Trash for 30 days so you can restore them anytime.',
        'Recent Activity: View your chronological history of opened folders, files, and edited notes; swipe left to remove an item.',
        'Backup & Restore (Settings): Export all folders into a single offline ZIP archive, or restore from a ZIP.',
        'Clear Temporary Cache in Settings -> Storage & Data to free up temporary processing files.',
      ],
      tip: 'Export a ZIP backup periodically to Google Drive or another device so your offline files stay safe.',
    ),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _topics.where((t) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return t.title.toLowerCase().contains(q) ||
          t.summary.toLowerCase().contains(q) ||
          t.steps.any((s) => s.toLowerCase().contains(q)) ||
          t.tip.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: AppTheme.background(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 72,
        leadingWidth: 64,
        leading: Center(
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppTheme.tonal(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.surfaceBorder(context)),
            ),
            child: IconButton(
              icon: Icon(Icons.arrow_back_rounded, color: AppTheme.textPrimary(context), size: 20),
              onPressed: () => Navigator.pop(context),
              padding: EdgeInsets.zero,
            ),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Help & User Guide',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary(context),
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'How to use Document Hub & tools',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: AppTheme.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: AppTheme.tonal(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.surfaceBorder(context)),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _query = val.trim()),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  color: AppTheme.textPrimary(context),
                ),
                decoration: InputDecoration(
                  hintText: 'Search features, tools, or tips...',
                  hintStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: AppTheme.textMuted(context),
                  ),
                  prefixIcon: Icon(Icons.search_rounded, size: 20, color: AppTheme.textSecondary(context)),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close_rounded, size: 18, color: AppTheme.textMuted(context)),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'No matching help topics found',
                      style: GoogleFonts.plusJakartaSans(
                        color: AppTheme.textSecondary(context),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final topic = filtered[index];
                      return _buildTopicCard(topic, initiallyExpanded: index == 0 && _query.isEmpty);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopicCard(_HelpTopic topic, {bool initiallyExpanded = false}) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.surfaceBorder(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          onExpansionChanged: (_) => HapticFeedback.selectionClick(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: topic.color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(topic.icon, color: topic.color, size: 22),
          ),
          title: Text(
            topic.title,
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w700,
              fontSize: 14.5,
              color: AppTheme.textPrimary(context),
            ),
          ),
          subtitle: Text(
            topic.summary,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: AppTheme.textSecondary(context),
            ),
          ),
          children: [
            Divider(color: AppTheme.surfaceBorder(context), height: 16),
            ...topic.steps.asMap().entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      margin: const EdgeInsets.only(top: 1),
                      decoration: BoxDecoration(
                        color: topic.color.withOpacity(0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '${entry.key + 1}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: topic.color,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        entry.value,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          height: 1.45,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: topic.color.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: topic.color.withOpacity(0.22)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline_rounded, size: 17, color: topic.color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tip: ${topic.tip}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
