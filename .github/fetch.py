import json,urllib.request,urllib.parse,os,sys,time
os.makedirs('/tmp/faces',exist_ok=True)
H={'User-Agent':'photobooth-ci-test/1.0'}
def get(u):
    return urllib.request.urlopen(urllib.request.Request(u,headers=H),timeout=15).read()
n=0
for tag,q in [('blow','Category:Duck faces'),('blow','pursed lips portrait'),('blow','whistling man face'),('blow','woman blowing kiss portrait'),('blow','blowing bubbles face close'),('blow','blowing dandelion portrait'),('neutral','neutral expression portrait photograph'),('smile','smiling woman portrait photograph')]:
    p={'action':'query','format':'json','prop':'imageinfo','iiprop':'url','iiurlwidth':'800'}
    if q.startswith('Category:'): p.update(generator='categorymembers',gcmtitle=q,gcmtype='file',gcmlimit='14')
    else: p.update(generator='search',gsrsearch=q+' filetype:bitmap',gsrnamespace='6',gsrlimit='12')
    try:
        d=json.loads(get('https://commons.wikimedia.org/w/api.php?'+urllib.parse.urlencode(p)))
        for g in d.get('query',{}).get('pages',{}).values():
            try:
                u=g['imageinfo'][0]['thumburl']; n+=1
                open(f'/tmp/faces/{tag}_{n:03d}.jpg','wb').write(get(u)); print('STRIP src',tag,n,g['title'][5:75]); time.sleep(.2)
            except Exception as e: print('STRIP dl',e)
    except Exception as e: print('STRIP q',q,e)
