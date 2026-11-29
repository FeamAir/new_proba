# Какие генерации взяты (после проверки глазами): вещи, позы, метка варианта (a — первый, b — переделка).
ITEMS = ["ow_scholar_scarf","ow_star_scarf","ow_stargazer","ki_moustache","ki_masquerade","ki_trench","ki_ball_cloak","ki_sweater","ax_wave_cape","ax_dive_mask","pu_flower_scarf","pu_hero_bandana","pu_hero"]
POSES = ["idle","happy","wow","worried","sad"]
TAG = {("ki_moustache","happy"):"b", ("ax_dive_mask","happy"):"b"}
for p in POSES: TAG[("ax_wave_cape",p)] = "b"
def tag(i,p): return TAG.get((i,p),"a")
# позы, где у девочки другое тело — своя генерация на girl_base (ключ позы "<поза>@girl")
GIRL = {("ax_wave_cape", "happy"), ("pu_hero", "happy")}
