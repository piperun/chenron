import {
  ChenronError,
  connect,
  describePage,
  isConnected,
  saveLink,
} from "./chenron.js";
import { Picker } from "./picker.js";

const CLOSE_AFTER_MS = 1200;

const element = (id) => document.getElementById(id);
const connectForm = element("connect");
const saveForm = element("save");
const submit = element("submit");

const tags = new Picker(element("tags"), {
  isForTags: true,
  onChange: onEdited,
});
const folders = new Picker(element("folders"), { onChange: onFoldersChanged });

let url = "";
let isSavedAlready = false;
let isSaving = false;
let defaultFolderHint = "";
let suggestedFor = "";

connectForm.addEventListener("submit", async (event) => {
  event.preventDefault();
  await connect(element("code").value);
  await load();
});
saveForm.addEventListener("submit", (event) => {
  event.preventDefault();
  save();
});
element("retry").addEventListener("click", load);

await start();

async function start() {
  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  url = tab?.url ?? "";
  element("page-title").textContent = tab?.title || "Save to Chenron";
  element("page-url").textContent = url;
  await load();
}

async function load() {
  if (!(await isConnected())) return showConnect();
  try {
    showPage(await describePage(url));
  } catch (error) {
    showError(error);
  }
}

function showPage(page) {
  isSavedAlready = page.saved !== null;
  show(saveForm);
  setText("saved-as", isSavedAlready ? describeSaved(page.saved) : "");

  const savedTags = new Set(page.saved?.tags);
  const savedFolders = new Set(page.saved?.folders.map((f) => f.id));
  const defaultFolder = page.folders.find((f) => f.id === page.defaultFolderId);
  defaultFolderHint =
    isSavedAlready || !defaultFolder
      ? ""
      : `Without a folder it goes into ${defaultFolder.title}.`;

  offerTags(page.tags.filter((name) => !savedTags.has(name)));
  folders.options = page.folders
    .filter((folder) => !savedFolders.has(folder.id))
    .map((folder) => ({ id: folder.id, label: folder.title }));

  submit.textContent = isSavedAlready ? "Add to saved link" : "Save";
  updateForm();
  tags.focus();
}

function describeSaved({ tags, folders }) {
  const where = folders.map((folder) => folder.title).join(", ");
  const labels = tags.map((name) => `#${name}`).join(" ");
  return ["Saved already", where && ` in ${where}`, labels && `: ${labels}`]
    .filter(Boolean)
    .join("");
}

function offerTags(names) {
  tags.options = names.map((name) => ({ id: name, label: name }));
}

function onEdited() {
  setText("message", "");
  updateForm();
}

/** The tags used in the chosen folders come first. */
async function onFoldersChanged() {
  onEdited();
  const folderIds = folders.chosenIds;
  const key = folderIds.join();
  if (key === suggestedFor) return;
  suggestedFor = key;
  try {
    const page = await describePage(url, folderIds);
    if (key !== suggestedFor) return;
    const savedTags = new Set(page.saved?.tags);
    offerTags(page.tags.filter((name) => !savedTags.has(name)));
  } catch {
    // The suggestions stay as they were. Saving tells what is wrong.
  }
}

function updateForm() {
  const hasFolder = folders.chosenIds.length > 0;
  setText("default-folder", hasFolder ? "" : defaultFolderHint);

  // There is nothing to do for a saved page until something is added.
  const isEmpty =
    !tags.typed &&
    !folders.typed &&
    !hasFolder &&
    tags.chosenIds.length === 0;
  submit.disabled = isSaving || (isSavedAlready && isEmpty);
}

async function save() {
  if (isSaving || submit.disabled) return;
  tags.commitTyped();
  if (!folders.commitTyped()) {
    showMessage(`There is no folder called “${folders.typed}”.`, "error");
    folders.focus();
    return;
  }

  isSaving = true;
  updateForm();
  try {
    const saved = await saveLink(url, tags.chosenIds, folders.chosenIds);
    const where = saved.folders.map((folder) => folder.title).join(", ");
    show(null);
    showMessage(`Saved in ${where}.`, "success");
    setTimeout(() => window.close(), CLOSE_AFTER_MS);
  } catch (error) {
    showError(error);
  } finally {
    isSaving = false;
    updateForm();
  }
}

function showConnect() {
  show(connectForm);
  element("code").focus();
}

function showError(error) {
  if (!(error instanceof ChenronError)) throw error;
  if (error.reason === "disconnected") {
    showConnect();
  } else if (error.reason === "unreachable" && saveForm.hidden) {
    show(null);
    element("retry").hidden = false;
  }
  // Otherwise the form stays, so that nothing has to be entered again.
  showMessage(error.message, "error");
}

function showMessage(text, className) {
  element("message").className = className;
  setText("message", text);
}

/** Shows only `form`, and no message. */
function show(form) {
  connectForm.hidden = form !== connectForm;
  saveForm.hidden = form !== saveForm;
  element("retry").hidden = true;
  setText("message", "");
}

function setText(id, text) {
  element(id).textContent = text;
  element(id).hidden = !text;
}
