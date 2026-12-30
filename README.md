# Chenron

A desktop-focused link and bookmark manager. Similar in spirit to
[Karakeep](https://github.com/karakeep-app/karakeep), but local-first.

## Features

* Desktop support - runs on Linux and Windows (macOS untested, volunteers welcome)
* All data stored locally via SQLite
* Hierarchical folder storage (folders within folders)
* Tag support for both links and folders
* Customizable UI with theme support
* Browser extension for Chrome, Edge and Firefox to save the page you are on
* Import and export bookmarks as standard HTML (Netscape format), compatible with all major browsers
* Full database export and import for backup and migration
* Experimental archive.org / archive.is support to reduce link rot

## Keyboard shortcuts

You can change them in Settings → Shortcuts. On macOS, the default is Cmd
instead of Ctrl.

| Keys | Action |
| --- | --- |
| Ctrl+N | Add a link; in an open folder, into that folder |
| Ctrl+K | Go to the search |
| Ctrl+S | Save |

## Browser extension

Saves the page you are on, with tags and folders suggested for its site. It
talks only to Chenron on the same computer, so Chenron has to be running.

1. Download `chenron-<version>-browser-extension.zip` from the
   [releases](https://github.com/piperun/chenron/releases) and extract it into a
   folder you keep: the browser loads it from there. It isn't in the browser
   stores yet.
   - Chrome, Edge: open `chrome://extensions`, turn on Developer mode, choose
     *Load unpacked* and pick the folder.
   - Firefox (140 or later): open `about:debugging#/runtime/this-firefox`,
     choose *Load Temporary Add-on* and pick `manifest.json`. Firefox removes it
     when it closes, because the extension isn't signed yet.
2. In Chenron, open Settings → Browser Extension, turn it on and copy the code.
3. Click Chenron in the browser's toolbar, or press Alt+Shift+K, and paste the
   code.

From then on Alt+Shift+K and Enter saves a page.

To update it, replace the files in the same folder and reload the extension on
the browser's extensions page. When working on it, load `apps/browser_extension`
instead of the zip.

## Who should use Chenron?

Honestly, [Karakeep](https://github.com/karakeep-app/karakeep) is
probably more battle-tested if you want a self-hosted solution.

Chenron exists because none of the existing bookmark managers quite
fit what I wanted in terms of UX and workflow.

If that resonates, give it a try.

## Roadmap

Chenron v1.0 is the first stable release as a bookmark manager.

As such the current focus is on ensuring stability, in terms of:
- Usability
- Ensuring edge cases are handled
- Fixing bugs
- Adding only features to current established 0.x-1.0 features

Future milestones (v1.x) will focus on adding in new bleeding edge features such as:
- document support (Markdown)
- AI-assisted tagging (local or via API)
- JSON import/export for power users.

These will not be versioned differently from the current focus area.

Once these features are implemented we will transition to 2.x.

## Working on a dashpub package

The `vibe` theming package lives in
[dashpub](https://codeberg.org/0xdev/dashpub), a shared package repository,
and Chenron takes it as a git dependency pinned to a commit. It is no longer
a workspace member, so a local edit to `vibe` does not show up here until the
pin moves.

To get a tight local loop, point the resolution at your dashpub checkout:

```yaml
# In chenron_project/pubspec.yaml, while working on vibe locally.
# Never commit this block.
dependency_overrides:
  vibe:
    path: ../../codeberg/dashpub/packages/vibe
```

The path is relative to `chenron_project/pubspec.yaml`, and assumes dashpub
sits with the other Codeberg repositories in a `codeberg` directory beside
the Flutter directory that holds this repository. Adjust it to match your
layout.

This block must not be committed. It resolves `vibe` from a working copy that
only you have, so anyone else who checks it out gets a build that cannot
resolve. Remove it before committing, and land the vibe change in dashpub,
then move the pin in `apps/chenron/pubspec.yaml`.

---

*This project was built with AI assistance.*
