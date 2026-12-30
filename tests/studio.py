import ast, json, threading, types
from PIL import Image, ImageOps
from playwright.sync_api import sync_playwright
cells=json.load(open('Studio.ipynb'))['cells']
code=ast.parse(''.join(cells[2]['source']))
ast.parse(''.join(cells[3]['source']))
gr=types.SimpleNamespace(Error=ValueError)
SD,FLUX='SDXL Turbo','FLUX.1 Schnell'
for node in code.body:
    if isinstance(node,ast.FunctionDef) and node.name in ('parameters','monitor'):
        exec(compile(ast.Module([node],[]),'studio','exec'))
photo=Image.new('RGB',(800,600))
assert parameters('x',SD,1,photo,.5)['image'].size==(512,384)
assert parameters('x',FLUX,4,None,.5)['width']==768
for args in [(' ',SD,1,None,.5),('x',FLUX,1,photo,.5),('x',SD,5,None,.5)]:
    try: parameters(*args)
    except ValueError: continue
    raise AssertionError(args)
called=[]
runtime=types.SimpleNamespace(unassign=lambda:called.append(1))
lock=threading.Lock()
last_use=0
IDLE_MINUTES=20
time=types.SimpleNamespace(monotonic=lambda:1201)
def check():
    ticks=iter([False,True])
    monitor(types.SimpleNamespace(wait=lambda _:next(ticks),is_set=lambda:False))
with lock: check()
assert not called
check()
assert called==[1]
with sync_playwright() as pw:
    browser=pw.chromium.launch(executable_path='/usr/bin/chromium')
    for host in ['bad.gradio.live.evil','abc.gradio.live']:
        page=browser.new_page()
        page.route('**/*',lambda r:r.fulfill(path='connect.html',content_type='text/html'))
        page.goto('https://test.invalid/connect.html#'+host)
        if host.startswith('bad'): assert page.locator('a').count()==0
        else: assert page.locator('a').first.get_attribute('href')=='aiimagestudio://connect?host='+host
    browser.close()
print('Studio checks passed')

# A failed install must prevent the next cell from prompting for credentials.
from unittest.mock import patch
import subprocess
state = {'studio_ready': True}
with patch('subprocess.run',side_effect=subprocess.CalledProcessError(1,'pip')):
    try:
        exec(''.join(cells[1]['source']),state)
    except subprocess.CalledProcessError:
        pass
assert state['studio_ready'] is False
for cell in cells[2:]:
    try:
        exec(''.join(cell['source']),state)
    except RuntimeError as err:
        assert 'εγκατάσταση' in str(err)
    else:
        raise AssertionError('Missing install guard')
