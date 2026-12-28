import functools
import hashlib
import http.server
import json
import os
import secrets
import subprocess
import sys
import tempfile
import threading
import urllib.parse
from pathlib import Path
from typing import ClassVar

root = Path(__file__).resolve().parents[3]
target = sys.argv[1]


def run(*args):
    subprocess.run(args, cwd=app, check=True, timeout=160)


class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map: ClassVar = {
        ".mjs": "text/javascript",
        ".js": "text/javascript",
        ".wasm": "application/wasm",
        ".html": "text/html",
    }

    def log_message(self, *args):
        pass

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        self.send_header(
            "Content-Security-Policy",
            "default-src 'self'; object-src 'none'; script-src 'self' 'wasm-unsafe-eval'; connect-src 'self'; worker-src 'self'",
        )
        super().end_headers()

    def do_GET(self):
        path = urllib.parse.urlparse(self.path).path
        if not path.startswith("/demo/") or ".." in path:
            self.send_error(404)
            return
        requests.append(path)
        super().do_GET()

    def do_POST(self):
        size = int(self.headers.get("Content-Length", -1))
        if (
            self.path != "/result/" + token
            or self.headers.get("Origin") != base
            or size not in range(1, 2000)
        ):
            self.send_error(400)
            return
        result.update(json.loads(self.rfile.read(size)))
        result["ua"] = self.headers["User-Agent"]
        self.send_response(204)
        self.end_headers()
        done.set()


def launch(url):
    if target == "macos":
        run("open", "-a", "Safari", url)
    elif target == "edge":
        exe = Path(os.environ["ProgramFiles(x86)"]) / "Microsoft/Edge/Application/msedge.exe"
        return subprocess.Popen(
            [
                exe,
                "--headless=new",
                "--no-first-run",
                "--disable-background-networking",
                "--disable-sync",
                "--user-data-dir=" + str(Path(os.environ["RUNNER_TEMP"]) / token),
                url,
            ],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    else:
        raise ValueError(target)


with tempfile.TemporaryDirectory(dir=os.environ.get("BROWSER_TMP")) as work:
    app = Path(work)
    site = app / "web"
    page = site / "demo"
    page.mkdir(parents=True)
    (app / "pubspec.yaml").write_text(f"""name: browser_check
publish_to: none
environment:
  sdk: ^3.13.0
dependencies:
  diffie_hellman: {{path: "{root.as_posix()}"}}
  diffie_hellman_native: {{path: "{root.as_posix()}/packages/diffie_hellman_native"}}
""")
    for f in ("probe.dart", "web.dart"):
        (app / f).write_bytes(Path(__file__).with_name(f).read_bytes())
    run("dart", "pub", "get")
    run("dart", "analyze", "--fatal-infos")
    run("dart", "run", "diffie_hellman:web", "web/demo/dh")
    run("dart", "run", "diffie_hellman_native:web", "web/demo/crypto")
    for file in ("crypto.wasm", "runtime.mjs"):
        print(
            "INSTALLED",
            file,
            hashlib.sha256((page / "crypto" / file).read_bytes()).hexdigest(),
            flush=True,
        )
    run(
        "dart",
        "compile",
        "js",
        "-O2",
        "--csp",
        "--no-source-maps",
        "web.dart",
        "-o",
        "web/demo/entry.js",
    )
    run("dart", "compile", "wasm", "web.dart", "-o", "web/demo/entry.wasm")
    (page / "boot.mjs").write_text("""import {compileStreaming} from './entry.mjs';
const m=await compileStreaming(fetch('./entry.wasm'));
(await m.instantiate({})).invokeMain();
""")
    (page / "probe.js").write_text("""let sent=false;
window.finished=str=>{if(!sent){sent=true;fetch('/result/'+location.hash.slice(1),{method:'POST',body:str});}};
window.addEventListener('error',()=>finished(JSON.stringify({failed:'exception'})));
window.addEventListener('unhandledrejection',()=>finished(JSON.stringify({failed:'rejection'})));
""")
    server = http.server.ThreadingHTTPServer(
        ("127.0.0.1", 0), functools.partial(Handler, directory=str(site))
    )
    base = "http://127.0.0.1:" + str(server.server_port)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        for mode, script in [
            ("js", 'defer src="entry.js"'),
            ("wasm", 'type="module" src="boot.mjs"'),
        ]:
            (page / "index.html").write_text(
                '<!DOCTYPE html><html><meta charset="utf-8"><script src="probe.js"></script><script '
                + script
                + "></script></html>"
            )
            done = threading.Event()
            requests = []
            result = {}
            token = secrets.token_hex(16)
            child = launch(base + "/demo/index.html?mode=" + mode + "#" + token)
            try:
                if not done.wait(90):
                    raise RuntimeError(("No result from " + target, requests))
                print(target, mode, result, flush=True)
                if target == "edge":
                    assert "Edg/" in result["ua"]
                if target in ("macos",):
                    assert "Safari/" in result["ua"]
                for k in ("result", "X25519", "X448", "P-256", "modularWorker"):
                    assert result[k] == "ok"
                for f in ("dh/dh.mjs", "crypto/runtime.mjs", "crypto/crypto.wasm"):
                    assert "/demo/" + f in requests
                print("WEB_CHECK PASS", target, mode, "modular X25519 X448 P-256", flush=True)
            finally:
                if child and child.poll() is None:
                    child.terminate()
                    child.wait(timeout=10)
    finally:
        server.shutdown()
        server.server_close()
