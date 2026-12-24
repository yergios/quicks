// Serves src/ for development, only to this machine, and reloads the page when
// a file in it changes. Takes a port, 8000 when there is none.
import { watch } from "node:fs";
import { readFile } from "node:fs/promises";
import { createServer } from "node:http";
import { extname, join, sep } from "node:path";

const root = join(import.meta.dirname, "src");
const port = Number(process.argv[2] ?? 8000);
if (!Number.isInteger(port) || port < 1 || port > 65535) {
  console.error("usage: ./run [port]");
  process.exit(2);
}

// Browsers refuse modules and stylesheets that come without their type
const types = {
  ".avif": "image/avif",
  ".css": "text/css; charset=utf-8",
  ".gif": "image/gif",
  ".html": "text/html; charset=utf-8",
  ".ico": "image/x-icon",
  ".jpg": "image/jpeg",
  ".js": "text/javascript; charset=utf-8",
  ".json": "application/json",
  ".mjs": "text/javascript; charset=utf-8",
  ".png": "image/png",
  ".svg": "image/svg+xml",
  ".wasm": "application/wasm",
  ".webp": "image/webp",
  ".woff2": "font/woff2",
};

// Added to the end of every page on its way out, the files stay as they are
const reloadScript = `<script>
  new EventSource("/reload").onmessage = () => location.reload();
</script>
`;

// The open connections to /reload, one per page
const pages = new Set();

function watchFiles() {
  let timer;
  const watcher = watch(root, { recursive: true }, () => {
    // One save can be several changes, wait until they are over
    clearTimeout(timer);
    timer = setTimeout(() => {
      // On Linux, Node loses track of a file once a save replaces it instead of
      // writing into it, so the watch starts over
      if (process.platform === "linux") {
        watcher.close();
        watchFiles();
      }
      for (const page of pages) {
        page.write("data: reload\n\n");
      }
    }, 50);
  });
}
watchFiles();

const server = createServer(async (request, response) => {
  if (request.url === "/reload") {
    response.writeHead(200, {
      "Content-Type": "text/event-stream",
      "Cache-Control": "no-store",
    });
    response.flushHeaders();
    pages.add(response);
    response.on("close", () => pages.delete(response));
    return;
  }
  try {
    const url = decodeURIComponent(request.url.split("?")[0]);
    const path = join(root, url.endsWith("/") ? `${url}index.html` : url);
    if (!path.startsWith(root + sep)) {
      throw new Error("outside src/");
    }
    const body = await readFile(path);
    const type = extname(path);
    response.writeHead(200, {
      "Content-Type": types[type] ?? "application/octet-stream",
      // A reload always shows the last edit
      "Cache-Control": "no-store",
    });
    response.end(type === ".html" ? body + reloadScript : body);
  } catch {
    console.error(`404 ${request.url}`);
    // With the script, so the page comes back once its file does
    response.writeHead(404, { "Content-Type": types[".html"] });
    response.end(`Not found\n${reloadScript}`);
  }
});

server.on("error", (error) => {
  console.error(
    error.code === "EADDRINUSE"
      ? `Port ${port} is in use, pass another one: ./run ${port + 1}`
      : error.message,
  );
  process.exit(1);
});
server.listen(port, "127.0.0.1", () => {
  // Not localhost, which can also mean ::1 and another program's server there
  console.log(`http://127.0.0.1:${port}`);
});
