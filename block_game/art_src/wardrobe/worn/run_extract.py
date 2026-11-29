# Шаг 2 для всех выбранных картинок (choice.py): work/<id>_<поза>_layer.png, work/reg.json, листы work/dbg_<id>.png
import sys, os, json, numpy as np
os.chdir(os.environ.get("WORN_WORK", "/tmp/worn"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
import extract as E, choice as C
def one(ip):
    i,p = ip
    if p.endswith("@girl"):
        L, r = E.extract(i, p[:-5], "girl")
    else:
        L, r = E.extract(i, p, C.tag(i,p))
    Image.fromarray(L).save(f"work/{i}_{p}_layer.png")
    return i, p, r
if __name__ == "__main__":
    items = sys.argv[1:] or C.ITEMS
    jobs = [(i,p) for i in items for p in C.POSES] + [(i, p + "@girl") for (i, p) in sorted(C.GIRL) if i in items]
    res = {}
    try: res = json.load(open("work/reg.json"))
    except Exception: pass
    with ProcessPoolExecutor(8) as ex:
        for i,p,r in ex.map(one, jobs):
            res[f"{i}/{p}"] = r; print(i,p,r["inliers"],r["matches"],round(r["scale"],3))
    json.dump(res, open("work/reg.json","w"), indent=1)
    c=256
    for it in items:
        s=Image.new('RGB',(c*5,c),'gray')
        for k,p in enumerate(C.POSES):
            s.paste(Image.open(f"work/{it}_{p}_{C.tag(it,p)}_dbg.png").convert('RGB').resize((c,c)),(k*c,0))
        s.save(f"work/dbg_{it}.png")
