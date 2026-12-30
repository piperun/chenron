// Talks to the Chenron app on this computer. The other side is
// apps/chenron/lib/features/browser_extension/service/extension_server.dart.

const ADDRESS = "http://127.0.0.1:27836/v1/";
const TIMEOUT_MS = 10_000;

/** Why a request failed: "disconnected", "unreachable" or "refused". */
export class ChenronError extends Error {
  constructor(reason, message) {
    super(message);
    this.reason = reason;
  }
}

export async function isConnected() {
  return Boolean(await readCode());
}

export async function connect(code) {
  await chrome.storage.local.set({ code: code.trim() });
}

/** What Chenron knows about a page, and what it suggests for it. */
export function describePage(url, folderIds = []) {
  return send("page", { url, folderIds });
}

export function saveLink(url, tags, folderIds) {
  return send("links", { url, tags, folderIds });
}

async function readCode() {
  return (await chrome.storage.local.get("code")).code;
}

async function send(path, body) {
  const code = await readCode();
  // Anything else can't be sent in a header, and isn't a code anyway.
  if (!/^[\w-]+$/.test(code ?? "")) throw wrongCode();

  let response;
  let answer;
  try {
    response = await fetch(ADDRESS + path, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${code}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    answer = await response.json();
  } catch {
    throw new ChenronError(
      "unreachable",
      "Chenron isn't answering. Open it, and check that Settings → Browser " +
        "Extension is on.",
    );
  }

  if (response.status === 401) throw wrongCode();
  if (!response.ok) {
    throw new ChenronError(
      "refused",
      answer.error ?? "Something went wrong in Chenron.",
    );
  }
  return answer;
}

function wrongCode() {
  return new ChenronError(
    "disconnected",
    "Chenron doesn't accept this code. Copy it again from its settings.",
  );
}
