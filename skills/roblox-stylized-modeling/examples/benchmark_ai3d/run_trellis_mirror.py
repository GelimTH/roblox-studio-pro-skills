import shutil, sys, time
from gradio_client import Client, handle_file
from huggingface_hub import get_token
img, out, space, res = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
t = time.time()
c = Client(space, verbose=False, token=get_token())
c.predict(api_name="/start_session")
pre = c.predict(handle_file(img), api_name="/preprocess_image")
pre = pre["path"] if isinstance(pre, dict) else pre
r = c.predict(handle_file(pre), 0, res, api_name="/image_to_3d")
print("image_to_3d ->", ascii(str(r))[:200], flush=True)  # ascii: Space returns emoji, Windows console crashes
glb = c.predict(100000, 1024, api_name="/extract_glb")
glb = glb[1] if isinstance(glb, (list, tuple)) else glb
glb = glb["value"] if isinstance(glb, dict) and "value" in glb else glb
shutil.copy(glb, out)
print("TRELLIS OK", space, res, round(time.time() - t), "s")
