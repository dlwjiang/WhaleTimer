#!/usr/bin/env python3
"""Rebuild the dependency-free Xcode project after adding Swift/resource files."""
from pathlib import Path
import hashlib
import json

root = Path(__file__).resolve().parents[1]
app = root / "Banke"
shared = root / "BankeShared"
widgets = root / "BankeWidgets"

def uid(name):
    return hashlib.sha1(name.encode()).hexdigest()[:24].upper()

def quoted(value):
    return json.dumps(str(value), ensure_ascii=False)

def write_json(path, data):
    path.write_text(json.dumps(data, indent=2) + "\n")

catalog = app / "Assets.xcassets"
write_json(catalog / "Contents.json", {"info": {"author": "xcode", "version": 1}})
write_json(catalog / "AppIcon.appiconset" / "Contents.json", {
    "images": [{"filename": "icon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
    "info": {"author": "xcode", "version": 1}
})

from make_effects import main as make_effects
make_effects()

core_sources = sorted((app / "Core").glob("*.swift"))
shared_sources = sorted(shared.rglob("*.swift"))
app_sources = sorted(app.rglob("*.swift")) + shared_sources
widget_sources = sorted(widgets.rglob("*.swift")) + core_sources + shared_sources

app_resources = [
    catalog,
    app / "completion.wav",
    app / "PrivacyInfo.xcprivacy",
    app / "Localizable.xcstrings",
    app / "InfoPlist.xcstrings",
    app / "Audio",
    app / "Fonts",
]
widget_resources = [
    widgets / "WidgetAssets.xcassets",
    app / "Fonts",
    app / "PrivacyInfo.xcprivacy",
    app / "Localizable.xcstrings",
]
test_sources = sorted((root / "PurchaseTests").glob("*.swift"))
test_resources = [root / "Commerce" / "Companions.storekit"]

entitlements_files = [
    app / "Banke.entitlements",
    widgets / "BankeWidgets.entitlements",
]

all_file_refs = []
seen = set()
for path in app_sources + app_resources + widget_sources + widget_resources + test_sources + test_resources + entitlements_files:
    rel = path.relative_to(root).as_posix()
    if rel not in seen:
        seen.add(rel)
        all_file_refs.append(path)

objects = []
def obj(name, body):
    objects.append(f"{uid(name)} = {{ {body} }};")

def filetype_for(path):
    if path.suffix == ".swift":
        return "sourcecode.swift"
    if path.is_dir() and path.name in ("Audio", "Fonts"):
        return "folder"
    if path.suffix == ".xcstrings":
        return "text.json.xcstrings"
    if path.suffix == ".xcassets":
        return "folder.assetcatalog"
    if path.suffix == ".wav":
        return "audio.wav"
    if path.suffix == ".storekit":
        return "text"
    if path.suffix == ".entitlements":
        return "text.plist.entitlements"
    return "text.xml"

for path in all_file_refs:
    rel = path.relative_to(root).as_posix()
    obj(rel, f"isa = PBXFileReference; lastKnownFileType = {filetype_for(path)}; path = {quoted(rel)}; sourceTree = SOURCE_ROOT;")

def make_build_files(prefix, paths):
    ids = []
    for path in paths:
        rel = path.relative_to(root).as_posix()
        key = f"build:{prefix}:{rel}"
        obj(key, f"isa = PBXBuildFile; fileRef = {uid(rel)};")
        ids.append(uid(key))
    return ids

obj("product", 'isa = PBXFileReference; explicitFileType = wrapper.application; path = Banke.app; sourceTree = BUILT_PRODUCTS_DIR;')
obj("widgetproduct", 'isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; path = BankeWidgets.appex; sourceTree = BUILT_PRODUCTS_DIR;')
obj("testproduct", 'isa = PBXFileReference; explicitFileType = wrapper.cfbundle; path = BankePurchaseTests.xctest; sourceTree = BUILT_PRODUCTS_DIR;')

obj("build:embed:widget", f'isa = PBXBuildFile; fileRef = {uid("widgetproduct")}; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }};')

children = ",".join(uid(p.relative_to(root).as_posix()) for p in all_file_refs)
obj("root", f'isa = PBXGroup; children = ({children},{uid("products")}); sourceTree = "<group>";')
obj("products", f'isa = PBXGroup; children = ({uid("product")},{uid("widgetproduct")},{uid("testproduct")}); name = Products; sourceTree = "<group>";')

phases = [
    ("sources", "PBXSourcesBuildPhase", make_build_files("app", app_sources)),
    ("resources", "PBXResourcesBuildPhase", make_build_files("appres", app_resources)),
    ("frameworks", "PBXFrameworksBuildPhase", []),
    ("widgetsources", "PBXSourcesBuildPhase", make_build_files("widget", widget_sources)),
    ("widgetresources", "PBXResourcesBuildPhase", make_build_files("widgetres", widget_resources)),
    ("widgetframeworks", "PBXFrameworksBuildPhase", []),
    ("testsources", "PBXSourcesBuildPhase", make_build_files("test", test_sources)),
    ("testresources", "PBXResourcesBuildPhase", make_build_files("testres", test_resources)),
    ("testframeworks", "PBXFrameworksBuildPhase", []),
]
for name, isa, file_ids in phases:
    files = ",".join(file_ids)
    obj(name, f"isa = {isa}; buildActionMask = 2147483647; files = ({files}); runOnlyForDeploymentPostprocessing = 0;")

obj(
    "embedwidgets",
    f'isa = PBXCopyFilesBuildPhase; buildActionMask = 2147483647; dstPath = ""; dstSubfolderSpec = 13; files = ({uid("build:embed:widget")}); name = "Embed Foundation Extensions"; runOnlyForDeploymentPostprocessing = 0;'
)

common = {
    "SDKROOT": "iphoneos",
    "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
    "SWIFT_VERSION": "5.0",
    "CLANG_ENABLE_MODULES": "YES",
    "TARGETED_DEVICE_FAMILY": "1,2",
    "PRODUCT_BUNDLE_IDENTIFIER": "app.banke.timer",
    "PRODUCT_NAME": "Banke",
    "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_FILE": "Banke/Info.plist",
    "INFOPLIST_KEY_CFBundleDisplayName": json.loads((root / "Localization/app-names.json").read_text())["en"],
    "INFOPLIST_KEY_ITSAppUsesNonExemptEncryption": "NO",
    "INFOPLIST_KEY_LSApplicationCategoryType": "public.app-category.productivity",
    "INFOPLIST_KEY_NSSupportsLiveActivities": "YES",
    "INFOPLIST_KEY_NSSupportsLiveActivitiesFrequentUpdates": "NO",
    "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES",
    "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents": "YES",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight",
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "CODE_SIGN_ENTITLEMENTS": "Banke/Banke.entitlements",
    "CURRENT_PROJECT_VERSION": "1",
    "MARKETING_VERSION": "1.2.1",
    "DEVELOPMENT_TEAM": "C32ACPK9X6",
    "CODE_SIGN_STYLE": "Automatic",
    "COPY_PHASE_STRIP": "NO",
    "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator",
    "SUPPORTS_MACCATALYST": "NO",
    "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @executable_path/Frameworks",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
}

for owner in ("project", "target", "widgettarget", "testtarget"):
    for config in ("Debug", "Release"):
        settings = dict(common) if owner != "project" else {}
        if owner != "project":
            settings["SWIFT_OPTIMIZATION_LEVEL"] = "-Onone" if config == "Debug" else "-O"
            if config == "Debug":
                settings["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = "DEBUG"
                settings["ENABLE_TESTABILITY"] = "YES"
        if owner == "widgettarget":
            settings = {
                k: v for k, v in settings.items()
                if not k.startswith("INFOPLIST_KEY_") and k not in ("ASSETCATALOG_COMPILER_APPICON_NAME", "INFOPLIST_FILE", "CODE_SIGN_ENTITLEMENTS")
            }
            settings.update({
                "PRODUCT_BUNDLE_IDENTIFIER": "app.banke.timer.widgets",
                "PRODUCT_NAME": "BankeWidgets",
                "INFOPLIST_FILE": "BankeWidgets/Info.plist",
                "INFOPLIST_KEY_CFBundleDisplayName": json.loads((root / "Localization/app-names.json").read_text())["en"],
                "INFOPLIST_KEY_NSHumanReadableCopyright": "",
                "CODE_SIGN_ENTITLEMENTS": "BankeWidgets/BankeWidgets.entitlements",
                "SKIP_INSTALL": "YES",
                "APPLICATION_EXTENSION_API_ONLY": "YES",
                "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks",
            })
        elif owner == "testtarget":
            settings = {
                k: v for k, v in settings.items()
                if not k.startswith("INFOPLIST_KEY_") and k not in ("ASSETCATALOG_COMPILER_APPICON_NAME", "INFOPLIST_FILE", "CODE_SIGN_ENTITLEMENTS")
            }
            settings.update({
                "PRODUCT_BUNDLE_IDENTIFIER": "app.banke.timer.purchase-tests",
                "PRODUCT_NAME": "BankePurchaseTests",
                "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/Banke.app/Banke",
                "BUNDLE_LOADER": "$(TEST_HOST)",
                "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @executable_path/Frameworks @loader_path/Frameworks",
            })
        body = " ".join(f"{k} = {quoted(v)};" for k, v in settings.items())
        obj(owner + config, f"isa = XCBuildConfiguration; buildSettings = {{ {body} }}; name = {config};")
    obj(owner + "configs", f'isa = XCConfigurationList; buildConfigurations = ({uid(owner + "Debug")},{uid(owner + "Release")}); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')

obj("widgettarget", f'isa = PBXNativeTarget; buildConfigurationList = {uid("widgettargetconfigs")}; buildPhases = ({uid("widgetsources")},{uid("widgetframeworks")},{uid("widgetresources")}); buildRules = (); dependencies = (); name = BankeWidgets; productName = BankeWidgets; productReference = {uid("widgetproduct")}; productType = "com.apple.product-type.app-extension";')
obj("widgetproxy", f'isa = PBXContainerItemProxy; containerPortal = {uid("project")}; proxyType = 1; remoteGlobalIDString = {uid("widgettarget")}; remoteInfo = BankeWidgets;')
obj("widgetdependency", f'isa = PBXTargetDependency; target = {uid("widgettarget")}; targetProxy = {uid("widgetproxy")};')

obj("target", f'isa = PBXNativeTarget; buildConfigurationList = {uid("targetconfigs")}; buildPhases = ({uid("sources")},{uid("frameworks")},{uid("resources")},{uid("embedwidgets")}); buildRules = (); dependencies = ({uid("widgetdependency")}); name = Banke; productName = Banke; productReference = {uid("product")}; productType = "com.apple.product-type.application";')
obj("testproxy", f'isa = PBXContainerItemProxy; containerPortal = {uid("project")}; proxyType = 1; remoteGlobalIDString = {uid("target")}; remoteInfo = Banke;')
obj("testdependency", f'isa = PBXTargetDependency; target = {uid("target")}; targetProxy = {uid("testproxy")};')
obj("testtarget", f'isa = PBXNativeTarget; buildConfigurationList = {uid("testtargetconfigs")}; buildPhases = ({uid("testsources")},{uid("testframeworks")},{uid("testresources")}); buildRules = (); dependencies = ({uid("testdependency")}); name = BankePurchaseTests; productName = BankePurchaseTests; productReference = {uid("testproduct")}; productType = "com.apple.product-type.bundle.unit-test";')

obj("project", f'isa = PBXProject; attributes = {{ LastUpgradeCheck = 2710; }}; buildConfigurationList = {uid("projectconfigs")}; compatibilityVersion = "Xcode 14.0"; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, ja, ko, "zh-Hans", "zh-Hant", es, "pt-BR", fr, de, Base); mainGroup = {uid("root")}; productRefGroup = {uid("products")}; projectDirPath = ""; projectRoot = ""; targets = ({uid("target")},{uid("widgettarget")},{uid("testtarget")});')

project = root / "Banke.xcodeproj"
project.mkdir(exist_ok=True)
(project / "project.pbxproj").write_text("// !$*UTF8*$!\n{ archiveVersion = 1; classes = {}; objectVersion = 56; objects = {\n" + "\n".join(objects) + f"\n}}; rootObject = {uid('project')}; }}\n")

schemes = project / "xcshareddata" / "xcschemes"
schemes.mkdir(parents=True, exist_ok=True)
(schemes / "Banke.xcscheme").write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2710" version="1.3">
 <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid('target')}" BuildableName="Banke.app" BlueprintName="Banke" ReferencedContainer="container:Banke.xcodeproj"/></BuildActionEntry></BuildActionEntries></BuildAction>
 <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid('target')}" BuildableName="Banke.app" BlueprintName="Banke" ReferencedContainer="container:Banke.xcodeproj"/></BuildableProductRunnable></LaunchAction>
 <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"/>
 <AnalyzeAction buildConfiguration="Debug"/>
 <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''')
print(f"Generated {project} with {len(app_sources)} app Swift files, {len(widget_sources)} widget Swift files, and {len(app_resources)} app resources")

# Local purchases are explicit opt-in; the normal scheme uses App Store products.
base_scheme = (schemes / "Banke.xcscheme").read_text()
test_action = f''' <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables><TestableReference skipped="NO" parallelizable="NO"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid('testtarget')}" BuildableName="BankePurchaseTests.xctest" BlueprintName="BankePurchaseTests" ReferencedContainer="container:Banke.xcodeproj"/></TestableReference></Testables></TestAction>'''
base_scheme = base_scheme.replace(" <LaunchAction", test_action + "\n <LaunchAction")
local_scheme = base_scheme.replace("</LaunchAction>", '<StoreKitConfigurationFileReference identifier="../../Commerce/Companions.storekit"/></LaunchAction>').replace("</TestAction>", '<StoreKitConfigurationFileReference identifier="../../Commerce/Companions.storekit"/></TestAction>')
(schemes / "BankeStoreKit.xcscheme").write_text(local_scheme)
