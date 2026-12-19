import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../../../core/config/config_new.dart';
import '../apiService/api_service.dart';
import '../logic/login_bloc.dart';

class LoginView extends StatefulWidget {
  @override
  _LoginViewState createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  static const String _adminPassword = 'admin123';

  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final FocusNode _usernameFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  int _welcomeTapCount = 0;
  bool _showDevSettings = false;

  void _handleWelcomeTap() {
    setState(() {
      if (_showDevSettings) {
        _showDevSettings = false;
        _welcomeTapCount = 0;
        Fluttertoast.showToast(
          msg: "Developer options hidden",
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
        );
        return;
      }

      _welcomeTapCount++;
      if (_welcomeTapCount >= 5) {
        _showDevSettings = true;
        _welcomeTapCount = 0;
        Fluttertoast.showToast(
          msg: "Developer options enabled",
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
        );
      }
    });
  }

  Future<void> _showAdminPasswordDialog() async {
    final verified = await showDialog<bool>(
      context: context,
      builder: (dialogContext) =>
          const _AdminPasswordDialog(adminPassword: _adminPassword),
    );
    if (verified == true && mounted) {
      await _showBackendConfigDialog();
    }
  }

  Future<void> _showBackendConfigDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => const _BackendConfigDialog(),
    );
  }

  @override
  void dispose() {
    usernameController.dispose();
    passwordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<LoginBloc>(
      create: (context) => LoginBloc(apiService: ApiService()),
      child: Scaffold(
        backgroundColor: Colors.white,
        floatingActionButton: _showDevSettings
            ? FloatingActionButton(
                onPressed: _showAdminPasswordDialog,
                backgroundColor: const Color(0xFF171010),
                foregroundColor: Colors.white,
                tooltip: 'Developer Settings',
                child: const Icon(Icons.settings),
              )
            : null,
        body: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset('assets/logo.png', height: 180),
                  const SizedBox(height: 20),
                  GestureDetector(
                    onTap: _handleWelcomeTap,
                    child: const Text('Welcome OPG!',
                        style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87)),
                  ),
                  const SizedBox(height: 10),
                  const Text('Login to continue',
                      style: TextStyle(fontSize: 16, color: Colors.grey)),
                  const SizedBox(height: 30),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 10,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          // Username Field
                          TextFormField(
                            controller: usernameController,
                            focusNode: _usernameFocus,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: 'Username',
                              prefixIcon: Icon(Icons.person_outline),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your username';
                              }
                              return null;
                            },
                            onFieldSubmitted: (_) {
                              FocusScope.of(context)
                                  .requestFocus(_passwordFocus);
                            },
                          ),
                          const SizedBox(height: 15),
                          // Password Field
                          BlocBuilder<LoginBloc, LoginState>(
                            builder: (context, state) {
                              return TextFormField(
                                controller: passwordController,
                                focusNode: _passwordFocus,
                                textInputAction: TextInputAction.done,
                                obscureText: !state.isPasswordVisible,
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    icon: Icon(state.isPasswordVisible
                                        ? Icons.visibility
                                        : Icons.visibility_off),
                                    onPressed: () {
                                      context
                                          .read<LoginBloc>()
                                          .add(TogglePasswordVisibility());
                                    },
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter your password';
                                  }
                                  return null;
                                },
                                onFieldSubmitted: (_) {
                                  if (_formKey.currentState?.validate() ??
                                      false) {
                                    context.read<LoginBloc>().add(
                                          LoginSubmitted(
                                            usernameController.text.trim(),
                                            passwordController.text.trim(),
                                          ),
                                        );
                                  }
                                },
                              );
                            },
                          ),
                          const SizedBox(height: 20),
                          BlocConsumer<LoginBloc, LoginState>(
                            listener: (context, state) {
                              if (state is LoginSuccess) {
                                // Handle login success
                                Fluttertoast.showToast(
                                  msg: "Login Successful!",
                                  toastLength: Toast.LENGTH_SHORT,
                                  gravity: ToastGravity.BOTTOM,
                                  backgroundColor: Colors.green,
                                  textColor: Colors.white,
                                  fontSize: 16.0,
                                );
                              } else if (state is LoginFailure) {
                                // Show error message on failure
                                Fluttertoast.showToast(
                                  msg: state.error,
                                  toastLength: Toast.LENGTH_SHORT,
                                  gravity: ToastGravity.BOTTOM,
                                  backgroundColor: Colors.red,
                                  textColor: Colors.white,
                                  fontSize: 16.0,
                                );
                              }
                            },
                            builder: (context, state) {
                              return SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton(
                                  onPressed: state is LoginLoading
                                      ? null
                                      : () {
                                          if (_formKey.currentState
                                                  ?.validate() ??
                                              false) {
                                            context.read<LoginBloc>().add(
                                                  LoginSubmitted(
                                                    usernameController.text
                                                        .trim(),
                                                    passwordController.text
                                                        .trim(),
                                                  ),
                                                );
                                          }
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Color(0xFF171010),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: state is LoginLoading
                                      ? CircularProgressIndicator(
                                          color: Colors.white)
                                      : const Text(
                                          'Login',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                ),
                              );
                            },
                          ),

                          const SizedBox(height: 10),
                          // Forgot Password Button
                          TextButton(
                            onPressed: () {},
                            child: const Text(
                              'Forgot Password?',
                              style: TextStyle(color: Colors.blueAccent),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // SignUp Redirect
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text("Don't have an account?"),
                      TextButton(
                        onPressed: () {},
                        child: const Text(
                          'Sign Up',
                          style: TextStyle(color: Colors.blueAccent),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminPasswordDialog extends StatefulWidget {
  final String adminPassword;

  const _AdminPasswordDialog({required this.adminPassword});

  @override
  State<_AdminPasswordDialog> createState() => _AdminPasswordDialogState();
}

class _AdminPasswordDialogState extends State<_AdminPasswordDialog> {
  final TextEditingController _passController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _passController.dispose();
    super.dispose();
  }

  void _verify() {
    if (_passController.text.trim() == widget.adminPassword) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _errorText = 'Incorrect admin password';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Admin Verification'),
      content: TextField(
        controller: _passController,
        obscureText: true,
        autofocus: true,
        decoration: InputDecoration(
          labelText: 'Admin Password',
          prefixIcon: const Icon(Icons.lock_outline),
          errorText: _errorText,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onSubmitted: (_) => _verify(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _verify,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF171010),
            foregroundColor: Colors.white,
          ),
          child: const Text('Verify'),
        ),
      ],
    );
  }
}

class _BackendConfigDialog extends StatefulWidget {
  const _BackendConfigDialog();

  @override
  State<_BackendConfigDialog> createState() => _BackendConfigDialogState();
}

class _BackendConfigDialogState extends State<_BackendConfigDialog> {
  late final TextEditingController _urlController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: Config_new.baseUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Developer Settings'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Backend Base URL',
            style: TextStyle(fontSize: 13, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _urlController,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              hintText: Config_new.defaultBaseUrl,
              prefixIcon: const Icon(Icons.link),
              errorText: _errorText,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Config_new.resetBaseUrl();
            if (context.mounted) {
              Navigator.of(context).pop();
            }
            Fluttertoast.showToast(
              msg: "Reset to ${Config_new.baseUrl}",
              toastLength: Toast.LENGTH_SHORT,
              gravity: ToastGravity.BOTTOM,
            );
          },
          child: const Text('Reset'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () async {
            final input = _urlController.text.trim();
            final uri = Uri.tryParse(input);
            if (input.isEmpty ||
                uri == null ||
                (!uri.isScheme('http') && !uri.isScheme('https')) ||
                uri.host.isEmpty) {
              setState(() {
                _errorText = 'Enter a valid http:// or https:// URL';
              });
              return;
            }
            await Config_new.setBaseUrl(input);
            if (context.mounted) {
              Navigator.of(context).pop();
            }
            Fluttertoast.showToast(
              msg: "Backend updated to ${Config_new.baseUrl}",
              toastLength: Toast.LENGTH_SHORT,
              gravity: ToastGravity.BOTTOM,
              backgroundColor: Colors.green,
              textColor: Colors.white,
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF171010),
            foregroundColor: Colors.white,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
