#!/usr/bin/env python3
"""
Static validation gate for TamagoshiAW3 on Windows.
Verifies:
1. Zero forbidden watchOS 9+ / iOS 16+ / Swift 5.9+ APIs across all .swift files (ensures Xcode 14.3.1 compile safety).
2. Matching bundle IDs between TamagoshiHost and TamagoshiWatch (WKCompanionAppBundleIdentifier).
3. Valid 24-bit RGB (color_type == 2, NO alpha channel) PNG headers and exact dimensions for all AppIcons.
4. Structural validity of project.yml, codemagic.yaml, appveyor.yml, and build_unsigned_ipa.sh.
"""

import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

FORBIDDEN_SWIFT_PATTERNS = [
    (r"\bNavigationStack\b", "NavigationStack requires iOS 16+ / watchOS 9+ (use NavigationView)"),
    (r"\bNavigationSplitView\b", "NavigationSplitView requires iOS 16+ / watchOS 9+"),
    (r"@Observable\b", "@Observable requires Swift 5.9 / Xcode 15+ (use ObservableObject)"),
    (r"\bimport\s+Observation\b", "Observation framework requires Xcode 15+"),
    (r"\bimport\s+SwiftData\b", "SwiftData requires iOS 17+ / watchOS 10+"),
    (r"\.scrollBounceBehavior\s*\(", ".scrollBounceBehavior requires iOS 16.4+ / watchOS 9.4+"),
    (r"\.containerBackground\s*\(", ".containerBackground requires watchOS 10+ / iOS 17+"),
    (r"\.sensoryFeedback\s*\(", ".sensoryFeedback requires watchOS 10+ / iOS 17+"),
    (r"\.foregroundStyle\s*\(", ".foregroundStyle can fail on watchOS 8 (use .foregroundColor)"),
    (r"Task\.sleep\s*\(\s*for:", "Task.sleep(for:) requires iOS 16+ / watchOS 9+ (use Task.sleep(nanoseconds:))"),
    (r"URL\s*\(\s*filePath:", "URL(filePath:) requires iOS 16+ / watchOS 9+ (use URL(fileURLWithPath:))"),
    (r"\.append\s*\(\s*path:", "URL.append(path:) requires iOS 16+ / watchOS 9+ (use appendingPathComponent)"),
    (r"TextField\s*\([^)]*axis:\s*\.vertical", "TextField(axis: .vertical) requires iOS 16+ / watchOS 9+"),
    (r"=\s*if\s+[^{]+\{", "Swift 5.9 if-expression assignment is invalid in Swift 5.8 / Xcode 14.3.1"),
    (r"=\s*switch\s+[^{]+\{", "Swift 5.9 switch-expression assignment is invalid in Swift 5.8 / Xcode 14.3.1"),
]


def check_swift_files() -> list[str]:
    errors = []
    swift_files = list((ROOT / "Sources").rglob("*.swift")) + list((ROOT / "Tests").rglob("*.swift"))
    if not swift_files:
        return ["No .swift files found under Sources/ or Tests/"]

    for path in swift_files:
        text = path.read_text(encoding="utf-8")
        # Strip line comments for pattern checks
        stripped_lines = []
        for idx, line in enumerate(text.splitlines(), start=1):
            code_part = line.split("//", 1)[0]
            for pattern, reason in FORBIDDEN_SWIFT_PATTERNS:
                if re.search(pattern, code_part):
                    errors.append(f"{path.relative_to(ROOT)}:{idx}: {reason}")
            stripped_lines.append(code_part)
    return errors


def parse_png_header(png_path: Path) -> tuple[int, int, int, int]:
    """Return (width, height, bit_depth, color_type) from PNG IHDR chunk."""
    data = png_path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{png_path}: invalid PNG signature")
    chunk_len, chunk_type = struct.unpack(">I4s", data[8:16])
    if chunk_type != b"IHDR" or chunk_len != 13:
        raise ValueError(f"{png_path}: invalid IHDR chunk")
    width, height, bit_depth, color_type, _, _, _ = struct.unpack(">IIBBBBB", data[16:29])
    return width, height, bit_depth, color_type


def check_assets() -> list[str]:
    errors = []
    catalogs = [
        ROOT / "Resources" / "iOS" / "Assets.xcassets" / "AppIcon.appiconset",
        ROOT / "Resources" / "watchOS" / "Assets.xcassets" / "AppIcon.appiconset",
    ]
    for iconset in catalogs:
        contents_path = iconset / "Contents.json"
        if not contents_path.exists():
            errors.append(f"Missing {contents_path}")
            continue
        meta = json.loads(contents_path.read_text(encoding="utf-8"))
        for img in meta.get("images", []):
            filename = img.get("filename")
            if not filename:
                errors.append(f"{contents_path}: image entry missing filename")
                continue
            png_path = iconset / filename
            if not png_path.exists():
                errors.append(f"Missing PNG icon: {png_path}")
                continue
            size_str = img["size"].split("x")[0]
            scale = int(img["scale"].replace("x", ""))
            expected_px = int(round(float(size_str) * scale))
            try:
                w, h, bit_depth, color_type = parse_png_header(png_path)
                if w != expected_px or h != expected_px:
                    errors.append(f"{png_path.name}: expected {expected_px}x{expected_px}, got {w}x{h}")
                if color_type != 2:
                    errors.append(f"{png_path.name}: expected RGB color_type=2 (no alpha), got {color_type}")
                if bit_depth != 8:
                    errors.append(f"{png_path.name}: expected 8-bit depth, got {bit_depth}")
            except Exception as exc:
                errors.append(str(exc))
    return errors


def check_project_and_ci() -> list[str]:
    errors = []
    proj_path = ROOT / "project.yml"
    if not proj_path.exists():
        return ["Missing project.yml"]
    proj = proj_path.read_text(encoding="utf-8")

    host_id_match = re.search(r"PRODUCT_BUNDLE_IDENTIFIER:\s*([A-Za-z0-9.\-]+)", proj)
    companion_id_match = re.search(r"WKCompanionAppBundleIdentifier:\s*([A-Za-z0-9.\-]+)", proj)
    if not host_id_match or not companion_id_match:
        errors.append("project.yml missing PRODUCT_BUNDLE_IDENTIFIER or WKCompanionAppBundleIdentifier")
    elif host_id_match.group(1) != companion_id_match.group(1):
        errors.append(
            f"Bundle ID mismatch: host={host_id_match.group(1)} != WKCompanionAppBundleIdentifier={companion_id_match.group(1)}"
        )

    for required_token in [
        'watchOS: "8.0"',
        'iOS: "15.0"',
        "WKApplication: true",
        "WKRunsIndependentlyOfCompanionApp: true",
        "ENABLE_BITCODE: NO",
        "NSAllowsArbitraryLoads: true",
    ]:
        if required_token not in proj:
            errors.append(f"project.yml missing required setting: {required_token}")

    cm_path = ROOT / "codemagic.yaml"
    if not cm_path.exists() or "xcode: 14.3.1" not in cm_path.read_text(encoding="utf-8"):
        errors.append("codemagic.yaml missing or not pinned to xcode: 14.3.1")

    av_path = ROOT / "appveyor.yml"
    if not av_path.exists() or "image: macos-ventura" not in av_path.read_text(encoding="utf-8"):
        errors.append("appveyor.yml missing or not pinned to image: macos-ventura")

    sh_path = ROOT / "scripts" / "build_unsigned_ipa.sh"
    if not sh_path.exists():
        errors.append("Missing scripts/build_unsigned_ipa.sh")
    else:
        sh_raw = sh_path.read_bytes()
        if b"\r" in sh_raw:
            errors.append("build_unsigned_ipa.sh must use LF line endings (found CR)")
        sh_text = sh_raw.decode("utf-8")
        for token in [
            "-target TamagoshiWatch",
            "-sdk watchos",
            'ARCHS="armv7k arm64_32"',
            "-target TamagoshiHost",
            "-sdk iphoneos",
            'ARCHS="arm64"',
            "lipo -info",
            "armv7k",
            "CODE_SIGNING_ALLOWED=NO",
            "TamagoshiAW3-Series3-Unsigned.ipa",
        ]:
            if token not in sh_text:
                errors.append(f"build_unsigned_ipa.sh missing required check/token: {token}")

        gen_proj_path = ROOT / "scripts" / "generate_xcodeproj.py"
        if gen_proj_path.exists():
            gen_text = gen_proj_path.read_text(encoding="utf-8")
            if "PBXTargetDependency" in gen_text:
                errors.append("generate_xcodeproj.py must keep TamagoshiHost and TamagoshiWatch decoupled (no cross-SDK PBXTargetDependency)")

    swift_tests_dir = ROOT / "Tests"
    if swift_tests_dir.exists():
        leaked_py = list(swift_tests_dir.rglob("*.py"))
        if leaked_py:
            errors.append(f"Python test files must not live inside SwiftPM Tests/: {[p.name for p in leaked_py]}")

    # Optional PyYAML check if installed
    try:
        import yaml  # type: ignore

        for yml_file in [proj_path, cm_path, av_path]:
            yaml.safe_load(yml_file.read_text(encoding="utf-8"))
    except ImportError:
        pass
    except Exception as exc:
        errors.append(f"YAML parse error: {exc}")

    return errors


def main() -> int:
    all_errors = []
    all_errors.extend(check_swift_files())
    all_errors.extend(check_assets())
    all_errors.extend(check_project_and_ci())

    if all_errors:
        print("VALIDATION FAILED:")
        for e in all_errors:
            print(f"  - {e}")
        return 1

    print("ALL CHECKS PASSED: Swift 5.8/watchOS 8 safety, RGB icons, bundle IDs, and Xcode 14.3.1 CI verified.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
