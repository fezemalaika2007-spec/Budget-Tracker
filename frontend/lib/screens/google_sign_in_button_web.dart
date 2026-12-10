import 'package:flutter/material.dart';
import 'package:google_sign_in_web/web_only.dart';

class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: renderButton(
        configuration: GSIButtonConfiguration(
          size: GSIButtonSize.large,
          text: GSIButtonText.continueWith,
          shape: GSIButtonShape.rectangular,
          theme: GSIButtonTheme.outline,
          minimumWidth: 300,
        ),
      ),
    );
  }
}
