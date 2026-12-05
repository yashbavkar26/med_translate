import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/account_page.dart';
import '../widgets/form_input.dart';
import '../widgets/primary_button.dart';
import 'home_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;
  bool _agreeToTerms = false;
  int _currentStep = 0;
  String _selectedUserType = 'Patient';

  static const _userTypes = ['Patient', 'Doctor', 'Caregiver', 'Researcher'];

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_formKey.currentState!.validate()) setState(() => _currentStep++);
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    final title = [
      'Personal information',
      'Secure your account',
      'Set your preferences',
    ][_currentStep];
    return AccountPage(
      showBack: true,
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Create an account', style: AppTheme.display(context)),
              const SizedBox(height: 12),
              Text(
                'Step ${_currentStep + 1} of 3',
                style: TextStyle(color: palette.textSecondary),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (_currentStep + 1) / 3,
                minHeight: 4,
                borderRadius: BorderRadius.circular(2),
                backgroundColor: palette.bgSecondary,
              ),
              const SizedBox(height: 22),
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              if (_currentStep == 0) ..._personalFields(),
              if (_currentStep == 1) ..._passwordFields(),
              if (_currentStep == 2) ..._preferences(palette),
              const SizedBox(height: 20),
              PrimaryButton(
                label: _currentStep < 2 ? 'Continue' : 'Create account',
                onPressed: _currentStep < 2 ? _nextStep : _register,
                isLoading: _isLoading,
              ),
              if (_currentStep > 0)
                TextButton(
                  onPressed: _isLoading
                      ? null
                      : () => setState(() => _currentStep--),
                  child: const Text('Previous step'),
                ),
              TextButton(
                onPressed: _isLoading ? null : () => Navigator.pop(context),
                child: const Text('Already have an account? Sign in'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _personalFields() => [
    FormInput(
      controller: _nameController,
      label: 'Full name',
      prefixIcon: Icons.person_outline_rounded,
      autofillHints: const [AutofillHints.name],
      validator: (value) => value == null || value.trim().isEmpty
          ? 'Full name is required'
          : null,
    ),
    const SizedBox(height: 12),
    FormInput(
      controller: _emailController,
      label: 'Email address',
      prefixIcon: Icons.mail_outline_rounded,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      validator: (value) {
        if (value == null || value.isEmpty) return 'Email is required';
        if (!value.contains('@')) return 'Enter a valid email';
        return null;
      },
    ),
    const SizedBox(height: 12),
    FormInput(
      controller: _phoneController,
      label: 'Phone number',
      prefixIcon: Icons.phone_outlined,
      keyboardType: TextInputType.phone,
      autofillHints: const [AutofillHints.telephoneNumber],
      validator: (value) => value == null || value.trim().isEmpty
          ? 'Phone number is required'
          : null,
    ),
  ];

  List<Widget> _passwordFields() => [
    FormInput(
      controller: _passwordController,
      label: 'Password',
      hint: 'At least 8 characters',
      prefixIcon: Icons.lock_outline_rounded,
      obscureText: _obscurePass,
      autofillHints: const [AutofillHints.newPassword],
      onChanged: (_) => setState(() {}),
      suffixIcon: IconButton(
        tooltip: _obscurePass ? 'Show password' : 'Hide password',
        icon: Icon(
          _obscurePass
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
        ),
        onPressed: () => setState(() => _obscurePass = !_obscurePass),
      ),
      validator: (value) => (value?.length ?? 0) < 8
          ? 'At least 8 characters are required'
          : null,
    ),
    const SizedBox(height: 8),
    _PasswordStrength(password: _passwordController.text),
    const SizedBox(height: 12),
    FormInput(
      controller: _confirmController,
      label: 'Confirm password',
      prefixIcon: Icons.lock_outline_rounded,
      obscureText: _obscureConfirm,
      suffixIcon: IconButton(
        tooltip: _obscureConfirm ? 'Show confirmation' : 'Hide confirmation',
        icon: Icon(
          _obscureConfirm
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
        ),
        onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
      ),
      validator: (value) =>
          value != _passwordController.text ? 'Passwords do not match' : null,
    ),
  ];

  List<Widget> _preferences(AppPalette palette) => [
    const Text('I am a…'),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final type in _userTypes)
          ChoiceChip(
            label: Text(type),
            selected: type == _selectedUserType,
            onSelected: _isLoading
                ? null
                : (_) => setState(() => _selectedUserType = type),
          ),
      ],
    ),
    const SizedBox(height: 16),
    FormField<bool>(
      initialValue: _agreeToTerms,
      validator: (agreed) =>
          agreed == true ? null : 'Please agree to continue.',
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text(
              "I agree to MedTranslate's Terms of Service and Privacy Policy.",
            ),
            value: _agreeToTerms,
            onChanged: _isLoading
                ? null
                : (value) {
                    setState(() => _agreeToTerms = value ?? false);
                    field.didChange(_agreeToTerms);
                  },
          ),
          if (field.hasError)
            Text(field.errorText!, style: TextStyle(color: palette.errorColor)),
        ],
      ),
    ),
  ];
}

class _PasswordStrength extends StatelessWidget {
  const _PasswordStrength({required this.password});

  final String password;

  int get _score {
    if (password.length < 4) return 0;
    if (password.length < 8) return 1;
    var score = 1;
    if (password.contains(RegExp(r'[A-Z]'))) score++;
    if (password.contains(RegExp(r'[0-9]'))) score++;
    if (password.contains(RegExp(r'[!@#$%^&*]'))) score++;
    return score;
  }

  @override
  Widget build(BuildContext context) {
    final score = _score;
    if (score == 0) return const SizedBox.shrink();
    final palette = AppTheme.of(context);
    final color = [
      palette.borderColor,
      palette.errorColor,
      palette.warningColor,
      palette.infoColor,
      palette.successColor,
    ][score];
    return Text(
      'Password strength: ${['', 'Weak', 'Fair', 'Good', 'Strong'][score]}',
      style: TextStyle(color: color),
    );
  }
}
