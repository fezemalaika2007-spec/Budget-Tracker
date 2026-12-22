import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.userName});

  final String? userName;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ImagePicker _picker = ImagePicker();

  String _name = '';
  String? _photoBase64;

  bool _isLoading = true;
  bool _isSaving = false;

  DocumentReference<Map<String, dynamic>> get _userDocument {
    final user = _auth.currentUser!;

    return _firestore.collection('users').doc(user.uid);
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // Load profile information from Firestore.
  Future<void> _loadProfile() async {
    try {
      final user = _auth.currentUser;

      if (user == null) {
        throw StateError('You must be logged in.');
      }

      final document = await _userDocument.get();
      final data = document.data();

      if (!mounted) return;

      setState(() {
        _name = data?['name'] ?? user.displayName ?? widget.userName ?? '';

        _photoBase64 = data?['photoBase64'];
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);
      _showMessage('Could not load your profile.');
    }
  }

  // Select and save a profile picture.
  Future<void> _changePicture() async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 65,
        maxWidth: 512,
        maxHeight: 512,
      );

      if (image == null || !mounted) return;

      setState(() => _isSaving = true);

      final bytes = await image.readAsBytes();
      final encodedImage = base64Encode(bytes);

      if (encodedImage.length > 700000) {
        throw Exception('Please choose a smaller image.');
      }

      await _userDocument.set({
        'photoBase64': encodedImage,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;

      setState(() {
        _photoBase64 = encodedImage;
        _isSaving = false;
      });

      _showMessage('Profile picture updated!');
    } catch (e) {
      if (!mounted) return;

      setState(() => _isSaving = false);
      _showMessage('Could not update your picture: $e');
    }
  }

  // Open the name-editing dialog.
  Future<void> _editName() async {
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return _EditNameDialog(initialName: _name);
      },
    );

    if (!mounted) return;

    if (newName == null || newName.isEmpty || newName == _name) {
      return;
    }

    await _saveName(newName);
  }

  // Save the new name in Firebase Authentication and Firestore.
  Future<void> _saveName(String newName) async {
    try {
      setState(() => _isSaving = true);

      final user = _auth.currentUser;

      if (user == null) {
        throw StateError('You must be logged in.');
      }

      await user.updateDisplayName(newName);

      await _userDocument.set({
        'uid': user.uid,
        'name': newName,
        'email': user.email ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;

      setState(() {
        _name = newName;
        _isSaving = false;
      });

      _showMessage('Name updated successfully!');
    } catch (e) {
      if (!mounted) return;

      setState(() => _isSaving = false);
      _showMessage('Could not update your name: $e');
    }
  }

  // Display a message.
  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // Build the profile picture.
  Widget _profilePicture() {
    ImageProvider? imageProvider;

    if (_photoBase64 != null && _photoBase64!.isNotEmpty) {
      try {
        imageProvider = MemoryImage(base64Decode(_photoBase64!));
      } catch (_) {
        imageProvider = null;
      }
    }

    return Stack(
      children: [
        CircleAvatar(
          radius: 58,
          backgroundColor: Theme.of(
            context,
          ).colorScheme.surfaceContainerHighest,
          backgroundImage: imageProvider,
          child: imageProvider == null
              ? Icon(
                  Icons.person_outline,
                  size: 65,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                )
              : null,
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: Material(
            color: Theme.of(context).colorScheme.primary,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _isSaving ? null : _changePicture,
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(
                  Icons.camera_alt_outlined,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Profile',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _profilePicture(),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            _name.isEmpty ? 'Your Name' : _name,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: _isSaving ? null : _editName,
                          icon: const Icon(Icons.edit_outlined),
                          tooltip: 'Edit name',
                        ),
                      ],
                    ),
                    if (_isSaving) ...[
                      const SizedBox(height: 20),
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

// Separate dialog that manages its own TextEditingController.
class _EditNameDialog extends StatefulWidget {
  const _EditNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();

    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit your name'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 50,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          hintText: 'Enter your name',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(context, _controller.text.trim());
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
