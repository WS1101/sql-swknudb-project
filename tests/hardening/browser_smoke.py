"""Optional real-browser smoke for every tab and the student search XSS regression.

pip install playwright; python -m playwright install chromium
Use --channel msedge/chrome to use an already installed browser on Windows.
"""
from __future__ import annotations
import argparse
from functools import partial
from http.server import SimpleHTTPRequestHandler,ThreadingHTTPServer
import json
from pathlib import Path
import threading
from playwright.sync_api import sync_playwright

ROOT=Path(__file__).resolve().parents[2]


class QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self,*args):pass


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--out',type=Path,required=True);p.add_argument('--channel');a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True)
    server=ThreadingHTTPServer(('127.0.0.1',0),partial(QuietHandler,directory=str(ROOT/'docs')))
    thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
    results=[]
    try:
        with sync_playwright() as p:
            browser=p.chromium.launch(headless=True,**({'channel':a.channel} if a.channel else {}))
            page=browser.new_page(viewport={'width':1440,'height':1000});errors=[]
            page.on('pageerror',lambda error:errors.append(str(error)))
            for tab in ['satisfaction','schedule','budget','student']:
                page.goto(f'http://127.0.0.1:{server.server_port}/#{tab}')
                page.wait_for_function("document.querySelector('#view').children.length>0 && !document.querySelector('#view .loading')")
                assert not page.locator('#view > .error').count(),page.locator('#view').inner_text()
                assert not errors,errors
                page.screenshot(path=str(a.out/(tab+'.png')),full_page=True)
                results.append({'tab':tab,'passed':True})
            page.locator('#stu-no').fill('<img src=x onerror="document.body.dataset.xss=1">')
            page.locator('.stu-form button[type=submit]').click()
            assert page.locator('[data-el=out] img').count()==0
            assert page.locator('[data-el=out]').inner_text().find('<IMG')>=0
            assert page.locator('body').get_attribute('data-xss') is None
            results.append({'name':'student XSS payload rendered as text','passed':True})
            page.route('**/data/satisfaction.json',lambda route:route.fulfill(status=200,content_type='application/json',body='<img src=x onerror="document.body.dataset.xss=1">'))
            page.goto(f'http://127.0.0.1:{server.server_port}/?invalid-json=1#satisfaction')
            page.wait_for_selector('#view > .error')
            assert page.locator('#view img').count()==0
            assert page.locator('body').get_attribute('data-xss') is None
            results.append({'name':'JSON parse error displayed as text','passed':True})
            browser.close()
    finally:
        server.shutdown();server.server_close()
        (a.out/'results.json').write_text(json.dumps(results,ensure_ascii=False,indent=2),encoding='utf-8')
    print(json.dumps(results,ensure_ascii=False,indent=2))


if __name__=='__main__':main()
