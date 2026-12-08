#!/usr/bin/env node
// Minimal CDP checks for the controlled content-filter and OOPIF fixtures.
// Requires Node 22+ (global WebSocket), a running Graphite with the
// chrome_devtools_remote socket forwarded, and the local HTTP servers from
// tests/runtime-content-filter.md.
//
// Usage:
//   node tests/cdp-runtime-check.mjs \
//     --devtools http://127.0.0.1:9223 \
//     --content-url http://127.0.0.1:8765/index.html \
//     --oopif-url http://127.0.0.1:8766/oopif/index.html

import process from "node:process";

function arg(name, fallback) {
  const index = process.argv.indexOf(`--${name}`);
  return index >= 0 && process.argv[index + 1] ? process.argv[index + 1] : fallback;
}

const DEVTOOLS = arg("devtools", "http://127.0.0.1:9223");
const CONTENT_URL = arg("content-url", "http://127.0.0.1:8765/index.html");
const OOPIF_URL = arg("oopif-url", "http://127.0.0.1:8766/oopif/index.html");

async function connect(url) {
  const ws = new WebSocket(url);
  const pending = new Map();
  const events = [];
  let nextId = 1;
  ws.addEventListener("message", (event) => {
    const message = JSON.parse(event.data);
    if (message.id && pending.has(message.id)) {
      const request = pending.get(message.id);
      pending.delete(message.id);
      if (message.error) request.reject(new Error(JSON.stringify(message.error)));
      else request.resolve(message.result || {});
    } else if (message.method) {
      events.push(message);
    }
  });
  await new Promise((resolve, reject) => {
    ws.addEventListener("open", resolve, { once: true });
    ws.addEventListener("error", reject, { once: true });
  });
  return {
    ws,
    events,
    send(method, params = {}) {
      const id = nextId++;
      const promise = new Promise((resolve, reject) => {
        pending.set(id, { resolve, reject });
      });
      ws.send(JSON.stringify({ id, method, params }));
      return promise;
    },
  };
}

async function waitForEvent(cdp, method, timeoutMs = 15000) {
  const started = Date.now();
  while (Date.now() - started < timeoutMs) {
    if (cdp.events.some((event) => event.method === method)) return;
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  throw new Error(`timeout waiting for ${method}`);
}

async function pageTarget() {
  const targets = await (await fetch(`${DEVTOOLS}/json/list`)).json();
  return targets.find((target) => target.type === "page") || targets[0];
}

async function browserTarget() {
  return (await (await fetch(`${DEVTOOLS}/json/version`)).json()).webSocketDebuggerUrl;
}

function frameUrls(frameTree, result = []) {
  if (frameTree.frame?.url) result.push(frameTree.frame.url);
  for (const child of frameTree.childFrames || []) frameUrls(child, result);
  return result;
}

async function contentFilterCheck(cdp) {
  await cdp.send("Page.enable");
  await cdp.send("Network.enable");
  await cdp.send("Network.setCacheDisabled", { cacheDisabled: true });
  await cdp.send("Runtime.enable");

  cdp.events.length = 0;
  await cdp.send("Page.navigate", { url: `${CONTENT_URL}?t=${Date.now()}` });
  await waitForEvent(cdp, "Page.loadEventFired");

  const evaluation = await cdp.send("Runtime.evaluate", {
    expression: "JSON.stringify(window.results)",
    returnByValue: true,
  });
  const controls = JSON.parse(evaluation.result.value || "{}");
  const requests = cdp.events
    .filter((event) => event.method === "Network.requestWillBeSent")
    .map((event) => event.params);
  const failures = cdp.events
    .filter((event) => event.method === "Network.loadingFailed")
    .map((event) => event.params);
  const adFailure = failures.find((failure) => {
    const request = requests.find((item) => item.requestId === failure.requestId);
    return request?.request.url.endsWith("/ads/cbr.js");
  });
  const wasm = await cdp.send("Runtime.evaluate", {
    expression: `(async () => {
      const bytes = Uint8Array.from([0, 97, 115, 109, 1, 0, 0, 0]);
      const result = await WebAssembly.instantiate(bytes);
      return result.instance instanceof WebAssembly.Instance;
    })()`,
    awaitPromise: true,
    returnByValue: true,
  });
  return {
    controls,
    adBlocked: adFailure?.blockedReason === "subresource-filter",
    adBlockedReason: adFailure?.blockedReason || null,
    requestCount: requests.length,
    wasmInstantiated: wasm.result.value === true,
  };
}

async function oopifCheck(pageCdp, browserCdp) {
  await pageCdp.send("Page.enable");
  pageCdp.events.length = 0;
  await pageCdp.send("Page.navigate", { url: OOPIF_URL });
  await waitForEvent(pageCdp, "Page.loadEventFired");
  await new Promise((resolve) => setTimeout(resolve, 800));

  const tree = await pageCdp.send("Page.getFrameTree");
  const urls = frameUrls(tree.frameTree);

  await browserCdp.send("Target.setDiscoverTargets", { discover: true });
  await new Promise((resolve) => setTimeout(resolve, 500));
  const targets = await browserCdp.send("Target.getTargets");
  const iframes = targets.targetInfos
    .filter((target) => target.type === "iframe")
    .map((target) => ({ url: target.url, targetId: target.targetId }));

  return {
    mainFrameUrls: urls,
    sameSiteInMainFrame: urls.some((url) => url.endsWith("/oopif/same.html")),
    crossSiteTargets: iframes.filter((iframe) => iframe.url.includes("/oopif/cross.html")),
  };
}

async function main() {
  const page = await pageTarget();
  if (!page?.webSocketDebuggerUrl) throw new Error("no page target found");
  const pageCdp = await connect(page.webSocketDebuggerUrl);
  const browserCdp = await connect(await browserTarget());
  try {
    const content = await contentFilterCheck(pageCdp);
    const oopif = await oopifCheck(pageCdp, browserCdp);
    console.log(JSON.stringify({ content, oopif }, null, 2));
    if (!content.controls.control1 || !content.controls.control2 || !content.adBlocked) {
      process.exitCode = 2;
    }
    if (!oopif.sameSiteInMainFrame || oopif.crossSiteTargets.length === 0) {
      process.exitCode = 3;
    }
    if (!content.wasmInstantiated) {
      process.exitCode = 4;
    }
  } finally {
    pageCdp.ws.close();
    browserCdp.ws.close();
  }
}

main().catch((error) => {
  console.error(error.stack || error);
  process.exitCode = 1;
});
