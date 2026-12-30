from playwright.sync_api import sync_playwright
from pathlib import Path
import yaml, plistlib, subprocess
plistlib.loads(Path('ios/Info.plist').read_bytes())
workflow=yaml.safe_load(Path('.github/workflows/build_ipa.yml').read_text())
subprocess.run(['bash','-n'],input=workflow['jobs']['build']['steps'][1]['run'],text=True,check=True)
with sync_playwright() as pw:
    browser=pw.chromium.launch(executable_path='/usr/bin/chromium')
    page=browser.new_page(viewport={'width':320,'height':650})
    def route(r):
        if r.request.url=='https://test.invalid/':
            return r.fulfill(path='index.html',content_type='text/html')
        if r.request.url.endswith('/url.txt'):
            return r.fulfill(body=link,status=status)
        r.fulfill(body='test')
    page.route('**/*',route)
    page.goto('https://test.invalid/')
    assert page.evaluate('document.documentElement.scrollWidth<=320')
    for status,link in [(404,''),(200,'https://a.gradio.live.evil.test'),(200,'https://abc.gradio.live')]:
        page.click('#refresh')
        page.wait_for_selector('#refresh:enabled')
        assert page.input_value('input')==(link if link.startswith('https://abc') else '')
    for bad in ['http://abc.gradio.live','https://a.gradio.live@evil.test','https://a.gradio.live/path']:
        page.fill('input',bad)
        page.click('button:first-of-type')
        assert page.url=='https://test.invalid/'
    page.fill('input',link)
    page.click('button:first-of-type')
    page.wait_for_url(link+'/')
    browser.close()
print('PASS')
