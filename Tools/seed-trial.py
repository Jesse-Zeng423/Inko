#!/usr/bin/env python3
"""Makes a throwaway library so the app can be looked at with real Chinese text in it."""
import json, os, shutil, sys

root = sys.argv[1]
shutil.rmtree(root, ignore_errors=True)
os.makedirs(os.path.join(root, "books", "book-trial", "chapters"))
os.makedirs(os.path.join(root, "books", "book-trial", "people"))

chapters = [
    ("chapter-one", "第一章 雨",
     "雨落在窗沿上。她把台灯拧亮，纸页边缘卷起一点毛边。\n\n"
     "「你还在写？」门口的人问。\n\n"
     "林默没有抬头。她知道，只要停下来，这一段就再也接不上了。"
     "窗外的雨声一阵紧过一阵，像有人在楼下反复走动。\n\n"
     "She kept writing.\n"),
    ("chapter-two", "第二章 旧信", "抽屉最底下压着一封没有寄出的信。\n"),
    ("chapter-three", "第三章 灯下", ""),
]
people = [
    ("person-linmo", "林默", "写小说的人，住在城南。\n\n话很少，习惯在深夜工作。\n"),
    ("person-shen", "沈嘉言", "林默的旧同学。\n"),
]

for cid, _, body in chapters:
    open(os.path.join(root, "books", "book-trial", "chapters", cid + ".md"), "w", encoding="utf-8").write(body)
for pid, _, body in people:
    open(os.path.join(root, "books", "book-trial", "people", pid + ".md"), "w", encoding="utf-8").write(body)

book = {"id": "book-trial", "name": "夜灯",
        "chapters": [{"id": c, "name": n} for c, n, _ in chapters],
        "people": [{"id": p, "name": n} for p, n, _ in people]}
json.dump(book, open(os.path.join(root, "books", "book-trial", "book.json"), "w", encoding="utf-8"),
          ensure_ascii=False, indent=2, sort_keys=True)

library = {"books": [{"id": "book-trial", "name": "夜灯"}, {"id": "book-other", "name": "第二本"}],
           "lastOpened": {"book": "book-trial", "chapter": "chapter-one", "person": None,
                          "cursor": 12, "chaptersVisible": True, "peopleVisible": False}}
# a second book so the Books list has more than one line
os.makedirs(os.path.join(root, "books", "book-other", "chapters"))
os.makedirs(os.path.join(root, "books", "book-other", "people"))
json.dump({"id": "book-other", "name": "第二本", "chapters": [], "people": []},
          open(os.path.join(root, "books", "book-other", "book.json"), "w", encoding="utf-8"),
          ensure_ascii=False, indent=2, sort_keys=True)
json.dump(library, open(os.path.join(root, "library.json"), "w", encoding="utf-8"),
          ensure_ascii=False, indent=2, sort_keys=True)
print(root)
