import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:emailjs/emailjs.dart' as emailjs;
import 'package:flutter/material.dart';

class ShareBudgetScreen extends StatefulWidget {
  final String userName;

  const ShareBudgetScreen({super.key, required this.userName});

  @override
  State<ShareBudgetScreen> createState() => _ShareBudgetScreenState();
}

class _ShareBudgetScreenState extends State<ShareBudgetScreen> {
  final TextEditingController _emailController = TextEditingController();

  bool _isSending = false;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get _currentUser => FirebaseAuth.instance.currentUser;

  CollectionReference<Map<String, dynamic>> get _invitations =>
      _firestore.collection('budget_invitations');

  // EmailJS configuration.
  static const String _emailServiceId = 'service_noaztxk';
  static const String _emailTemplateId = 'template_1o7e2up';
  static const String _emailPublicKey = 'DEvIef81rv2OSwcBH';

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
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
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Share Your Budget'),
          backgroundColor: const Color(0xFF5546D7),
          foregroundColor: Colors.white,
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: Icon(Icons.inbox_outlined), text: 'Received'),
              Tab(icon: Icon(Icons.send_outlined), text: 'Sent'),
            ],
          ),
        ),
        body: Column(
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
              child: TabBarView(
                children: [_receivedInvitations(), _sentInvitations()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
