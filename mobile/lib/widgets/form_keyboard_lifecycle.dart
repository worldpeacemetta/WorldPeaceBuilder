import 'package:flutter/material.dart';

/// Dismisses a form's keyboard when the app loses foreground focus.
class FormKeyboardLifecycle extends StatefulWidget {
  const FormKeyboardLifecycle({super.key, required this.child});

  final Widget child;

  @override
  State<FormKeyboardLifecycle> createState() => _FormKeyboardLifecycleState();
}

class _FormKeyboardLifecycleState extends State<FormKeyboardLifecycle> {
  final _formFocus = FocusNode();
  late final AppLifecycleListener _lifecycle;
  bool _ignoreKeyboardInset = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onInactive: _dismissKeyboard);
  }

  void _dismissKeyboard() {
    if (_formFocus.hasFocus) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    setState(() => _ignoreKeyboardInset = true);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _formFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Focus(
      focusNode: _formFocus,
      canRequestFocus: false,
      onFocusChange: (hasFocus) {
        if (hasFocus && _ignoreKeyboardInset) {
          setState(() => _ignoreKeyboardInset = false);
        }
      },
      child: MediaQuery(
        // Android can retain the previous IME inset across app switching.
        data: _ignoreKeyboardInset
            ? media.removeViewInsets(removeBottom: true)
            : media,
        child: widget.child,
      ),
    );
  }
}
