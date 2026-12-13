"""Бесплатная загрузка с itch.io: purchase -> download_url -> file/<id> -> файл.
python3 -I itch_dl.py <game_url> <out_dir>"""
import http.cookiejar, json, re, sys, urllib.parse, urllib.request

game, out_dir = sys.argv[1].rstrip("/"), sys.argv[2]
jar = http.cookiejar.CookieJar()
op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))
op.addheaders = [("User-Agent", "Mozilla/5.0"), ("X-Requested-With", "XMLHttpRequest")]

def get(url):
    return op.open(url, timeout=60).read().decode("utf-8", "replace")

def post(url, data, referer=None):
    req = urllib.request.Request(url, urllib.parse.urlencode(data).encode())
    if referer:
        req.add_header("Referer", referer)
    return json.loads(op.open(req, timeout=60).read())

def csrf(html):
    return re.search(r'name="csrf_token" value="([^"]+)"', html).group(1)

page = get(game + "/purchase")
dl_page_url = post(game + "/download_url", {"csrf_token": csrf(page)})["url"]
dl_page = get(dl_page_url)
uploads = re.findall(r'data-upload_id="(\d+)"', dl_page)
names = re.findall(r'class="name"[^>]*>([^<]+)<', dl_page)
sizes = re.findall(r'class="file_size"><span>([^<]+)<', dl_page)
print("uploads:", uploads, names, sizes)
token = csrf(dl_page)
key = dl_page_url.rsplit("/download/", 1)[1]
for upload_id in dict.fromkeys(uploads):
    info = post(f"{game}/file/{upload_id}?source=game_download&after_download_lightbox=1&as_props=1",
                {"csrf_token": token}, referer=dl_page_url)
    if "url" not in info:
        print("file response:", info); sys.exit(1)
    resp = op.open(info["url"], timeout=300)
    cd = resp.headers.get("Content-Disposition", "")
    m = re.search(r'filename="?([^";]+)"?', cd)
    fname = m.group(1) if m else f"{upload_id}.bin"
    fname = re.sub(r"[^A-Za-z0-9._ -]", "_", fname)
    path = f"{out_dir}/{fname}"
    with open(path, "wb") as f:
        while chunk := resp.read(1 << 20):
            f.write(chunk)
    print("saved", path)
