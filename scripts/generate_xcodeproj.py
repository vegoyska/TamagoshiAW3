#!/usr/bin/env python3
"""
Python generator for TamagoshiAW3.xcodeproj/project.pbxproj and Info.plists.
Eliminates XcodeGen dependency in CI (prevents DYLD/XcodeGen crashes on macOS Ventura).
"""

import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def make_id(key: str) -> str:
    """Generate a 24-character hex ID deterministic for Xcode pbxproj."""
    return hashlib.md5(key.encode("utf-8")).hexdigest()[:24].upper()


def generate_plists():
    build_dir = ROOT / "build"
    build_dir.mkdir(parents=True, exist_ok=True)

    ios_plist = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>pl</string>
	<key>CFBundleExecutable</key>
	<string>$(EXECUTABLE_NAME)</string>
	<key>CFBundleIdentifier</key>
	<string>com.marcin.tamagoshi</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>$(PRODUCT_NAME)</string>
	<key>CFBundleDisplayName</key>
	<string>Tamagoshi</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>1.0.0</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>LSRequiresIPhoneOS</key>
	<true/>
	<key>NSAppTransportSecurity</key>
	<dict>
		<key>NSAllowsArbitraryLoads</key>
		<true/>
	</dict>
	<key>UILaunchScreen</key>
	<dict/>
	<key>UISupportedInterfaceOrientations</key>
	<array>
		<string>UIInterfaceOrientationPortrait</string>
	</array>
</dict>
</plist>
"""
    (build_dir / "Info-iOS.plist").write_text(ios_plist, encoding="utf-8")

    watch_plist = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>pl</string>
	<key>CFBundleExecutable</key>
	<string>$(EXECUTABLE_NAME)</string>
	<key>CFBundleIdentifier</key>
	<string>com.marcin.tamagoshi.watchkitapp</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>$(PRODUCT_NAME)</string>
	<key>CFBundleDisplayName</key>
	<string>Tamagoshi</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>1.0.0</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>WKApplication</key>
	<true/>
	<key>WKCompanionAppBundleIdentifier</key>
	<string>com.marcin.tamagoshi</string>
	<key>WKRunsIndependentlyOfCompanionApp</key>
	<true/>
	<key>NSAppTransportSecurity</key>
	<dict>
		<key>NSAllowsArbitraryLoads</key>
		<true/>
	</dict>
</dict>
</plist>
"""
    (build_dir / "Info-watchOS.plist").write_text(watch_plist, encoding="utf-8")


def generate_pbxproj():
    proj_dir = ROOT / "TamagoshiAW3.xcodeproj"
    proj_dir.mkdir(parents=True, exist_ok=True)

    core_files = [
        "Sources/TamagoshiCore/PetModels.swift",
        "Sources/TamagoshiCore/TamagoshiEngine.swift",
        "Sources/TamagoshiCore/AIConfig.swift",
        "Sources/TamagoshiCore/TamagoshiAIClient.swift",
        "Sources/TamagoshiCore/PixelSprites.swift",
        "Sources/SharedUI/PixelSpriteView.swift",
        "Sources/SharedUI/SpeechHelper.swift",
        "Sources/SharedUI/WatchSyncManager.swift",
    ]

    host_only_files = [
        "Sources/TamagoshiHost/TamagoshiHostApp.swift",
        "Sources/TamagoshiHost/HostContentView.swift",
    ]

    watch_only_files = [
        "Sources/TamagoshiWatch/TamagoshiWatchApp.swift",
        "Sources/TamagoshiWatch/WatchGameViewModel.swift",
        "Sources/TamagoshiWatch/WatchMainView.swift",
        "Sources/TamagoshiWatch/WatchChatView.swift",
        "Sources/TamagoshiWatch/WatchMiniGameView.swift",
    ]

    ios_assets = "Resources/iOS/Assets.xcassets"
    watch_assets = "Resources/watchOS/Assets.xcassets"

    file_map = {}
    all_paths = set(core_files + host_only_files + watch_only_files + [ios_assets, watch_assets])
    for p in all_paths:
        f_id = make_id(f"FR:{p}")
        b_host_id = make_id(f"BF_HOST:{p}")
        b_watch_id = make_id(f"BF_WATCH:{p}")
        file_map[p] = (f_id, b_host_id, b_watch_id)

    proj_id = make_id("PROJECT")
    root_group_id = make_id("ROOT_GROUP")
    sources_group_id = make_id("SOURCES_GROUP")
    resources_group_id = make_id("RESOURCES_GROUP")
    products_group_id = make_id("PRODUCTS_GROUP")

    host_target_id = make_id("TARGET_HOST")
    watch_target_id = make_id("TARGET_WATCH")

    host_product_id = make_id("PROD_HOST")
    watch_product_id = make_id("PROD_WATCH")

    host_sources_phase_id = make_id("PHASE_HOST_SOURCES")
    host_res_phase_id = make_id("PHASE_HOST_RES")
    host_embed_phase_id = make_id("PHASE_HOST_EMBED_WATCH")

    watch_sources_phase_id = make_id("PHASE_WATCH_SOURCES")
    watch_res_phase_id = make_id("PHASE_WATCH_RES")

    target_dep_id = make_id("TARGET_DEP_WATCH")
    container_item_proxy_id = make_id("CONTAINER_PROXY_WATCH")

    watch_embed_bf_id = make_id("BF_EMBED_WATCH_APP")

    host_config_list_id = make_id("CFG_LIST_HOST")
    host_debug_cfg_id = make_id("CFG_HOST_DEBUG")
    host_release_cfg_id = make_id("CFG_HOST_RELEASE")

    watch_config_list_id = make_id("CFG_LIST_WATCH")
    watch_debug_cfg_id = make_id("CFG_WATCH_DEBUG")
    watch_release_cfg_id = make_id("CFG_WATCH_RELEASE")

    proj_config_list_id = make_id("CFG_LIST_PROJ")
    proj_debug_cfg_id = make_id("CFG_PROJ_DEBUG")
    proj_release_cfg_id = make_id("CFG_PROJ_RELEASE")

    pbx = []
    pbx.append("// !$*UTF8*$!")
    pbx.append("{")
    pbx.append("\tarchiveVersion = 1;")
    pbx.append("\tclasses = {};")
    pbx.append("\tobjectVersion = 56;")
    pbx.append("\tobjects = {")

    pbx.append("\n/* Begin PBXBuildFile section */")
    for p in core_files + host_only_files:
        f_id, b_host_id, _ = file_map[p]
        pbx.append(f"\t\t{b_host_id} /* {Path(p).name} in Sources */ = {{isa = PBXBuildFile; fileRef = {f_id}; }};")

    for p in core_files + watch_only_files:
        f_id, _, b_watch_id = file_map[p]
        pbx.append(f"\t\t{b_watch_id} /* {Path(p).name} in Sources */ = {{isa = PBXBuildFile; fileRef = {f_id}; }};")

    f_ios_assets, b_host_assets, _ = file_map[ios_assets]
    pbx.append(f"\t\t{b_host_assets} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {f_ios_assets}; }};")

    f_watch_assets, _, b_watch_assets = file_map[watch_assets]
    pbx.append(f"\t\t{b_watch_assets} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {f_watch_assets}; }};")

    pbx.append(f"\t\t{watch_embed_bf_id} /* TamagoshiWatch.app in Embed Watch Content */ = {{isa = PBXBuildFile; fileRef = {watch_product_id}; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};")
    pbx.append("/* End PBXBuildFile section */")

    pbx.append("\n/* Begin PBXContainerItemProxy section */")
    pbx.append(f"\t\t{container_item_proxy_id} /* PBXContainerItemProxy */ = {{")
    pbx.append("\t\t\tisa = PBXContainerItemProxy;")
    pbx.append(f"\t\t\tcontainerPortal = {proj_id};")
    pbx.append("\t\t\tproxyType = 1;")
    pbx.append(f"\t\t\tremoteGlobalIDString = {watch_target_id};")
    pbx.append("\t\t\tremoteInfo = TamagoshiWatch;")
    pbx.append("\t\t};")
    pbx.append("/* End PBXContainerItemProxy section */")

    pbx.append("\n/* Begin PBXTargetDependency section */")
    pbx.append(f"\t\t{target_dep_id} /* PBXTargetDependency */ = {{")
    pbx.append("\t\t\tisa = PBXTargetDependency;")
    pbx.append(f"\t\t\ttarget = {watch_target_id};")
    pbx.append(f"\t\t\ttargetProxy = {container_item_proxy_id};")
    pbx.append("\t\t};")
    pbx.append("/* End PBXTargetDependency section */")

    pbx.append("\n/* Begin PBXCopyFilesBuildPhase section */")
    pbx.append(f"\t\t{host_embed_phase_id} /* Embed Watch Content */ = {{")
    pbx.append("\t\t\tisa = PBXCopyFilesBuildPhase;")
    pbx.append("\t\t\tbuildActionMask = 2147483647;")
    pbx.append("\t\t\tdstPath = \"$(CONTENTS_FOLDER_PATH)/Watch\";")
    pbx.append("\t\t\tdstSubfolderSpec = 16;")
    pbx.append("\t\t\tfiles = (")
    pbx.append(f"\t\t\t\t{watch_embed_bf_id} /* TamagoshiWatch.app in Embed Watch Content */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    pbx.append("\t\t};")
    pbx.append("/* End PBXCopyFilesBuildPhase section */")

    pbx.append("\n/* Begin PBXFileReference section */")
    for p in all_paths:
        f_id, _, _ = file_map[p]
        file_type = "folder.assetcatalog" if p.endswith(".xcassets") else "sourcecode.swift"
        pbx.append(f"\t\t{f_id} /* {Path(p).name} */ = {{isa = PBXFileReference; lastKnownFileType = {file_type}; path = \"{p}\"; sourceTree = \"<group>\"; }};")

    pbx.append(f"\t\t{host_product_id} /* TamagoshiHost.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = TamagoshiHost.app; sourceTree = BUILT_PRODUCTS_DIR; }};")
    pbx.append(f"\t\t{watch_product_id} /* TamagoshiWatch.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = TamagoshiWatch.app; sourceTree = BUILT_PRODUCTS_DIR; }};")
    pbx.append("/* End PBXFileReference section */")

    pbx.append("\n/* Begin PBXGroup section */")
    pbx.append(f"\t\t{root_group_id} = {{")
    pbx.append("\t\t\tisa = PBXGroup;")
    pbx.append("\t\t\tchildren = (")
    pbx.append(f"\t\t\t\t{sources_group_id} /* Sources */,")
    pbx.append(f"\t\t\t\t{resources_group_id} /* Resources */,")
    pbx.append(f"\t\t\t\t{products_group_id} /* Products */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\tsourceTree = \"<group>\";")
    pbx.append("\t\t};")

    sources_children = [file_map[p][0] for p in core_files + host_only_files + watch_only_files]
    pbx.append(f"\t\t{sources_group_id} /* Sources */ = {{")
    pbx.append("\t\t\tisa = PBXGroup;")
    pbx.append("\t\t\tchildren = (")
    for fid in sources_children:
        pbx.append(f"\t\t\t\t{fid},")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\tname = Sources;")
    pbx.append("\t\t\tsourceTree = \"<group>\";")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{resources_group_id} /* Resources */ = {{")
    pbx.append("\t\t\tisa = PBXGroup;")
    pbx.append("\t\t\tchildren = (")
    pbx.append(f"\t\t\t\t{file_map[ios_assets][0]},")
    pbx.append(f"\t\t\t\t{file_map[watch_assets][0]},")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\tname = Resources;")
    pbx.append("\t\t\tsourceTree = \"<group>\";")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{products_group_id} /* Products */ = {{")
    pbx.append("\t\t\tisa = PBXGroup;")
    pbx.append("\t\t\tchildren = (")
    pbx.append(f"\t\t\t\t{host_product_id} /* TamagoshiHost.app */,")
    pbx.append(f"\t\t\t\t{watch_product_id} /* TamagoshiWatch.app */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\tname = Products;")
    pbx.append("\t\t\tsourceTree = \"<group>\";")
    pbx.append("\t\t};")
    pbx.append("/* End PBXGroup section */")

    pbx.append("\n/* Begin PBXNativeTarget section */")
    pbx.append(f"\t\t{host_target_id} /* TamagoshiHost */ = {{")
    pbx.append("\t\t\tisa = PBXNativeTarget;")
    pbx.append(f"\t\t\tbuildConfigurationList = {host_config_list_id};")
    pbx.append("\t\t\tbuildPhases = (")
    pbx.append(f"\t\t\t\t{host_sources_phase_id} /* Sources */,")
    pbx.append(f"\t\t\t\t{host_res_phase_id} /* Resources */,")
    pbx.append(f"\t\t\t\t{host_embed_phase_id} /* Embed Watch Content */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\tbuildRules = ();")
    pbx.append("\t\t\tdependencies = (")
    pbx.append(f"\t\t\t\t{target_dep_id} /* PBXTargetDependency */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\tname = TamagoshiHost;")
    pbx.append("\t\t\tproductName = TamagoshiHost;")
    pbx.append(f"\t\t\tproductReference = {host_product_id} /* TamagoshiHost.app */;")
    pbx.append("\t\t\tproductType = \"com.apple.product-type.application\";")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{watch_target_id} /* TamagoshiWatch */ = {{")
    pbx.append("\t\t\tisa = PBXNativeTarget;")
    pbx.append(f"\t\t\tbuildConfigurationList = {watch_config_list_id};")
    pbx.append("\t\t\tbuildPhases = (")
    pbx.append(f"\t\t\t\t{watch_sources_phase_id} /* Sources */,")
    pbx.append(f"\t\t\t\t{watch_res_phase_id} /* Resources */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\tbuildRules = ();")
    pbx.append("\t\t\tdependencies = ();")
    pbx.append("\t\t\tname = TamagoshiWatch;")
    pbx.append("\t\t\tproductName = TamagoshiWatch;")
    pbx.append(f"\t\t\tproductReference = {watch_product_id} /* TamagoshiWatch.app */;")
    pbx.append("\t\t\tproductType = \"com.apple.product-type.application\";")
    pbx.append("\t\t};")
    pbx.append("/* End PBXNativeTarget section */")

    pbx.append("\n/* Begin PBXProject section */")
    pbx.append(f"\t\t{proj_id} /* Project object */ = {{")
    pbx.append("\t\t\tisa = PBXProject;")
    pbx.append("\t\t\tattributes = {BuildIndependentTargetsInParallel = 1; };")
    pbx.append(f"\t\t\tbuildConfigurationList = {proj_config_list_id};")
    pbx.append("\t\t\tcompatibilityVersion = \"Xcode 14.0\";")
    pbx.append("\t\t\tdevelopmentRegion = pl;")
    pbx.append("\t\t\thasScannedForEncodings = 0;")
    pbx.append("\t\t\tknownRegions = (en, Base, pl);")
    pbx.append(f"\t\t\tmainGroup = {root_group_id};")
    pbx.append(f"\t\t\tproductRefGroup = {products_group_id};")
    pbx.append("\t\t\tprojectDirPath = \"\";")
    pbx.append("\t\t\tprojectRoot = \"\";")
    pbx.append("\t\t\ttargets = (")
    pbx.append(f"\t\t\t\t{host_target_id} /* TamagoshiHost */,")
    pbx.append(f"\t\t\t\t{watch_target_id} /* TamagoshiWatch */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t};")
    pbx.append("/* End PBXProject section */")

    pbx.append("\n/* Begin PBXResourcesBuildPhase section */")
    pbx.append(f"\t\t{host_res_phase_id} /* Resources */ = {{")
    pbx.append("\t\t\tisa = PBXResourcesBuildPhase;")
    pbx.append("\t\t\tbuildActionMask = 2147483647;")
    pbx.append("\t\t\tfiles = (")
    pbx.append(f"\t\t\t\t{b_host_assets} /* Assets.xcassets in Resources */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{watch_res_phase_id} /* Resources */ = {{")
    pbx.append("\t\t\tisa = PBXResourcesBuildPhase;")
    pbx.append("\t\t\tbuildActionMask = 2147483647;")
    pbx.append("\t\t\tfiles = (")
    pbx.append(f"\t\t\t\t{b_watch_assets} /* Assets.xcassets in Resources */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    pbx.append("\t\t};")
    pbx.append("/* End PBXResourcesBuildPhase section */")

    pbx.append("\n/* Begin PBXSourcesBuildPhase section */")
    pbx.append(f"\t\t{host_sources_phase_id} /* Sources */ = {{")
    pbx.append("\t\t\tisa = PBXSourcesBuildPhase;")
    pbx.append("\t\t\tbuildActionMask = 2147483647;")
    pbx.append("\t\t\tfiles = (")
    for p in core_files + host_only_files:
        pbx.append(f"\t\t\t\t{file_map[p][1]} /* {Path(p).name} in Sources */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{watch_sources_phase_id} /* Sources */ = {{")
    pbx.append("\t\t\tisa = PBXSourcesBuildPhase;")
    pbx.append("\t\t\tbuildActionMask = 2147483647;")
    pbx.append("\t\t\tfiles = (")
    for p in core_files + watch_only_files:
        pbx.append(f"\t\t\t\t{file_map[p][2]} /* {Path(p).name} in Sources */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    pbx.append("\t\t};")
    pbx.append("/* End PBXSourcesBuildPhase section */")

    pbx.append("\n/* Begin XCBuildConfiguration section */")
    pbx.append(f"\t\t{proj_debug_cfg_id} /* Debug */ = {{")
    pbx.append("\t\t\tisa = XCBuildConfiguration;")
    pbx.append("\t\t\tbuildSettings = {")
    pbx.append("\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;")
    pbx.append("\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;")
    pbx.append("\t\t\t\tCODE_SIGN_STYLE = Manual;")
    pbx.append("\t\t\t\tENABLE_BITCODE = NO;")
    pbx.append("\t\t\t\tSWIFT_VERSION = 5.8;")
    pbx.append("\t\t\t};")
    pbx.append("\t\t\tname = Debug;")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{proj_release_cfg_id} /* Release */ = {{")
    pbx.append("\t\t\tisa = XCBuildConfiguration;")
    pbx.append("\t\t\tbuildSettings = {")
    pbx.append("\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;")
    pbx.append("\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;")
    pbx.append("\t\t\t\tCODE_SIGN_STYLE = Manual;")
    pbx.append("\t\t\t\tENABLE_BITCODE = NO;")
    pbx.append("\t\t\t\tSWIFT_VERSION = 5.8;")
    pbx.append("\t\t\t};")
    pbx.append("\t\t\tname = Release;")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{host_debug_cfg_id} /* Debug */ = {{")
    pbx.append("\t\t\tisa = XCBuildConfiguration;")
    pbx.append("\t\t\tbuildSettings = {")
    pbx.append("\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;")
    pbx.append("\t\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;")
    pbx.append("\t\t\t\tCODE_SIGNING_ALLOWED = NO;")
    pbx.append("\t\t\t\tCODE_SIGNING_REQUIRED = NO;")
    pbx.append("\t\t\t\tINFOPLIST_FILE = build/Info-iOS.plist;")
    pbx.append("\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 15.0;")
    pbx.append("\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.marcin.tamagoshi;")
    pbx.append("\t\t\t\tPRODUCT_NAME = TamagoshiHost;")
    pbx.append("\t\t\t\tSDKROOT = iphoneos;")
    pbx.append("\t\t\t\tTARGETED_DEVICE_FAMILY = \"1\";")
    pbx.append("\t\t\t};")
    pbx.append("\t\t\tname = Debug;")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{host_release_cfg_id} /* Release */ = {{")
    pbx.append("\t\t\tisa = XCBuildConfiguration;")
    pbx.append("\t\t\tbuildSettings = {")
    pbx.append("\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;")
    pbx.append("\t\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;")
    pbx.append("\t\t\t\tCODE_SIGNING_ALLOWED = NO;")
    pbx.append("\t\t\t\tCODE_SIGNING_REQUIRED = NO;")
    pbx.append("\t\t\t\tINFOPLIST_FILE = build/Info-iOS.plist;")
    pbx.append("\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 15.0;")
    pbx.append("\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.marcin.tamagoshi;")
    pbx.append("\t\t\t\tPRODUCT_NAME = TamagoshiHost;")
    pbx.append("\t\t\t\tSDKROOT = iphoneos;")
    pbx.append("\t\t\t\tTARGETED_DEVICE_FAMILY = \"1\";")
    pbx.append("\t\t\t};")
    pbx.append("\t\t\tname = Release;")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{watch_debug_cfg_id} /* Debug */ = {{")
    pbx.append("\t\t\tisa = XCBuildConfiguration;")
    pbx.append("\t\t\tbuildSettings = {")
    pbx.append("\t\t\t\tARCHS = \"$(ARCHS_STANDARD)\";")
    pbx.append("\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;")
    pbx.append("\t\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;")
    pbx.append("\t\t\t\tCODE_SIGNING_ALLOWED = NO;")
    pbx.append("\t\t\t\tCODE_SIGNING_REQUIRED = NO;")
    pbx.append("\t\t\t\tINFOPLIST_FILE = build/Info-watchOS.plist;")
    pbx.append("\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.marcin.tamagoshi.watchkitapp;")
    pbx.append("\t\t\t\tPRODUCT_NAME = TamagoshiWatch;")
    pbx.append("\t\t\t\tSDKROOT = watchos;")
    pbx.append("\t\t\t\tSKIP_INSTALL = YES;")
    pbx.append("\t\t\t\tTARGETED_DEVICE_FAMILY = \"4\";")
    pbx.append("\t\t\t\tWATCHOS_DEPLOYMENT_TARGET = 8.0;")
    pbx.append("\t\t\t};")
    pbx.append("\t\t\tname = Debug;")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{watch_release_cfg_id} /* Release */ = {{")
    pbx.append("\t\t\tisa = XCBuildConfiguration;")
    pbx.append("\t\t\tbuildSettings = {")
    pbx.append("\t\t\t\tARCHS = \"$(ARCHS_STANDARD)\";")
    pbx.append("\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;")
    pbx.append("\t\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;")
    pbx.append("\t\t\t\tCODE_SIGNING_ALLOWED = NO;")
    pbx.append("\t\t\t\tCODE_SIGNING_REQUIRED = NO;")
    pbx.append("\t\t\t\tINFOPLIST_FILE = build/Info-watchOS.plist;")
    pbx.append("\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.marcin.tamagoshi.watchkitapp;")
    pbx.append("\t\t\t\tPRODUCT_NAME = TamagoshiWatch;")
    pbx.append("\t\t\t\tSDKROOT = watchos;")
    pbx.append("\t\t\t\tSKIP_INSTALL = YES;")
    pbx.append("\t\t\t\tTARGETED_DEVICE_FAMILY = \"4\";")
    pbx.append("\t\t\t\tWATCHOS_DEPLOYMENT_TARGET = 8.0;")
    pbx.append("\t\t\t};")
    pbx.append("\t\t\tname = Release;")
    pbx.append("\t\t};")
    pbx.append("/* End XCBuildConfiguration section */")

    pbx.append("\n/* Begin XCConfigurationList section */")
    pbx.append(f"\t\t{proj_config_list_id} /* Build configuration list for PBXProject */ = {{")
    pbx.append("\t\t\tisa = XCConfigurationList;")
    pbx.append("\t\t\tbuildConfigurations = (")
    pbx.append(f"\t\t\t\t{proj_debug_cfg_id} /* Debug */,")
    pbx.append(f"\t\t\t\t{proj_release_cfg_id} /* Release */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\tdefaultConfigurationIsVisible = 0;")
    pbx.append("\t\t\tdefaultConfigurationName = Release;")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{host_config_list_id} /* Build configuration list for PBXNativeTarget \"TamagoshiHost\" */ = {{")
    pbx.append("\t\t\tisa = XCConfigurationList;")
    pbx.append("\t\t\tbuildConfigurations = (")
    pbx.append(f"\t\t\t\t{host_debug_cfg_id} /* Debug */,")
    pbx.append(f"\t\t\t\t{host_release_cfg_id} /* Release */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\tdefaultConfigurationIsVisible = 0;")
    pbx.append("\t\t\tdefaultConfigurationName = Release;")
    pbx.append("\t\t};")

    pbx.append(f"\t\t{watch_config_list_id} /* Build configuration list for PBXNativeTarget \"TamagoshiWatch\" */ = {{")
    pbx.append("\t\t\tisa = XCConfigurationList;")
    pbx.append("\t\t\tbuildConfigurations = (")
    pbx.append(f"\t\t\t\t{watch_debug_cfg_id} /* Debug */,")
    pbx.append(f"\t\t\t\t{watch_release_cfg_id} /* Release */,")
    pbx.append("\t\t\t);")
    pbx.append("\t\t\tdefaultConfigurationIsVisible = 0;")
    pbx.append("\t\t\tdefaultConfigurationName = Release;")
    pbx.append("\t\t};")
    pbx.append("/* End XCConfigurationList section */")

    pbx.append("\t};")
    pbx.append(f"\trootObject = {proj_id} /* Project object */;")
    pbx.append("}")

    (proj_dir / "project.pbxproj").write_text("\n".join(pbx) + "\n", encoding="utf-8")
    print("Generated TamagoshiAW3.xcodeproj/project.pbxproj and Info.plists successfully.")


def main():
    generate_plists()
    generate_pbxproj()


if __name__ == "__main__":
    main()
