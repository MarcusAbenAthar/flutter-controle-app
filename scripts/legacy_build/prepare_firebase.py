#!/usr/bin/env python3
"""Build manual v7+: merge dos AndroidManifest.xml dos AARs no manifesto
do app + geração dos recursos do google-services.json (equivalente ao
plugin com.google.gms.google-services, que não roda neste ambiente).

Uso: prepare_firebase.py <work_dir>
Espera em <work_dir>/aar/*/AndroidManifest.xml os manifestos extraídos.
Gera <work_dir>/AndroidManifest.xml e <work_dir>/googleservices-res/values/values.xml
"""
import glob, json, os, sys
import xml.etree.ElementTree as ET

AND = 'http://schemas.android.com/apk/res/android'
TOOLS = 'http://schemas.android.com/tools'
ET.register_namespace('android', AND)
ET.register_namespace('tools', TOOLS)
APP_ID = 'br.com.marcusaben.controle'
PROJ = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
work = sys.argv[1]

def aname(el):
    return el.get(f'{{{AND}}}name')

def clean(el):
    for k in list(el.attrib):
        if k.startswith(f'{{{TOOLS}}}'):
            del el.attrib[k]
        elif isinstance(el.attrib[k], str):
            el.attrib[k] = el.attrib[k].replace('${applicationId}', APP_ID)
    for child in el:
        clean(child)
    return el

app_tree = ET.parse(os.path.join(PROJ, 'android/app/src/main/AndroidManifest.xml'))
root = app_tree.getroot()
root.set('package', APP_ID)
app_el = root.find('application')
app_el.set(f'{{{AND}}}name', 'android.app.Application')
app_el.set(f'{{{AND}}}extractNativeLibs', 'false')

def child_key(el):
    # intent-filter não tem android:name: dedup pelo conteúdo serializado
    if aname(el) is not None:
        return (el.tag, aname(el))
    return (el.tag, ET.tostring(el, encoding='unicode'))

def merge_into(dst, src, label, added):
    """Funde src (componente duplicado de outro AAR) em dst: atributos
    ausentes + filhos (meta-data, intent-filter...) ainda não presentes.
    Sem isto, providers/serviços declarados por vários AARs (ex.:
    androidx.startup.InitializationProvider, ComponentDiscoveryService)
    perdiam os meta-data filhos das declarações seguintes."""
    for k, v in src.attrib.items():
        if k not in dst.attrib:
            dst.set(k, v)
    have = {child_key(c) for c in dst}
    for c in src:
        if child_key(c) in have:
            continue
        have.add(child_key(c))
        dst.append(clean(c))
        added.append(f'{label} += {c.tag} {aname(c)}')

seen_top = {(el.tag, aname(el)): el for el in root}
seen_app = {(el.tag, aname(el)): el for el in app_el}
queries_el = root.find('queries')
added = []
for mf in sorted(glob.glob(os.path.join(work, 'aar', '*', 'AndroidManifest.xml'))):
    try:
        lib_root = ET.parse(mf).getroot()
    except ET.ParseError as e:
        print('manifest ilegível ignorado:', mf, e); continue
    for el in lib_root:
        if el.tag == 'application':
            # atributos de <application> dos AARs (ex.: appComponentFactory
            # do androidx.core) que o app ainda não define
            for k, v in el.attrib.items():
                if k.startswith(f'{{{TOOLS}}}') or k in app_el.attrib:
                    continue
                app_el.set(k, v.replace('${applicationId}', APP_ID))
                added.append(f'application @{k.split("}")[-1]}={v}')
            for child in el:
                key = (child.tag, aname(child))
                if key in seen_app:
                    merge_into(seen_app[key], clean(child),
                               f'{child.tag} {aname(child)}', added)
                    continue
                seen_app[key] = clean(child)
                app_el.append(seen_app[key])
                added.append(f'{child.tag} {aname(child)}')
        elif el.tag == 'queries':
            if queries_el is None:
                queries_el = ET.SubElement(root, 'queries')
            have = {child_key(c) for c in queries_el}
            for c in el:
                if child_key(c) in have:
                    continue
                have.add(child_key(c))
                queries_el.append(clean(c))
                added.append(f'queries += {c.tag} {aname(c)}')
        elif el.tag == 'uses-sdk':
            continue  # min/target vêm do aapt2 link
        else:
            key = (el.tag, aname(el))
            if key in seen_top:
                merge_into(seen_top[key], clean(el),
                           f'{el.tag} {aname(el)}', added)
                continue
            seen_top[key] = clean(el)
            root.insert(0, seen_top[key])
            added.append(f'{el.tag} {aname(el)}')
# INTERNET é obrigatória para Firestore/Auth (não vem em nenhum AAR)
if ('uses-permission', 'android.permission.INTERNET') not in seen_top:
    perm = ET.Element('uses-permission', {f'{{{AND}}}name': 'android.permission.INTERNET'})
    root.insert(0, perm); added.append('uses-permission INTERNET')
print('componentes/permissões mesclados:')
for a in added: print('  +', a)
app_tree.write(os.path.join(work, 'AndroidManifest.xml'), encoding='utf-8', xml_declaration=True)

# --- recursos do google-services.json ---
gs = json.load(open(os.path.join(PROJ, 'android/app/google-services.json')))
info = gs['project_info']
client = next(c for c in gs['client']
              if c['client_info']['android_client_info']['package_name'] == APP_ID)
values = {
    'google_app_id': client['client_info']['mobilesdk_app_id'],
    'gcm_defaultSenderId': info['project_number'],
    'google_api_key': client['api_key'][0]['current_key'],
    'google_crash_reporting_api_key': client['api_key'][0]['current_key'],
    'project_id': info['project_id'],
}
if info.get('firebase_url'):
    values['firebase_database_url'] = info['firebase_url']
if info.get('storage_bucket'):
    values['google_storage_bucket'] = info['storage_bucket']
for oauth in client.get('oauth_client', []):
    if oauth.get('client_type') == 3:
        values['default_web_client_id'] = oauth['client_id']
res_dir = os.path.join(work, 'googleservices-res', 'values')
os.makedirs(res_dir, exist_ok=True)
lines = ['<?xml version="1.0" encoding="utf-8"?>', '<resources>']
for k, v in values.items():
    lines.append(f'    <string name="{k}" translatable="false">{v}</string>')
lines.append('</resources>')
open(os.path.join(res_dir, 'values.xml'), 'w').write('\n'.join(lines) + '\n')
print('google-services values:', ', '.join(values))
