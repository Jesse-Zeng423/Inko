"""Two independent fictional examples. Does not access an existing library."""
from pathlib import Path
import sys,json
root=Path(sys.argv[1])
root.mkdir(parents=True,exist_ok=False)
def save(path,obj):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(obj,ensure_ascii=False,indent=2),encoding="utf-8")
books=[]
for n in range(2):
    bid=f"book-studio-{n}"
    title=["搬家前一天","最后一箱"][n]
    books.append(dict(id=bid,name=title))
    path=root/"books"/bid
    (path/"chapters").mkdir(parents=True)
    (path/"people").mkdir()
    chapters=[
        ("厨房","""搬家前一天，姐姐陈青和我坐在厨房地板上，把柜子里的杯子一只只拿出来。

家里一直只有三个人，杯子却有二十七只。陈青把它们排成三行，说这样好挑。我从左看到右，认出两只买牙膏送的，一只是我爸单位发的，还有一只印着西湖，谁也想不起家里有谁去过杭州。

姐姐挑了只缺口的，说是小时候刷牙用的那只。我翻过来看，杯底印着 Made in Japan，旁边还有张没撕干净的价签。

「这只去年才买。」我说。

她又看了看，还是把它包进了报纸里。"""),
        ("楼下","""搬家师傅问最后一箱写谁的名字。陈青拿过笔，在纸箱上写了两个大字，陈禾。

「怎么又归我了？」

「你厨房大。」她说。"""),
        ("星期日","""新家头一个星期日，陈青过来喝茶。我把那只缺口的杯子摆在她面前，她说自己已经买了新的。""")
    ] if n==0 else [
        ("第一场　厨房","""场景：内景 · 老房子的厨房 · 下午
△ 陈青坐在地板上，把杯子一只只排好。陈禾蹲在旁边，手里捏着一截封箱胶带。

陈禾：咱家以前是开茶馆的吗？
陈青：你数了没？
陈禾：二十七只。还有一只在水池里。
陈青（指着白瓷杯）：这只给我。小时候我拿它刷牙。

△ 陈禾把杯子翻过来，指甲刮了刮杯底的价签。

陈禾：姐，这是去年买的。
陈青（停了一下）：那也给我。

旁白：那天下午，光是收拾厨房，我们就用了三个钟头。"""),
        ("第二场　楼下","""场景：外景 · 小区门口 · 傍晚
△ 搬家车还剩一扇门没关。陈青从车厢里拖出一只纸箱。

陈禾：你找什么？
陈青：杯子。""")]
    items=[]
    for j,(name,body) in enumerate(chapters):
        cid=f"chapter-{n}-{j}"
        items.append(dict(id=cid,name=name))
        (path/"chapters"/(cid+".md")).write_text(body,encoding="utf-8")
    people=[]
    for j,(name,note) in enumerate([("陈青","姐姐，先搬出去住了几年。这次回来帮忙收拾老房子。"),("陈禾","妹妹，文章里的「我」。喜欢给纸箱分类编号。")]):
        pid=f"person-{n}-{j}"
        people.append(dict(id=pid,name=name))
        (path/"people"/(pid+".md")).write_text(note,encoding="utf-8")
    details=dict(script=bool(n),author="",cover=[0,1][n],synopsis="",resume={},volume={c["id"]:("搬家之前" if i<2 else "新家") for i,c in enumerate(items)},aliases={people[0]["id"]:"姐姐"},threads=[],facts=[],plans={},bin=[])
    links=[dict(id="01A8E545-CC55-47F8-9113-D5B0799B6442",kind="relationship",name="姐妹",members=[p["id"] for p in people])]
    save(path/"book.json",dict(id=bid,name=title,chapters=items,people=people,details=details,writingAids=dict(links=links,plans={})))
save(root/"library.json",dict(books=books,lastOpened=dict(book=books[1]["id"],chapter="chapter-1-0",person="person-1-0",cursor=0,chaptersVisible=True)))
