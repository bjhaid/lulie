#!/usr/bin/env python3
"""Keep app pages on the shared Watch theme; run automatically by Xcode.

Pages implement BrandedScreen.screenContent. Put reusable controls and any raw
SwiftUI navigation/scrolling primitives in DesignSystem.swift. This is a guard
against accidental omissions, not a complete Swift parser or a visual test.
"""

import re
import sys
from pathlib import Path


def code_only(source):
    """Mask Swift comments and string literals, preserving diagnostic positions."""
    chars = list(source)
    i = 0
    while i < len(source):
        start = i
        if source.startswith("//", i):
            end = source.find("\n", i)
            i = len(source) if end < 0 else end
        elif source.startswith("/*", i):
            i += 2
            depth = 1
            while i < len(source) and depth:
                if source.startswith("/*", i):
                    depth += 1
                    i += 2
                elif source.startswith("*/", i):
                    depth -= 1
                    i += 2
                else:
                    i += 1
        else:
            literal = re.match(r'(\#*)("""|")', source[i:])
            if not literal:
                i += 1
                continue
            hashes, quotes = literal.groups()
            i += len(literal.group())
            ending = quotes + hashes
            while i < len(source):
                if source.startswith("\\" + hashes, i):
                    i += len(hashes) + 2
                elif source.startswith(ending, i):
                    i += len(ending)
                    break
                else:
                    i += 1
        for index in range(start, min(i, len(source))):
            if source[index] != "\n":
                chars[index] = " "
    return "".join(chars)


RULES = [
    (r'\b(?:NavigationStack|NavigationView|NavigationLink|Form|List|ScrollView|Picker|Toggle)\s*(?:[({<])',
     "Use a themed container/control from DesignSystem.swift."),
    (r'\.\s*(?:sheet|popover|fullScreenCover|navigationDestination)\s*[(<{]',
     "Use a typed themed route, such as brandSheet or BrandedNavigationLink."),
    (r'\b(?:struct|class|enum|extension)\s+[^{};]*:\s*[^{};]*\b(?:View|ViewModifier|ButtonStyle|ToggleStyle)\b',
     "Pages must conform to BrandedScreen; reusable views belong in DesignSystem.swift."),
    (r'\bvar\s+body\s*:(?!\s*some\s+Scene\b)',
     "Implement screenContent so BrandedScreen supplies the themed body."),
    (r'\bColor\s*\(', "Use BrandPalette instead of introducing a page-specific color."),
]


def violations(source):
    code = code_only(source)
    results = []
    for pattern, message in RULES:
        for match in re.finditer(pattern, code):
            results.append((code.count("\n", 0, match.start()) + 1, message))
    return sorted(results)


def check_tree(root):
    if not root.is_dir() or not (root / "DesignSystem.swift").is_file():
        raise ValueError("Expected a Watch source directory containing DesignSystem.swift")
    errors = []
    for path in sorted(root.rglob("*.swift")):
        if path == root / "DesignSystem.swift":
            continue
        errors.extend((path, line, message) for line, message in violations(path.read_text()))
    return errors


def main():
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1] / "Lulie/Watch"
    try:
        errors = check_tree(root)
    except ValueError as error:
        print("error: " + str(error), file=sys.stderr)
        return 1
    for path, line, message in errors:
        print(f"{path}:{line}: error: Watch style: {message}", file=sys.stderr)
    if not errors:
        print("Watch style check passed: all pages use the shared design system.")
    return bool(errors)


if __name__ == "__main__":
    sys.exit(main())
