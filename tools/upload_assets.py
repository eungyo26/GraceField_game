"""
assets/ 폴더의 PNG를 Roblox에 자동 업로드하고, 받은 ID를 코드(AssetIds.lua)에 적는 스크립트.
GitHub Actions에서 assets/ 가 바뀔 때마다 실행된다. (로컬에서 직접 돌려도 됨)

필요한 환경변수
  ROBLOX_API_KEY  : Creator Dashboard > Open Cloud API Key (Assets 읽기/쓰기 권한)
  ROBLOX_USER_ID  : 업로드할 계정의 숫자 ID (그룹이면 ROBLOX_GROUP_ID)
"""
import hashlib, json, os, sys, time, pathlib, urllib.error, urllib.request, uuid

ROOT = pathlib.Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
LOCK = ASSETS / "assets.lock.json"
OUT = ROOT / "src" / "client" / "GFClient" / "AssetIds.lua"
API = "https://apis.roblox.com/assets/v1"


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def key_of(p):
    return p.relative_to(ASSETS).with_suffix("").as_posix()  # 예: characters/emma_front


def request(method, url, data=None, headers=None):
    req = urllib.request.Request(url, data=data, method=method, headers=headers or {})
    req.add_header("x-api-key", os.environ["ROBLOX_API_KEY"])
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", "replace")[:600]
        print(f"Roblox API 오류 {e.code}: {body}")
        if e.code == 401:
            print("→ ROBLOX_API_KEY가 틀렸거나, 키의 허용 IP에 0.0.0.0/0이 없음")
        elif e.code == 403:
            print("→ 키 권한에 assets의 asset:read / asset:write가 있는지 확인")
        raise


def upload(p, key):
    import re

    def num(v):  # 프로필 주소를 통째로 넣어도 숫자만 뽑아 씀
        m = re.search(r"\d{3,}", v or "")
        return m.group(0) if m else v

    creator = {"groupId": num(os.environ["ROBLOX_GROUP_ID"])} if os.environ.get("ROBLOX_GROUP_ID") else {"userId": num(os.environ["ROBLOX_USER_ID"])}
    meta = {
        "assetType": "Image",
        "displayName": key.replace("/", "_")[:50],
        "description": "GraceField auto upload",
        "creationContext": {"creator": creator},
    }
    b = uuid.uuid4().hex
    body = (
        f"--{b}\r\nContent-Disposition: form-data; name=\"request\"\r\n\r\n{json.dumps(meta)}\r\n"
        f"--{b}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{p.name}\"\r\nContent-Type: image/png\r\n\r\n"
    ).encode() + p.read_bytes() + f"\r\n--{b}--\r\n".encode()
    op = request("POST", f"{API}/assets", body, {"Content-Type": f"multipart/form-data; boundary={b}"})
    path = op.get("path") or f"operations/{op.get('operationId')}"
    for _ in range(60):
        if op.get("done"):
            return str(op["response"]["assetId"])
        time.sleep(2)
        op = request("GET", f"{API}/{path}")
    raise RuntimeError(f"{key}: 업로드 완료 대기 시간 초과")


def write_lua(lock):
    lines = [
        "-- 자동 생성 파일 (tools/upload_assets.py). 직접 고치지 마세요.",
        "-- assets/ 폴더 경로(확장자 제외) -> 이미지 ID",
        "return {",
    ]
    for k in sorted(lock):
        lines.append(f'\t["{k}"] = "rbxassetid://{lock[k]["id"]}",')
    lines.append("}")
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main():
    if os.environ.get("ROBLOX_API_KEY") and not (os.environ.get("ROBLOX_USER_ID") or os.environ.get("ROBLOX_GROUP_ID")):
        print("ROBLOX_USER_ID 변수가 비어 있습니다 → GitHub Settings > Secrets and variables > Actions > Variables 탭에 추가")
        sys.exit(1)
    if not os.environ.get("ROBLOX_API_KEY"):
        print("ROBLOX_API_KEY가 없어서 업로드를 건너뜁니다 (Studio Asset Manager로 올리고 ID를 AssetIds.lua에 넣어도 됩니다)")
        return
    lock = json.loads(LOCK.read_text()) if LOCK.exists() else {}
    files = sorted(ASSETS.rglob("*.png"))
    changed = 0
    for p in files:
        k, h = key_of(p), sha(p)
        if k in lock and lock[k]["hash"] == h:
            continue
        print(f"업로드: {k}")
        lock[k] = {"hash": h, "id": upload(p, k)}
        print(f"  -> {lock[k]['id']}")
        changed += 1
        LOCK.write_text(json.dumps(lock, indent=2, ensure_ascii=False) + "\n")
        write_lua(lock)
    # 지워진 파일은 목록에서 제거
    keys = {key_of(p) for p in files}
    for k in list(lock):
        if k not in keys:
            del lock[k]
    LOCK.write_text(json.dumps(lock, indent=2, ensure_ascii=False) + "\n")
    write_lua(lock)
    print(f"완료: 새로 올린 이미지 {changed}개, 전체 {len(lock)}개")


if __name__ == "__main__":
    main()
