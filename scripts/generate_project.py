#!/usr/bin/env python3
"""Regenerate the included Xcode project using only Python's standard library."""
from pathlib import Path
import hashlib, json, plistlib, os
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
objects = {}
def uid(key): return hashlib.sha256(key.encode()).hexdigest()[:24].upper()
def obj(key, **fields):
    identity = uid(key); objects[identity] = fields; return identity
def quote(value): return json.dumps(str(value))
def encode(value, depth=0):
    if isinstance(value, dict): return '{\n' + ''.join('  '*(depth+1)+str(k)+' = '+encode(v,depth+1)+';\n' for k,v in value.items())+'  '*depth+'}'
    if isinstance(value, list): return '( '+', '.join(encode(v,depth+1) for v in value)+' )'
    return quote(value)
def plist(path, data): (ROOT/path).write_bytes(plistlib.dumps(data))

config_file = obj('config-file',isa='PBXFileReference',lastKnownFileType='text.xcconfig',path='Config/Local.xcconfig',sourceTree='<group>')
file_refs = []
def file(path, kind):
    identity = obj('file:'+path,isa='PBXFileReference',lastKnownFileType=kind,path=path,sourceTree='<group>'); file_refs.append(identity); return identity
sources = {str(p.relative_to(ROOT)):file(str(p.relative_to(ROOT)),'sourcecode.swift') for folder in ['Core','Capture','App','Broadcast','Tests'] for p in sorted((ROOT/folder).rglob('*.swift'))}
resources = {p:file(p,k) for p,k in [('Resources/Assets.xcassets','folder.assetcatalog'),('Resources/heroes.json','text.json'),('Resources/hero-library.json','text.json'),('Resources/Offline','folder'),('Resources/bear_phrase_library.json','text.json'),('Resources/frost_pulse.m4a','audio.m4a'),('Resources/PrivacyInfo.xcprivacy','text.xml')]}
products = {}
for name, ext, kind in [('BattleBear','app','wrapper.application'),('BattleBearBroadcast','appex','wrapper.app-extension'),('BattleBearTests','xctest','wrapper.cfbundle')]:
    products[name] = obj('product:'+name,isa='PBXFileReference',explicitFileType=kind,path=name+'.'+ext,sourceTree='BUILT_PRODUCTS_DIR',includeInIndex='0')

def configurations(name, settings):
    configs=[]
    for variant in ['Debug','Release']:
        data=dict(settings)
        data['SWIFT_OPTIMIZATION_LEVEL']='-Onone' if variant=='Debug' else '-O'
        data['DEBUG_INFORMATION_FORMAT']='dwarf' if variant=='Debug' else 'dwarf-with-dsym'
        if variant=='Debug':
            data['SWIFT_ACTIVE_COMPILATION_CONDITIONS']='DEBUG $(inherited)'
            data['ONLY_ACTIVE_ARCH']='YES'
        configs.append(obj('config:'+name+variant,isa='XCBuildConfiguration',baseConfigurationReference=config_file,buildSettings=data,name=variant))
    return obj('configlist:'+name,isa='XCConfigurationList',buildConfigurations=configs,defaultConfigurationIsVisible='0',defaultConfigurationName='Release')

project_config=configurations('project',{'IPHONEOS_DEPLOYMENT_TARGET':'17.0','SDKROOT':'iphoneos','SWIFT_VERSION':'5.0','CLANG_ENABLE_MODULES':'YES','CLANG_ENABLE_OBJC_ARC':'YES','ENABLE_TESTABILITY':'YES','GCC_C_LANGUAGE_STANDARD':'gnu17','SWIFT_EMIT_LOC_STRINGS':'YES'})
target_ids={name:uid('target:'+name) for name in products}
package_ref=obj('core-package',isa='XCLocalSwiftPackageReference',relativePath='CoreV6')
def dependency(parent,child):
    proxy=obj('proxy:'+parent+child,isa='PBXContainerItemProxy',containerPortal=uid('project'),proxyType='1',remoteGlobalIDString=target_ids[child],remoteInfo=child)
    return obj('dependency:'+parent+child,isa='PBXTargetDependency',target=target_ids[child],targetProxy=proxy)
for name in products:
    is_ext=name=='BattleBearBroadcast'; is_test=name=='BattleBearTests'
    paths=[p for p in sources if p.startswith('Tests/')] if is_test else [p for p in sources if p.startswith(('Core/','Capture/', 'Broadcast/' if is_ext else 'App/'))]
    builds=[obj('build:'+name+p,isa='PBXBuildFile',fileRef=sources[p]) for p in paths]
    src=obj('sources:'+name,isa='PBXSourcesBuildPhase',buildActionMask='2147483647',files=builds,runOnlyForDeploymentPostprocessing='0')
    package_product=obj('core-product:'+name,isa='XCSwiftPackageProductDependency',package=package_ref,productName='BattleBearCore')
    package_build=obj('core-build:'+name,isa='PBXBuildFile',productRef=package_product)
    framework=obj('frameworks:'+name,isa='PBXFrameworksBuildPhase',buildActionMask='2147483647',files=[package_build],runOnlyForDeploymentPostprocessing='0')
    resfiles=[] if is_ext or is_test else [obj('res:'+p,isa='PBXBuildFile',fileRef=r) for p,r in resources.items()]
    res=obj('resources:'+name,isa='PBXResourcesBuildPhase',buildActionMask='2147483647',files=resfiles,runOnlyForDeploymentPostprocessing='0')
    phases=[src,framework,res]; deps=[]
    settings={'PRODUCT_NAME':'$(TARGET_NAME)','TARGETED_DEVICE_FAMILY':'1,2','CODE_SIGN_STYLE':'Automatic','CURRENT_PROJECT_VERSION':'7','MARKETING_VERSION':'0.3.0','LD_RUNPATH_SEARCH_PATHS':['$(inherited)','@executable_path/Frameworks'],'SUPPORTED_PLATFORMS':'iphoneos iphonesimulator','SUPPORTS_MACCATALYST':'NO','GENERATE_INFOPLIST_FILE':'NO'}
    if is_test:
        settings.update({'PRODUCT_BUNDLE_IDENTIFIER':'$(BUNDLE_ID_PREFIX).tests','GENERATE_INFOPLIST_FILE':'YES','TEST_HOST':'$(BUILT_PRODUCTS_DIR)/BattleBear.app/BattleBear','BUNDLE_LOADER':'$(TEST_HOST)'})
        deps=[dependency(name,'BattleBear')]
    elif is_ext:
        settings.update({'PRODUCT_BUNDLE_IDENTIFIER':'$(BUNDLE_ID_PREFIX).broadcast','INFOPLIST_FILE':'Config/Broadcast-Info.plist','CODE_SIGN_ENTITLEMENTS':'Config/Broadcast.entitlements','APPLICATION_EXTENSION_API_ONLY':'YES','SKIP_INSTALL':'YES'})
    else:
        settings.update({'PRODUCT_BUNDLE_IDENTIFIER':'$(BUNDLE_ID_PREFIX)','INFOPLIST_FILE':'Config/App-Info.plist','CODE_SIGN_ENTITLEMENTS':'Config/App.entitlements','ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon'})
        embedfile=obj('embed-file',isa='PBXBuildFile',fileRef=products['BattleBearBroadcast'],settings={'ATTRIBUTES':['RemoveHeadersOnCopy']})
        phases.append(obj('embed',isa='PBXCopyFilesBuildPhase',buildActionMask='2147483647',dstPath='',dstSubfolderSpec='13',files=[embedfile],name='Embed App Extensions',runOnlyForDeploymentPostprocessing='0'))
        deps=[dependency(name,'BattleBearBroadcast')]
    if os.environ.get('IOS_MANUAL_SIGNING') == '1' and not is_test:
        settings.update({'CODE_SIGN_STYLE':'Manual','CODE_SIGN_IDENTITY':'Apple Distribution',
                         'PROVISIONING_PROFILE_SPECIFIER':os.environ['IOS_BROADCAST_PROFILE_UUID' if is_ext else 'IOS_APP_PROFILE_UUID']})
    obj('target:'+name,isa='PBXNativeTarget',buildConfigurationList=configurations(name,settings),buildPhases=phases,buildRules=[],dependencies=deps,packageProductDependencies=[package_product],name=name,productName=name,productReference=products[name],productType='com.apple.product-type.bundle.unit-test' if is_test else 'com.apple.product-type.app-extension' if is_ext else 'com.apple.product-type.application')
products_group=obj('products-group',isa='PBXGroup',children=list(products.values()),name='Products',sourceTree='<group>')
main_group=obj('main-group',isa='PBXGroup',children=file_refs+[config_file,products_group],sourceTree='<group>')
obj('project',isa='PBXProject',attributes={'BuildIndependentTargetsInParallel':'1','LastUpgradeCheck':'1600'},buildConfigurationList=project_config,compatibilityVersion='Xcode 14.0',developmentRegion='en',hasScannedForEncodings='0',knownRegions=['en','Base'],mainGroup=main_group,productRefGroup=products_group,projectDirPath='',projectRoot='',packageReferences=[package_ref],targets=list(target_ids.values()))
project=ROOT/'BattleBear.xcodeproj';project.mkdir(exist_ok=True)
(project/'project.pbxproj').write_text('// !$*UTF8*$!\n'+encode({'archiveVersion':'1','classes':{},'objectVersion':'56','objects':objects,'rootObject':uid('project')})+'\n')

scheme=ET.Element('Scheme',{'LastUpgradeVersion':'1600','version':'1.7'})
build=ET.SubElement(scheme,'BuildAction',{'parallelizeBuildables':'YES','buildImplicitDependencies':'YES'})
entries=ET.SubElement(build,'BuildActionEntries')
def ref(parent,name): ET.SubElement(parent,'BuildableReference',{'BuildableIdentifier':'primary','BlueprintIdentifier':target_ids[name],'BuildableName':name+('.xctest' if name.endswith('Tests') else '.app'),'BlueprintName':name,'ReferencedContainer':'container:BattleBear.xcodeproj'})
entry=ET.SubElement(entries,'BuildActionEntry',{'buildForTesting':'YES','buildForRunning':'YES','buildForProfiling':'YES','buildForArchiving':'YES','buildForAnalyzing':'YES'});ref(entry,'BattleBear')
test=ET.SubElement(scheme,'TestAction',{'buildConfiguration':'Debug','selectedDebuggerIdentifier':'Xcode.DebuggerFoundation.Debugger.LLDB','selectedLauncherIdentifier':'Xcode.IDEFoundation.Launcher.LLDB','shouldUseLaunchSchemeArgsEnv':'YES'})
tests=ET.SubElement(test,'Testables');testable=ET.SubElement(tests,'TestableReference',{'skipped':'NO'});ref(testable,'BattleBearTests')
launch=ET.SubElement(scheme,'LaunchAction',{'buildConfiguration':'Debug','selectedDebuggerIdentifier':'Xcode.DebuggerFoundation.Debugger.LLDB','selectedLauncherIdentifier':'Xcode.IDEFoundation.Launcher.LLDB','launchStyle':'0','useCustomWorkingDirectory':'NO','ignoresPersistentStateOnLaunch':'NO','debugDocumentVersioning':'YES','debugServiceExtension':'internal','allowLocationSimulation':'YES'})
ref(ET.SubElement(launch,'BuildableProductRunnable',{'runnableDebuggingMode':'0'}),'BattleBear')
ET.SubElement(scheme,'AnalyzeAction',{'buildConfiguration':'Debug'})
ET.SubElement(scheme,'ArchiveAction',{'buildConfiguration':'Release','revealArchiveInOrganizer':'YES'})
scheme_dir=project/'xcshareddata/xcschemes';scheme_dir.mkdir(parents=True,exist_ok=True)
ET.ElementTree(scheme).write(scheme_dir/'BattleBear.xcscheme',encoding='UTF-8',xml_declaration=True)

base={'CFBundleDevelopmentRegion':'en','CFBundleExecutable':'$(EXECUTABLE_NAME)','CFBundleIdentifier':'$(PRODUCT_BUNDLE_IDENTIFIER)','CFBundleInfoDictionaryVersion':'6.0','CFBundleName':'$(PRODUCT_NAME)','CFBundleShortVersionString':'$(MARKETING_VERSION)','CFBundleVersion':'$(CURRENT_PROJECT_VERSION)','BattleBearAppGroup':'$(APP_GROUP_ID)'}
plist('Config/App-Info.plist',{**base,'CFBundleDisplayName':'Battle Bear','CFBundlePackageType':'APPL','LSRequiresIPhoneOS':True,'UILaunchScreen':{},'UIApplicationSceneManifest':{'UIApplicationSupportsMultipleScenes':False},'UISupportedInterfaceOrientations':['UIInterfaceOrientationPortrait'],'UISupportedInterfaceOrientations~ipad':['UIInterfaceOrientationPortrait','UIInterfaceOrientationPortraitUpsideDown','UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight']})
plist('Config/Broadcast-Info.plist',{**base,'CFBundleDisplayName':'Battle Bear Live','CFBundlePackageType':'XPC!','NSExtension':{'NSExtensionPointIdentifier':'com.apple.broadcast-services-upload','NSExtensionPrincipalClass':'$(PRODUCT_MODULE_NAME).SampleHandler','RPBroadcastProcessMode':'RPBroadcastProcessModeSampleBuffer'}})
for name in ['App','Broadcast']: plist('Config/'+name+'.entitlements',{'com.apple.security.application-groups':['$(APP_GROUP_ID)']})
plist('Resources/PrivacyInfo.xcprivacy',{'NSPrivacyTracking':False,'NSPrivacyTrackingDomains':[],'NSPrivacyCollectedDataTypes':[],'NSPrivacyAccessedAPITypes':[]})
print('Generated Xcode app, broadcast extension and XCTest target.')
