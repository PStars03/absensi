import 'package:edupresence/screens/login_screen.dart';
import 'package:edupresence/screens/update_password_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Forgot password modal switches to OTP step and validates inputs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: LoginScreen()),
    );
    await tester.pumpAndSettle();

    // Open "Lupa Password?" modal
    await tester.tap(find.text('Lupa Password?'));
    await tester.pumpAndSettle();

    expect(find.text('Reset Password'), findsOneWidget);
    expect(find.text('Kirim Kode Reset'), findsOneWidget);
    expect(find.text('Sudah punya kode OTP? Masukkan di sini'), findsOneWidget);

    // Jump to OTP entry step
    await tester.tap(find.text('Sudah punya kode OTP? Masukkan di sini'));
    await tester.pumpAndSettle();

    expect(find.text('Verifikasi OTP & Password Baru'), findsOneWidget);
    expect(find.text('Kode OTP (6 Digit)'), findsOneWidget);
    expect(find.text('Password Baru'), findsOneWidget);
    expect(find.text('Konfirmasi Password Baru'), findsOneWidget);

    // Trigger validation with empty fields
    await tester.ensureVisible(find.text('Simpan Password Baru'));
    await tester.tap(find.text('Simpan Password Baru'));
    await tester.pumpAndSettle();

    expect(find.text('Email wajib diisi'), findsOneWidget);
    expect(find.text('Kode OTP wajib diisi'), findsOneWidget);
    expect(find.text('Password baru wajib diisi'), findsOneWidget);
    expect(find.text('Konfirmasi password wajib diisi'), findsOneWidget);
  });

  testWidgets('UpdatePasswordScreen validates matching confirmation password', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: UpdatePasswordScreen()),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(2));

    await tester.enterText(fields.at(0), 'secret123');
    await tester.enterText(fields.at(1), 'different123');

    await tester.tap(find.text('Simpan Password'));
    await tester.pumpAndSettle();

    expect(find.text('Password tidak cocok'), findsOneWidget);
  });
}
