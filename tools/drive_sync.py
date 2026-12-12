"""
구글 드라이브의 캐릭터 프레임 폴더를 읽어서 스프라이트 시트(assets/characters/*.png)를 만든다.
GitHub Actions(drive-sync.yml)가 주기적으로 실행 → 바뀐 시트는 upload_assets.py가 Roblox에 올림.

드라이브 폴더 구조 (DRIVE_FOLDER_ID 아래)
  걷기/<캐릭터>/<front|back|left|right>/walk_<방향>_01.png ... 08.png
  웅크리기/<캐릭터>/<front|back|left|right>/hide_enter_<방향>_01.png ... 04.png
  캐릭터 폴더 이름(Emma, Mama, Leo, Norman, Rea ...)을 소문자로 바꾼 것이 파일 이름 앞부분이 됨.

만드는 파일
  assets/characters/<캐릭터>_walk_<방향>.png : 256px 칸, 4열 x 2행 (8프레임)
  assets/characters/<캐릭터>_hide.png         : 256px 칸, 4열(프레임) x 4행(앞·뒤·왼·오)
  같은 캐릭터는 걷기·웅크리기 모두 같은 크기 비율로 맞춤

환경변수
  GOOGLE_API_KEY  : Google Cloud API 키 (Drive API 사용 설정). 폴더가 '링크가 있는 모든 사용자' 공유여야 함
  DRIVE_FOLDER_ID : 맨 위 폴더 ID (없으면 기본값)
로컬 테스트: python tools/drive_sync.py --local <같은 구조의 폴더>
"""
import hashlib, io, json, os, pathlib, sys, urllib.error, urllib.parse, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "characters"
MANIFEST = ROOT / "assets" / "drive_manifest.json"
DEFAULT_FOLDER = "1CU17EFGsWaYppK6i0SaiSJGFQR-knEGk"
DIRS = ["front", "back", "left", "right"]
KIND = {"걷기": "walk", "walk": "walk", "웅크리기": "hide", "hide": "hide"}
CELL = 256
API = "https://www.googleapis.com/drive/v3/files"


# ------------------------------------------------------------------ 소스 (드라이브 / 로컬)
class DriveSource:
    def __init__(self, key):
        self.key = key

    def _get(self, url):
        try:
            with urllib.request.urlopen(url, timeout=60) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            body = e.read().decode("utf-8", "replace")[:800]
            print(f"드라이브 API 오류 {e.code}: {body}")
            if "has not been used" in body or "disabled" in body:
                print("→ Google Cloud 콘솔에서 Google Drive API '사용'을 눌렀는지 확인 (켠 직후면 몇 분 기다리기)")
            elif "API_KEY" in body or "restricted" in body.lower() or "blocked" in body.lower():
                print("→ API 키 제한 확인: 애플리케이션 제한 '없음', API 제한에 Google Drive API 포함")
            raise SystemExit(1)

    def children(self, fid):
        out, token = [], None
        while True:
            q = {
                "q": f"'{fid}' in parents and trashed = false",
                "fields": "nextPageToken, files(id, name, mimeType, md5Checksum)",
                "pageSize": "1000",
                "key": self.key,
                "supportsAllDrives": "true",
                "includeItemsFromAllDrives": "true",
            }
            if token:
                q["pageToken"] = token
            data = json.loads(self._get(API + "?" + urllib.parse.urlencode(q)))
            out += data.get("files", [])
            token = data.get("nextPageToken")
            if not token:
                return out

    def is_folder(self, f):
        return f["mimeType"] == "application/vnd.google-apps.folder"

    def read(self, f):
        # 구글이 '자동 요청'으로 보고 막는 경우가 있어서 천천히, 여러 번 다시 시도
        import time
        url = f"{API}/{f['id']}?alt=media&key={self.key}&acknowledgeAbuse=true"
        for i in range(6):
            time.sleep(0.4)
            try:
                with urllib.request.urlopen(url, timeout=60) as r:
                    return r.read()
            except urllib.error.HTTPError as e:
                if e.code not in (403, 429, 500, 503) or i == 5:
                    return self._get(url)
                wait = 5 * (2 ** i)
                print(f"  {f['name']}: {e.code}, {wait}초 뒤 다시 시도")
                time.sleep(wait)

    def sig(self, f):
        return f.get("md5Checksum", "")


class LocalSource:
    def children(self, p):
        p = pathlib.Path(p)
        return [{"id": str(c), "name": c.name} for c in sorted(p.iterdir())]

    def is_folder(self, f):
        return pathlib.Path(f["id"]).is_dir()

    def read(self, f):
        return pathlib.Path(f["id"]).read_bytes()

    def sig(self, f):
        return hashlib.md5(self.read(f)).hexdigest()


def collect(src, root):
    """{(kind, char, dir): [file, ...]} 정렬된 프레임 목록"""
    frames = {}
    for top in src.children(root):
        kind = KIND.get(top["name"].strip().lower()) or KIND.get(top["name"].strip())
        if not kind or not src.is_folder(top):
            continue
        for ch in src.children(top["id"]):
            if not src.is_folder(ch):
                continue
            name = ch["name"].strip().lower()
            for d in src.children(ch["id"]):
                dn = d["name"].strip().lower()
                if dn not in DIRS or not src.is_folder(d):
                    continue
                files = [f for f in src.children(d["id"]) if f["name"].lower().endswith(".png")]
                files.sort(key=lambda f: f["name"])
                if files:
                    frames[(kind, name, dn)] = files
    return frames


# ------------------------------------------------------------------ 시트 만들기
def bbox(im):
    return im.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox()


def union(boxes):
    boxes = [b for b in boxes if b]
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))


def build(frames, images):
    from PIL import Image

    chars = sorted({c for (_, c, _) in frames})
    written = []
    for ch in chars:
        walk = {d: [images[f["id"]] for f in frames.get(("walk", ch, d), [])] for d in DIRS}
        hide = {d: [images[f["id"]] for f in frames.get(("hide", ch, d), [])] for d in DIRS}
        ref_h = None  # 걷기 앞모습 첫 프레임이 칸 안에서 차지하는 높이(px)
        allw = [im for d in DIRS for im in walk[d]]
        if allw:
            x0, y0, x1, y1 = union([bbox(im) for im in allw])
            S = max(x1 - x0, y1 - y0)
            for d in DIRS:
                if not walk[d]:
                    continue
                rows = (len(walk[d]) + 3) // 4
                sh = Image.new("RGBA", (CELL * 4, CELL * max(2, rows)), (0, 0, 0, 0))
                for i, im in enumerate(walk[d]):
                    t = im.crop((x0, y0, x1, y1))
                    cv = Image.new("RGBA", (S, S), (0, 0, 0, 0))
                    cv.paste(t, ((S - t.size[0]) // 2, S - t.size[1]))
                    sh.paste(cv.resize((CELL, CELL), Image.LANCZOS), ((i % 4) * CELL, (i // 4) * CELL))
                p = OUT / f"{ch}_walk_{d}.png"
                sh.save(p, optimize=True)
                written.append(p)
            first = (walk["front"] or allw)[0]
            b = bbox(first)
            ref_h = (b[3] - b[1]) / S * CELL
        allh = [im for d in DIRS for im in hide[d]]
        if allh:
            hx0, hy0, hx1, hy1 = union([bbox(im) for im in allh])
            first = (hide["front"] or allh)[0]
            b = bbox(first)
            if ref_h:
                s = ref_h / (b[3] - b[1])  # 선 자세 높이를 걷기와 같게
            else:
                s = CELL / max(hx1 - hx0, hy1 - hy0)
            cx = (hx0 + hx1) / 2
            sh = Image.new("RGBA", (CELL * 4, CELL * 4), (0, 0, 0, 0))
            for r, d in enumerate(DIRS):
                for c, im in enumerate(hide[d][:4]):
                    t = im.crop((hx0, hy0, hx1, hy1))
                    w, h = max(1, round(t.size[0] * s)), max(1, round(t.size[1] * s))
                    t = t.resize((w, h), Image.LANCZOS)
                    tile = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
                    ox = round(CELL / 2 - (cx - hx0) * s)
                    oy = CELL - h - 2
                    tile.paste(t, (ox, oy), t)
                    sh.paste(tile, (c * CELL, r * CELL))
            p = OUT / f"{ch}_hide.png"
            sh.save(p, optimize=True)
            written.append(p)
    return written


def main():
    from PIL import Image

    if len(sys.argv) > 2 and sys.argv[1] == "--local":
        src, root = LocalSource(), sys.argv[2]
    else:
        key = os.environ.get("GOOGLE_API_KEY")
        if not key:
            print("GOOGLE_API_KEY가 없어서 드라이브 동기화를 건너뜁니다")
            return
        src, root = DriveSource(key), os.environ.get("DRIVE_FOLDER_ID") or DEFAULT_FOLDER
    frames = collect(src, root)
    if not frames:
        print("프레임을 하나도 못 찾았습니다 (폴더 구조·공유 설정 확인)")
        return
    manifest = {"/".join(k): [src.sig(f) for f in v] for k, v in sorted(frames.items())}
    old = json.loads(MANIFEST.read_text()) if MANIFEST.exists() else None
    if old == manifest and "--force" not in sys.argv:
        print("드라이브 변경 없음")
        return
    images = {}
    for files in frames.values():
        for f in files:
            images[f["id"]] = Image.open(io.BytesIO(src.read(f))).convert("RGBA")
    OUT.mkdir(parents=True, exist_ok=True)
    written = build(frames, images)
    MANIFEST.write_text(json.dumps(manifest, indent=1, ensure_ascii=False) + "\n")
    for p in written:
        print("만듦:", p.relative_to(ROOT))
    print(f"완료: 시트 {len(written)}장")


if __name__ == "__main__":
    main()
