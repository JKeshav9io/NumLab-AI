import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

import 'foundation_test_support.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('$brightness fields retain raw input and caller selection', (
      tester,
    ) async {
      final controller = TextEditingController();
      String? received;
      await tester.pumpWidget(
        foundationHost(
          AppTextField(
            label: 'Tolerance',
            controller: controller,
            inputStyle: AppInputStyle.number,
            onChanged: (value) => received = value,
          ),
          brightness: brightness,
        ),
      );
      await tester.enterText(find.byType(TextFormField), '-1e');
      expect(received, '-1e');
      expect(controller.text, '-1e');
      controller.selection = const TextSelection.collapsed(offset: 1);
      await tester.pump();
      expect(controller.selection.baseOffset, 1);
      await tester.pumpWidget(const SizedBox());
      // Unmount must not dispose resources supplied by the caller.
      controller
        ..text = 'still owned'
        ..dispose();
    });

    testWidgets('$brightness validation errors recover without losing input', (
      tester,
    ) async {
      final form = GlobalKey<FormState>();
      await tester.pumpWidget(
        foundationHost(
          Form(
            key: form,
            child: AppTextField(
              label: 'Equation',
              inputStyle: AppInputStyle.equation,
              validator: (value) =>
                  value == 'x^2' ? null : 'Enter the expected equation',
            ),
          ),
          brightness: brightness,
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'x^');
      expect(form.currentState!.validate(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Enter the expected equation'), findsOneWidget);
      expect(find.text('x^'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'x^2');
      expect(form.currentState!.validate(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Enter the expected equation'), findsNothing);
      expect(find.text('x^2'), findsOneWidget);
    });

    testWidgets(
      '$brightness error, multiline and disabled fields fit large text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          foundationHost(
            const Column(
              children: [
                AppTextField(
                  label: 'Equation',
                  errorText:
                      'A long validation message that should wrap without hiding the entered equation.',
                ),
                AppTextField(
                  label: 'Matrix',
                  inputStyle: AppInputStyle.multiline,
                  initialValue: '1, 2; 3, 4',
                  helperText: 'Preserve each matrix row.',
                ),
                AppTextField(label: 'Unavailable', enabled: false),
              ],
            ),
            brightness: brightness,
            textScale: 2,
          ),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('theme change preserves field text and focus', (tester) async {
    final controller = TextEditingController(text: 'sin(x)');
    final focus = FocusNode();
    Widget host(Brightness brightness) => foundationHost(
      AppTextField(
        label: 'Function',
        controller: controller,
        focusNode: focus,
        inputStyle: AppInputStyle.equation,
      ),
      brightness: brightness,
    );
    await tester.pumpWidget(host(Brightness.light));
    focus.requestFocus();
    await tester.pump();
    controller.selection = const TextSelection.collapsed(offset: 3);
    await tester.pumpWidget(host(Brightness.dark));
    await tester.pumpAndSettle();
    expect(controller.text, 'sin(x)');
    expect(controller.selection.baseOffset, 3);
    expect(focus.hasFocus, isTrue);
    expect(
      tester.widget<InputDecorator>(find.byType(InputDecorator)).isFocused,
      isTrue,
    );
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    focus.dispose();
  });

  testWidgets('keyboard submission and formatters remain caller-owned', (
    tester,
  ) async {
    String? submitted;
    await tester.pumpWidget(
      foundationHost(
        AppTextField(
          label: 'Count',
          textInputAction: TextInputAction.done,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onSubmitted: (value) => submitted = value,
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField), '1a2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(submitted, '12');
  });

  testWidgets(
    'password and read-only configuration preserve native semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        foundationHost(
          const Column(
            children: [
              AppTextField(
                label: 'Password',
                obscureText: true,
                initialValue: 'secret',
              ),
              AppTextField(
                label: 'Account',
                readOnly: true,
                initialValue: 'student',
              ),
            ],
          ),
        ),
      );
      final fields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      expect(fields.first.obscureText, isTrue);
      expect(fields.last.readOnly, isTrue);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    },
  );
}
