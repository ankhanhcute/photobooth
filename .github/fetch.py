import json,urllib.request,urllib.parse,os,sys,time
os.makedirs('/tmp/faces',exist_ok=True)
H={'User-Agent':'photobooth-ci-test/1.0'}
def get(u):
    return urllib.request.urlopen(urllib.request.Request(u,headers=H),timeout=15).read()
n=0
for tag,q in [('blow','Category:Duck face'),('blow','Category:Blowing kisses'),('blow','Category:Whistling'),('blow','Category:People blowing soap bubbles'),('blow','Category:Blowing out candles'),('blow','Category:Pouting'),('blow','Category:Puckering'),('blow','duckface selfie'),('blow','blowing soap bubble girl'),('blow','blowing a kiss')]:
    p={'action':'query','format':'json','prop':'imageinfo','iiprop':'url','iiurlwidth':'800'}
    if q.startswith('Category:'): p.update(generator='categorymembers',gcmtitle=q,gcmtype='file',gcmlimit='10')
    else: p.update(generator='search',gsrsearch=q+' filetype:bitmap',gsrnamespace='6',gsrlimit='8')
    try:
        d=json.loads(get('https://commons.wikimedia.org/w/api.php?'+urllib.parse.urlencode(p)))
        for g in d.get('query',{}).get('pages',{}).values():
            try:
                u=g['imageinfo'][0]['thumburl']; n+=1
                open(f'/tmp/faces/{tag}_{n:03d}.jpg','wb').write(get(u)); print('STRIP src',tag,n,g['title'][5:75]); time.sleep(.6)
            except Exception as e: print('STRIP dl',e)
    except Exception as e: print('STRIP q',q,e)
