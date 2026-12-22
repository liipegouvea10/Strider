"""Prepare the iOS identity and Dart defines on the Codemagic build machine."""
import json
import os
from pathlib import Path
import re
import plistlib
from urllib.parse import urlsplit


def prepare(root, environment):
    bundle = environment.get('IOS_BUNDLE_ID', 'com.felipegouvea.strider').strip()
    if not re.fullmatch(r'[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+', bundle):
        raise ValueError('IOS_BUNDLE_ID inválido')
    project = root / 'ios/Runner.xcodeproj/project.pbxproj'
    text = project.read_text(encoding='utf-8')
    # Keep the extension and test targets under the same registered app identity.
    text = re.sub(r'(PRODUCT_BUNDLE_IDENTIFIER = )com\.example\.strider(?=[.;])',
                  lambda match: match.group(1) + bundle, text)
    project.write_text(text, encoding='utf-8')
    push_keys = [
        'FIREBASE_PROJECT_ID', 'FIREBASE_MESSAGING_SENDER_ID',
        'FIREBASE_IOS_APP_ID', 'FIREBASE_IOS_API_KEY',
    ]
    keys = [
        'MAPBOX_ACCESS_TOKEN', 'RC_IOS_PUBLIC_KEY', 'RC_OFFERING_ID',
        'RC_PRO1_PACKAGE_ID', 'RC_PRO2_PACKAGE_ID',
        *push_keys,
    ]
    values = {key: environment[key] for key in keys if environment.get(key)}
    values['FIREBASE_IOS_BUNDLE_ID'] = bundle
    invite_page = environment.get('STRIDER_DUEL_INVITE_PAGE', '').strip()
    if invite_page:
        invite = urlsplit(invite_page)
        if (invite.scheme != 'https' or not invite.hostname or invite.username
                or invite.password or invite.port or not invite.path.startswith('/')
                or invite.query or invite.fragment):
            raise ValueError('STRIDER_DUEL_INVITE_PAGE deve ser uma página HTTPS sem parâmetros')
        entitlements = root / 'ios/Runner/Runner.entitlements'
        with entitlements.open('rb') as handle:
            signature = plistlib.load(handle)
        domains = signature.setdefault('com.apple.developer.associated-domains', [])
        domain = 'applinks:' + invite.hostname
        if domain not in domains:
            domains.append(domain)
        with entitlements.open('wb') as handle:
            plistlib.dump(signature, handle)
        values['STRIDER_DUEL_INVITE_PAGE'] = invite_page
    if environment.get('IOS_SIGNED_BUILD') == 'true':
        if not values.get('MAPBOX_ACCESS_TOKEN', '').startswith('pk.'):
            raise ValueError('Configure MAPBOX_ACCESS_TOKEN no grupo strider_ios do Codemagic')
        missing_push = [key for key in push_keys if not values.get(key, '').strip()]
        if missing_push:
            print('AVISO: push iOS indisponível nesta build. Falta configurar no grupo strider_ios: '
                  + ', '.join(missing_push))
        else:
            print('Configuração Firebase iOS presente. A entrega depende do registro no APNs.')
    runtime = root / 'build/ci/ios-runtime.json'
    runtime.parent.mkdir(parents=True, exist_ok=True)
    runtime.write_text(json.dumps(values), encoding='utf-8')
    print('Identificador iOS:', bundle)
    print('Configuração iOS preparada sem exibir chaves no log.')
    return runtime


if __name__ == '__main__':
    prepare(Path(__file__).resolve().parents[2], os.environ)
