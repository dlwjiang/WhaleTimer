#!/usr/bin/env python3
"""Check localization/commerce completeness and decodability of the shipped audio."""
from pathlib import Path
import argparse, hashlib, json, re, struct, subprocess, sys
ROOT=Path(__file__).resolve().parents[1]
LANGS={'en','ja','ko','zh-Hans','zh-Hant','es','pt-BR','fr','de'}
CHARS=['mochi','pip','pebble','jun','bean','maple','luna','atlas','wisp','nova','orbit','comet']
COMPANIONS=CHARS+['maris','wick','cove']
CUES=['go','pause','resume','reset','focusComplete','breakComplete','1','2','3','4','5','greeting','poke']

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--allow-incomplete',action='store_true');parser.add_argument('--decode',action='store_true')
    parser.add_argument('--audio-root',type=Path,default=ROOT/'Banke/Audio/Voices')
    args=parser.parse_args()
    errors=[]
    catalog=json.loads((ROOT/'Banke/Localizable.xcstrings').read_text())['strings']
    # Catch missing keys used by direct SwiftUI/WidgetKit/AppIntents labels across
    # the main app, shared intents, and widget extension.
    literal_label = re.compile(r'\b(?:Text|Button|Toggle|Label|Section|Picker|ProgressView|TextField|alert|confirmationDialog|accessibilityLabel|accessibilityHint|navigationTitle|configurationDisplayName|displayName|description|IntentDescription|L10n\.text)\("([^"\\]*)"')
    intent_resource = re.compile(r'(?:LocalizedStringResource\s*=\s*|shortTitle:\s*|@Parameter\(title:\s*|TypeDisplayRepresentation\(name:\s*)"([^"\\]*)"')
    for folder in ('Banke', 'BankeShared', 'BankeWidgets'):
        for source in (ROOT / folder).rglob('*.swift'):
            text = source.read_text()
            for key in literal_label.findall(text) + intent_resource.findall(text):
                if key and key not in catalog:
                    errors.append(f'Missing UI localization key in {source.name}: {key}')
    for key,value in catalog.items():
        localizations=value.get('localizations',{})
        if set(localizations)!=LANGS:errors.append(f'Locales missing for {key}')
        for lang,item in localizations.items():
            if not item['stringUnit']['value'].strip():errors.append(f'Empty {key}: {lang}')
    names=json.loads((ROOT/'Localization/app-names.json').read_text())
    info=json.loads((ROOT/'Banke/InfoPlist.xcstrings').read_text())['strings']
    if set(names)!=LANGS:errors.append('App names must cover all nine locales')
    for lang,name in names.items():
        for key,table in [('app.name',catalog),('CFBundleDisplayName',info),('CFBundleName',info)]:
            if table.get(key,{}).get('localizations',{}).get(lang,{}).get('stringUnit',{}).get('value')!=name:
                errors.append(f'App title mismatch: {key}/{lang}')
    commerce=json.loads((ROOT/'Commerce/Companions.storekit').read_text())
    expected_locales={'en_US','ja','ko','zh_CN','zh_TW','es_ES','pt_BR','fr_FR','de_DE'}
    ids={f'app.banke.companions.{pack}.v1' for pack in ['midnightCafe','moonlightAcademy','orbitalNightShift','dawnPatrol','collection']}
    if {p['productID'] for p in commerce['products']}!=ids or len(commerce['products'])!=len(ids):
        errors.append('Missing, duplicate or unexpected StoreKit product')
    for product in commerce['products']:
        if {x['locale'] for x in product['localizations']}!=expected_locales:errors.append(f'Commerce locales missing: {product["productID"]}')
    # Confirm active runtime Duo rooms and sprites match their inspected sources.
    assets=ROOT/'Banke/Assets.xcassets'
    layers=json.loads((ROOT/'Design/DuoLayers/manifest.json').read_text())['assets']
    if set(layers)!=set(COMPANIONS)|{f'room-{r}' for r in ['window','study','river','cafe','academy','orbit','harbor']}:
        errors.append('Duo layers must cover all fifteen companions and seven shared rooms')
    for name,entry in layers.items():
        room=name.startswith('room-')
        source=ROOT/'Design/DuoLayers'/entry['source']
        asset=assets/f'duo-{name if room else "sprite-"+name}.imageset'/('room.png' if room else 'poses.png')
        if not source.exists() or not asset.exists():
            errors.append(f'Missing Duo layer: {name}');continue
        data=asset.read_bytes()
        if data!=source.read_bytes() or hashlib.sha256(data).hexdigest()!=entry['sha256']:
            errors.append(f'Changed/stale Duo layer: {name}')
        if data[:8]!=b'\x89PNG\r\n\x1a\n' or len(data)<26:
            errors.append(f'Invalid Duo layer PNG: {name}');continue
        width,height=struct.unpack('>II',data[16:24])
        if [width,height]!=entry['size']:errors.append(f'Duo layer size mismatch: {name}')
        if room and width*2!=height*3:errors.append(f'Expected 3:2 Duo room: {name}')
        if not room and ((width,height)!=(1800,1200) or data[25]!=6 or entry.get('frames')!=['idle','focus','rest','happy']):
            errors.append(f'Expected four-frame RGBA companion: {name}')
    widgets=ROOT/'BankeWidgets/WidgetAssets.xcassets'
    for name in COMPANIONS:
        for prefix,filename,side in [('widget-','portrait.png',240),('widget-avatar-','avatar.png',128)]:
            for suffix in ['', '-focus', '-rest', '-happy']:
                folder=widgets/f'{prefix}{name}{suffix}.imageset'
                image=folder/filename
                if not image.exists() or not (folder/'Contents.json').exists():
                    errors.append(f'Missing widget asset: {folder.name}')
                    continue
                data=image.read_bytes()
                if (struct.unpack('>II',data[16:24])!=(side,side) or data[25]!=6
                        or json.loads((folder/'Contents.json').read_text())['images'][0].get('filename')!=filename):
                    errors.append(f'Invalid widget asset: {folder.name}')
    audio=args.audio_root
    manifest_path=audio/'manifest.json'
    if not manifest_path.exists():
        manifest_path=ROOT/'Verification/voices-manifest.json'
    manifest=json.loads(manifest_path.read_text())
    approved_path=ROOT/'Design/Voices/VoiceCasting/approved-choices.json'
    approved=json.loads(approved_path.read_text())
    if manifest.get('casting',{}).get('choicesSHA256')!=hashlib.sha256(approved_path.read_bytes()).hexdigest():
        errors.append('Voice bundle is not generated from the current approved casting choices')
    selected_engine=manifest.get('casting',{}).get('pipelineRevision')=='selected-engine-v2'
    if selected_engine:
        from selected_voice_contract import validate_bundle
        errors.extend(validate_bundle(audio,manifest,decode=args.decode))
    expected={f'{lang}/{character}/{cue}' for lang in LANGS-{'zh-Hant'} for character in CHARS for cue in CUES}
    missing=expected-set(manifest['clips'])
    unexpected=set(manifest['clips'])-expected
    if unexpected:errors.append(f'Unexpected voice clips: {sorted(unexpected)}')
    voice_lines=json.loads((ROOT/'Localization/voice-lines.json').read_text())
    for key,entry in manifest['clips'].items():
        if key not in expected:continue
        language,character,cue=key.split('/')
        if entry['text']!=voice_lines[language][character if cue=='greeting' else cue]:
            errors.append(f'Speech/caption mismatch: {key}')
        path=audio/f'{key}.m4a'
        if not path.exists() or path.stat().st_size!=entry['bytes']:errors.append(f'Missing/changed audio: {key}');continue
        selected=approved['selectedVoices'][character]
        reference=ROOT/'Design/Voices/ApprovedProduction'/character/'reference.wav'
        if entry.get('castingVoice')!=selected['voice'] or entry.get('auditionSHA256')!=selected['sha256']:
            errors.append(f'Unapproved voice identity: {key}')
        if not selected_engine and (not reference.exists() or entry.get('referenceSHA256')!=hashlib.sha256(reference.read_bytes()).hexdigest()):
            errors.append(f'Unapproved voice reference: {key}')
        if entry.get('audioSHA256')!=hashlib.sha256(path.read_bytes()).hexdigest():
            errors.append(f'Voice content hash mismatch: {key}')
        if cue.isdigit() and entry.get('method') not in ({'natural-countdown-v2','contextual-number-v2'} if selected_engine else {'context-countdown-v1'}):errors.append(f'Unverified isolated digit: {key}')
        if args.decode:
            info=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries','format=duration:stream=codec_name,sample_rate,channels','-of','json',str(path)]))
            stream=info['streams'][0];duration=float(info['format']['duration'])
            if stream['codec_name']!='aac' or stream['sample_rate']!='24000' or stream['channels']!=1:errors.append(f'Wrong audio format: {key}')
            if duration<=.1 or duration>12:errors.append(f'Unexpected duration: {key} = {duration}')
            if key.split('/')[-1].isdigit() and duration>.9:errors.append(f'Digit exceeds one beat: {key} = {duration}')
            if subprocess.run(['ffmpeg','-v','error','-i',str(path),'-f','null','-'],capture_output=True).returncode:errors.append(f'Cannot decode: {key}')
    print(f'{len(catalog)} translation keys × 9 languages; {len(commerce["products"])} products × 9 languages; {len(expected)-len(missing)}/{len(expected)} voice clips.')
    if missing:print(f'{len(missing)} voice clips remain missing.')
    for error in errors:print(error)
    if errors or (missing and not args.allow_incomplete):sys.exit(1)
    if missing:print('Partial check only: not a release-complete voice bundle.')
if __name__=='__main__':main()
