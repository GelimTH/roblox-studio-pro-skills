import shutil, sys, time
from gradio_client import Client, handle_file
img, out = sys.argv[1], sys.argv[2]
t = time.time()
c = Client("microsoft/TRELLIS.2", verbose=False)
c.predict(api_name="/start_session")
pre = c.predict(handle_file(img), api_name="/preprocess_image")
print("preprocessed", pre, flush=True)
res = sys.argv[3] if len(sys.argv) > 3 else "1024"
glb = c.predict(handle_file(pre["path"] if isinstance(pre, dict) else pre), 0, res,
                decimation_target=100000, texture_size=1024, api_name="/generate_glb")
glb = glb["value"] if isinstance(glb, dict) and "value" in glb else glb
shutil.copy(glb, out)
print("TRELLIS OK", out, round(time.time() - t), "s")
