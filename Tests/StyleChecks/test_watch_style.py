import importlib.util
from pathlib import Path
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[2] / "Scripts/check_watch_style.py"
spec = importlib.util.spec_from_file_location("watch_style", SCRIPT)
style = importlib.util.module_from_spec(spec)
spec.loader.exec_module(style)


class WatchStyleTests(unittest.TestCase):
    def test_branded_page_and_app_scene_are_allowed(self):
        source = '''
        struct NewPage: BrandedScreen {
            var screenContent: some View {
                BrandCard { Text("Hello") }
                BrandedNavigationLink { OtherPage() } label: { Text("Next") }
            }
        }
        struct MyApp: App { var body: some Scene { WindowGroup { BrandedNavigation { NewPage() } } } }
        '''
        self.assertEqual(style.violations(source), [])

    def test_raw_page_and_body_override_are_rejected(self):
        self.assertTrue(style.violations("struct Page: View { var body: some View { Text(\"Hi\") } }"))
        self.assertTrue(style.violations("struct Page: BrandedScreen { var body: some View { Text(\"Hi\") } }"))
        self.assertTrue(style.violations("extension Page { var body: some View { EmptyView() } }"))

    def test_raw_controls_and_destinations_are_rejected(self):
        for token in ["NavigationStack", "NavigationView", "NavigationLink", "ScrollView", "List", "Form", "Picker", "Toggle"]:
            with self.subTest(token=token):
                self.assertTrue(style.violations(f"SwiftUI.{token} {{ Text(\"Hi\") }}"))
        for modifier in ["sheet", "popover", "fullScreenCover", "navigationDestination"]:
            with self.subTest(modifier=modifier):
                self.assertTrue(style.violations(f"content.{modifier}(isPresented: $open) {{ Text(\"Hi\") }}"))
        self.assertTrue(style.violations("Color(red: 1, green: 0, blue: 0)"))

    def test_comments_and_strings_do_not_trigger_errors(self):
        source = '''// NavigationStack { }
        /* List { } /* var body: some View */ */
        let title = "Picker(\"Hint\")"
        let raw = #"NavigationLink { }"#
        let multiline = """\nstruct Page: View { }\n"""
        '''
        self.assertEqual(style.violations(source), [])

    def test_diagnostics_keep_line_numbers(self):
        self.assertEqual(style.violations('/* comment\ncomment */\nScrollView { }')[0][0], 3)

    def test_scan_is_recursive_with_only_one_trusted_design_system(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "DesignSystem.swift").write_text("struct Shared: View {}")
            (root / "Features").mkdir()
            page = root / "Features/DesignSystem.swift"
            page.write_text("struct Unstyled: View {}")
            errors = style.check_tree(root)
            self.assertEqual(len(errors), 1)
            self.assertEqual(errors[0][0], page)

    def test_missing_sources_fail_instead_of_silently_passing(self):
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaises(ValueError):
                style.check_tree(Path(directory))


if __name__ == "__main__":
    unittest.main()
