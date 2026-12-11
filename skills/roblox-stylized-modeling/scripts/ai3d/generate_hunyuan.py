"""Generate a textured 3D model with Tencent Hunyuan3D 2.1 (official Hugging Face Space).

Needs a Hugging Face login on this machine (`uvx hf auth login`, read token). Free accounts get a
few minutes of ZeroGPU a day: one textured creature costs ~130 s (shape ~17 s + texture ~110 s).

  uv run --with gradio_client python generate_hunyuan.py --image concept.png --out OUT/name.glb
  uv run --with gradio_client python generate_hunyuan.py --front f.png --back b.png --left l.png --right r.png --out OUT/name.glb
  add --shape-only to skip the texture (cheaper, for quick anatomy checks)

Writes OUT/name_textured.glb (or name_shape.glb). Then: decimate_glb.py -> anatomy_qa.py --import.
"""
import argparse, json, os, shutil, time

from gradio_client import Client, handle_file
from huggingface_hub import get_token

p = argparse.ArgumentParser()
p.add_argument("--image"); p.add_argument("--front"); p.add_argument("--back")
p.add_argument("--left"); p.add_argument("--right")
p.add_argument("--out", required=True)
p.add_argument("--seed", type=int, default=1234)
p.add_argument("--steps", type=int, default=30)
p.add_argument("--octree", type=int, default=256, help="256 standard, 384-512 finer detail (more GPU)")
p.add_argument("--shape-only", action="store_true")
p.add_argument("--space", default="tencent/Hunyuan3D-2.1")
a = p.parse_args()
if not (a.image or a.front):
    p.error("give --image, or --front (+ --back/--left/--right) for multiview")
if not get_token():
    raise SystemExit("Not logged in to Hugging Face: run `uvx hf auth login` (read token) first.")

f = lambda x: handle_file(x) if x else None  # noqa: E731
t = time.time()
c = Client(a.space, verbose=False, token=get_token())
res = c.predict(f(a.image), f(a.front), f(a.back), f(a.left), f(a.right),
                a.steps, 5.0, a.seed, a.octree, True, 8000, False,
                api_name="/shape_generation" if a.shape_only else "/generation_all")
os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
base = os.path.splitext(a.out)[0]
files = res[:1] if a.shape_only else res[:2]
saved = []
for kind, item in zip(("shape", "textured"), files):
    path = item["value"] if isinstance(item, dict) else item
    if path and os.path.exists(str(path)):
        dst = f"{base}_{kind}{os.path.splitext(path)[1]}"
        shutil.copy(path, dst); saved.append(dst)
stats = next((r for r in res if isinstance(r, dict) and "number_of_faces" in r), {})
print(json.dumps({"ok": True, "files": saved, "faces": stats.get("number_of_faces"),
                  "seconds": round(time.time() - t)}))
