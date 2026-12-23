import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:emailjs/emailjs.dart' as emailjs;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../monthly_finance.dart';

class ShareBudgetScreen extends StatefulWidget {
  final String userName;

  const ShareBudgetScreen({super.key, required this.userName});

  @override
  State<ShareBudgetScreen> createState() => _ShareBudgetScreenState();
}

class _ShareBudgetScreenState extends State<ShareBudgetScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _budgetNameController = TextEditingController(
    text: 'Monthly Budget',
  );
  String _selectedExpiration = '7d';
  String? _latestShareUrl;
  String? _latestToken;
  bool _isGeneratingLink = false;

  bool _isSending = false;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get _currentUser => FirebaseAuth.instance.currentUser;

  CollectionReference<Map<String, dynamic>> get _invitations =>
      _firestore.collection('budget_invitations');

  CollectionReference<Map<String, dynamic>> get _sharedBudgets =>
      _firestore.collection('shared_budgets');

  // EmailJS configuration.
  static const String _emailServiceId = 'service_noaztxk';
  static const String _emailTemplateId = 'template_1o7e2up';
  static const String _emailPublicKey = 'DEvIef81rv2OSwcBH';

  @override
  void dispose() {
    _emailController.dispose();
    _budgetNameController.dispose();
    super.dispose();
  }

  String _generateSecureToken() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static const String _shareBaseUrl = String.fromEnvironment(
    'SHARE_BASE_URL',
    defaultValue: 'https://budget-tracker-ec605.web.app',
  );

  String _buildShareUrl(String token) {
    if (kIsWeb && (Uri.base.scheme == 'http' || Uri.base.scheme == 'https')) {
      return '${Uri.base.origin}/#/shared/$token';
    }
    return '$_shareBaseUrl/#/shared/$token';
  }

  Future<void> _shareLinkNative(String url, String budgetName) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: 'View my read-only budget report ($budgetName): $url',
          subject: 'Shared Budget Report: $budgetName',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not open share sheet: $error');
    }
  }

  Future<void> _generateShareLink() async {
    final user = _currentUser;
    if (user == null) {
      _showMessage('Please log in first.');
      return;
    }

    setState(() => _isGeneratingLink = true);
    try {
      final now = DateTime.now();
      final finance = await MonthlyFinanceStore.load(widget.userName, now);

      final categoryTotals = <String, int>{};
      final transactions = <Map<String, dynamic>>[];
      for (final expense in finance.expenses) {
        final category = expense.description.trim().isEmpty
            ? 'General'
            : expense.description.trim();
        categoryTotals[category] = (categoryTotals[category] ?? 0) + expense.amount;
        transactions.add({
          'description': expense.description,
          'amount': expense.amount,
          'date':
              '${expense.createdAt.year}-${expense.createdAt.month.toString().padLeft(2, '0')}-${expense.createdAt.day.toString().padLeft(2, '0')}',
        });
      }

      final categories = categoryTotals.entries
          .map((e) => {'name': e.key, 'amount': e.value})
          .toList();

      const months = [
        'January', 'February', 'March', 'April', 'May', 'June',
        'July', 'August', 'September', 'October', 'November', 'December',
      ];
      final reportingPeriod = '${months[now.month - 1]} ${now.year}';
      final expiresAt = switch (_selectedExpiration) {
        '24h' => now.add(const Duration(hours: 24)),
        '7d' => now.add(const Duration(days: 7)),
        '30d' => now.add(const Duration(days: 30)),
        _ => null,
      };

      final token = _generateSecureToken();
      final budgetName = _budgetNameController.text.trim().isEmpty
          ? 'Monthly Budget'
          : _budgetNameController.text.trim();

      await _sharedBudgets.doc(token).set({
        'ownerUid': user.uid,
        'budgetName': budgetName,
        'reportingPeriod': reportingPeriod,
        'currency': 'FCFA',
        'totalIncome': finance.budget,
        'totalExpenses': finance.totalExpenses,
        'remainingBalance': finance.currentBalance,
        'categories': categories,
        'transactions': transactions,
        'createdAt': Timestamp.fromDate(now),
        'expiresAt': expiresAt != null ? Timestamp.fromDate(expiresAt) : null,
        'revoked': false,
      });

      if (!mounted) return;
      setState(() {
        _latestToken = token;
        _latestShareUrl = _buildShareUrl(token);
      });
      _showMessage('Secure sharing link generated.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Failed to generate link: $error');
    } finally {
      if (mounted) setState(() => _isGeneratingLink = false);
    }
  }

  Future<void> _copyLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    _showMessage('Link copied to clipboard.');
  }

  Future<void> _revokeLink(String token) async {
    try {
      await _sharedBudgets.doc(token).update({'revoked': true});
      if (!mounted) return;
      _showMessage('Sharing link revoked.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Failed to revoke link: $error');
    }
  }

  String _linkStatus(Map<String, dynamic> data) {
    if (data['revoked'] == true) return 'REVOKED';
    final expiresTs = data['expiresAt'] as Timestamp?;
    if (expiresTs != null && DateTime.now().isAfter(expiresTs.toDate())) {
      return 'EXPIRED';
    }
    return 'ACTIVE';
  }

  Future<void> _previewSnapshot(String token) async {
    final doc = await _sharedBudgets.doc(token).get();
    if (!mounted) return;
    if (!doc.exists) {
      _showMessage('Invalid sharing link.');
      return;
    }
    final data = doc.data()!;
    final status = _linkStatus(data);
    if (status != 'ACTIVE') {
      _showMessage('This sharing link is $status.');
      return;
    }

    final categories = List<Map<String, dynamic>>.from(
      data['categories'] as List? ?? const [],
    );
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${data['budgetName']} (Read-Only)'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Period: ${data['reportingPeriod']}'),
              const Divider(),
              Text(
                'Income/Budget: ${formatFcfaAmount((data['totalIncome'] as num?)?.toInt() ?? 0)} ${data['currency']}',
              ),
              Text(
                'Expenses: ${formatFcfaAmount((data['totalExpenses'] as num?)?.toInt() ?? 0)} ${data['currency']}',
              ),
              Text(
                'Balance: ${formatFcfaAmount((data['remainingBalance'] as num?)?.toInt() ?? 0)} ${data['currency']}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              if (categories.isNotEmpty) ...[
                const Divider(),
                const Text(
                  'Categories:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ...categories.map(
                  (c) => Text(
                    '• ${c['name']}: ${formatFcfaAmount((c['amount'] as num?)?.toInt() ?? 0)} ${data['currency']}',
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // Send invitation email using EmailJS.
  Future<void> _sendInvitationEmail(String recipientEmail) async {
    final templateParams = {
      'to_email': recipientEmail,
      'to_name': recipientEmail.split('@').first,
      'from_name': widget.userName,
    };

    await emailjs.send(
      _emailServiceId,
      _emailTemplateId,
      templateParams,
      const emailjs.Options(publicKey: _emailPublicKey),
    );
  }

  // Save invitation in Firestore and send email.
  Future<void> _sendInvitation() async {
    final email = _emailController.text.trim().toLowerCase();
    final user = _currentUser;

    if (user == null) {
      _showMessage('Please log in first.');
      return;
    }

    if (email.isEmpty || !email.contains('@')) {
      _showMessage('Please enter a valid email address.');
      return;
    }

    if (email == user.email?.toLowerCase()) {
      _showMessage('You cannot invite yourself.');
      return;
    }

    setState(() => _isSending = true);

    try {
      // Check for an existing pending invitation.
      final existingInvitation = await _invitations
          .where('ownerUid', isEqualTo: user.uid)
          .where('inviteeEmail', isEqualTo: email)
          .get();

      final alreadyPending = existingInvitation.docs.any(
        (doc) => doc.data()['status'] == 'pending',
      );

      if (alreadyPending) {
        _showMessage('You have already invited this person.');
        return;
      }

      // Save invitation in Firestore.
      await _invitations.add({
        'ownerUid': user.uid,
        'ownerName': widget.userName,
        'ownerEmail': user.email,
        'inviteeEmail': email,
        'inviteeUid': null,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      _emailController.clear();

      // Send email after saving the invitation.
      try {
        await _sendInvitationEmail(email);

        _showMessage('Invitation saved and email sent successfully!');
      } catch (emailError) {
        debugPrint('EmailJS error: $emailError');

        _showMessage(
          'Invitation saved, but the email could not be sent. '
          'Please check your EmailJS configuration.',
        );
      }
    } catch (e) {
      _showMessage('Could not save invitation. Please try again.');
      debugPrint('Invitation error: $e');
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  // Accept or decline an invitation.
  Future<void> _respondToInvitation(String invitationId, String status) async {
    final user = _currentUser;

    if (user == null || user.email == null) return;

    try {
      await _invitations.doc(invitationId).update({
        'status': status,
        'inviteeUid': user.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      _showMessage(
        status == 'accepted' ? 'Invitation accepted!' : 'Invitation declined.',
      );
    } catch (e) {
      _showMessage('Could not update invitation. Please try again.');
      debugPrint('Invitation response error: $e');
    }
  }

  // Cancel a pending invitation.
  Future<void> _cancelInvitation(String invitationId) async {
    try {
      await _invitations.doc(invitationId).delete();
      _showMessage('Invitation cancelled.');
    } catch (e) {
      _showMessage('Could not cancel invitation.');
      debugPrint('Cancel invitation error: $e');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // Display received invitations.
  Widget _receivedInvitations() {
    final user = _currentUser;

    if (user == null || user.email == null) {
      return const Center(child: Text('Please log in.'));
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _invitations
          .where('inviteeEmail', isEqualTo: user.email!.toLowerCase())
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Could not load received invitations.'),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final invitations =
            snapshot.data?.docs.where((doc) {
              return doc.data()['status'] == 'pending';
            }).toList() ??
            [];

        if (invitations.isEmpty) {
          return const Center(child: Text('You have no pending invitations.'));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: invitations.length,
          itemBuilder: (context, index) {
            final invitation = invitations[index];
            final data = invitation.data();

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.account_balance_wallet_outlined,
                          color: Color(0xFF5546D7),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Budget invitation',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${data['ownerName'] ?? 'Someone'} '
                      'invited you to share their budget.',
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () =>
                                _respondToInvitation(invitation.id, 'declined'),
                            child: const Text('Decline'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF5546D7),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () =>
                                _respondToInvitation(invitation.id, 'accepted'),
                            child: const Text('Accept'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Display sent invitations.
  Widget _sentInvitations() {
    final user = _currentUser;

    if (user == null) {
      return const Center(child: Text('Please log in.'));
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _invitations.where('ownerUid', isEqualTo: user.uid).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load sent invitations.'));
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final invitations = snapshot.data?.docs ?? [];

        if (invitations.isEmpty) {
          return const Center(
            child: Text('You have not sent any invitations.'),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: invitations.length,
          itemBuilder: (context, index) {
            final invitation = invitations[index];
            final data = invitation.data();
            final status = data['status'] ?? 'pending';

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(data['inviteeEmail'] ?? 'Unknown email'),
                subtitle: Text('Status: ${status.toString().toUpperCase()}'),
                trailing: status == 'pending'
                    ? IconButton(
                        tooltip: 'Cancel invitation',
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                        onPressed: () => _cancelInvitation(invitation.id),
                      )
                    : null,
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Share Your Budget'),
        backgroundColor: const Color(0xFF5546D7),
        foregroundColor: Colors.white,
      ),
      body: _buildShareLinkTab(),
    );
  }

  Widget _buildShareLinkTab() {
    final user = _currentUser;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Create Read-Only Snapshot Link',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _budgetNameController,
                  decoration: const InputDecoration(
                    labelText: 'Budget Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _selectedExpiration,
                  decoration: const InputDecoration(
                    labelText: 'Link Expiration',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: '24h', child: Text('24 hours')),
                    DropdownMenuItem(value: '7d', child: Text('7 days')),
                    DropdownMenuItem(value: '30d', child: Text('30 days')),
                    DropdownMenuItem(value: 'never', child: Text('Never')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedExpiration = value);
                    }
                  },
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: _isGeneratingLink ? null : _generateShareLink,
                  icon: _isGeneratingLink
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.add_link),
                  label: const Text('Generate Link'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5546D7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                if (_latestShareUrl != null && _latestToken != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF5546D7).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _latestShareUrl!,
                                style: const TextStyle(fontSize: 12),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              tooltip: 'Dismiss from screen',
                              onPressed: () {
                                setState(() {
                                  _latestShareUrl = null;
                                  _latestToken = null;
                                });
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _copyLink(_latestShareUrl!),
                              icon: const Icon(Icons.copy, size: 16),
                              label: const Text('Copy Link'),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => _shareLinkNative(
                                _latestShareUrl!,
                                _budgetNameController.text.trim().isEmpty
                                    ? 'Monthly Budget'
                                    : _budgetNameController.text.trim(),
                              ),
                              icon: const Icon(Icons.share, size: 16),
                              label: const Text('Share'),
                            ),
                            TextButton.icon(
                              onPressed: () => _previewSnapshot(_latestToken!),
                              icon: const Icon(Icons.visibility, size: 16),
                              label: const Text('Preview'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInvitationsTab({required bool isReceived}) {
    return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Invite someone',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Enter the email address of the person '
                        'you want to share your budget with.',
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                          hintText: 'example@email.com',
                          prefixIcon: Icon(Icons.email_outlined),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _isSending ? null : _sendInvitation,
                          icon: _isSending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send),
                          label: Text(
                            _isSending ? 'Sending...' : 'Send Invitation',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF5546D7),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: isReceived
                  ? _receivedInvitations()
                  : _sentInvitations(),
            ),
          ],
    );
  }
}


class PublicSharedReportPage extends StatelessWidget {
  final String token;

  const PublicSharedReportPage({super.key, required this.token});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shared Budget Report'),
        backgroundColor: const Color(0xFF5546D7),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: Navigator.canPop(context),
      ),
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: FirebaseFirestore.instance
            .collection('shared_budgets')
            .doc(token)
            .get(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _errorView(
              'Unable to Load Report',
              'An error occurred while loading this shared budget.',
            );
          }

          final doc = snapshot.data;
          if (doc == null || !doc.exists) {
            return _errorView(
              'Invalid Link',
              'This budget sharing link does not exist.',
            );
          }

          final data = doc.data()!;
          if (data['revoked'] == true) {
            return _errorView(
              'Link Revoked',
              'The owner has revoked access to this shared budget.',
            );
          }
          final expiresTs = data['expiresAt'] as Timestamp?;
          if (expiresTs != null && DateTime.now().isAfter(expiresTs.toDate())) {
            return _errorView(
              'Link Expired',
              'This shared budget link has expired.',
            );
          }

          final currency = data['currency']?.toString() ?? 'FCFA';
          final totalIncome = (data['totalIncome'] as num?)?.toInt() ?? 0;
          final totalExpenses = (data['totalExpenses'] as num?)?.toInt() ?? 0;
          final remainingBalance =
              (data['remainingBalance'] as num?)?.toInt() ?? 0;
          final categories = List<Map<String, dynamic>>.from(
            data['categories'] as List? ?? const [],
          );
          final transactions = List<Map<String, dynamic>>.from(
            data['transactions'] as List? ?? const [],
          );
          final createdTs = data['createdAt'] as Timestamp?;
          final createdDate = createdTs?.toDate();
          final generatedStr = createdDate != null
              ? '${createdDate.year}-${createdDate.month.toString().padLeft(2, '0')}-${createdDate.day.toString().padLeft(2, '0')}'
              : '';

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF5546D7),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'READ-ONLY REPORT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          data['budgetName']?.toString() ?? 'Monthly Budget',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Period: ${data['reportingPeriod'] ?? ''} • Generated: $generatedStr',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _metricCard(
                        'Total Income / Budget',
                        '${formatFcfaAmount(totalIncome)} $currency',
                        const Color(0xFF5546D7),
                      ),
                      _metricCard(
                        'Total Expenses',
                        '${formatFcfaAmount(totalExpenses)} $currency',
                        Colors.red,
                      ),
                      _metricCard(
                        'Remaining Balance',
                        '${formatFcfaAmount(remainingBalance)} $currency',
                        Colors.green,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Expense Breakdown by Category',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Divider(height: 20),
                          if (categories.isEmpty)
                            const Text('No category breakdown available.')
                          else
                            ...categories.map(
                              (cat) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(cat['name']?.toString() ?? 'General'),
                                    Text(
                                      '${formatFcfaAmount((cat['amount'] as num?)?.toInt() ?? 0)} $currency',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Transactions',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Divider(height: 20),
                          if (transactions.isEmpty)
                            const Text('No transactions in this snapshot.')
                          else
                            ...transactions.map(
                              (tx) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  tx['description']?.toString() ?? '',
                                ),
                                subtitle: Text(tx['date']?.toString() ?? ''),
                                trailing: Text(
                                  '${formatFcfaAmount((tx['amount'] as num?)?.toInt() ?? 0)} $currency',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _metricCard(String label, String value, Color color) {
    return SizedBox(
      width: 250,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorView(String title, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.link_off, size: 64, color: Colors.red),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
