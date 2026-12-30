/**
 * Text field with chips below it: what is chosen, then the best suggestions.
 * Typing narrows the suggestions down.
 *
 * Options are `{ id, label }`. In a tag picker several can be typed at once,
 * separated by commas, and names that don't exist yet can be chosen too.
 */
export class Picker {
  static #suggestionCount = 8;

  #input;
  #chips;
  #isForTags;
  #onChange;
  #options = [];
  #chosen = new Map();

  constructor(section, { isForTags = false, onChange }) {
    this.#input = section.querySelector("input");
    this.#chips = section.querySelector(".chips");
    this.#isForTags = isForTags;
    this.#onChange = onChange;

    this.#input.addEventListener("input", () => {
      this.#render();
      this.#onChange();
    });
    this.#input.addEventListener("keydown", (event) => this.#onKeyDown(event));
  }

  get chosenIds() {
    return [...this.#chosen.keys()];
  }

  /** What is typed but not chosen yet. */
  get typed() {
    return this.#input.value.trim();
  }

  set options(options) {
    this.#options = options;
    this.#render();
  }

  focus() {
    this.#input.focus();
  }

  /** Chooses what is typed. Returns whether nothing is left over. */
  commitTyped() {
    const left = [];
    for (const part of this.#parts()) {
      if (!part) continue;
      const option = this.#find(part);
      if (option) this.#chosen.set(option.id, option);
      else left.push(part);
    }
    this.#input.value = left.join(", ");
    this.#render();
    this.#onChange();
    return left.length === 0;
  }

  #parts() {
    if (!this.#isForTags) return [this.typed];
    return this.#input.value
      .split(",")
      .map((part) => part.trim().replace(/^#/, ""));
  }

  /** The option called `text`. Otherwise a new tag, or the only match. */
  #find(text) {
    const wanted = text.toLowerCase();
    const option = this.#options.find((o) => o.label.toLowerCase() === wanted);
    if (option) return option;
    if (this.#isForTags) return { id: wanted, label: wanted };
    const matches = this.#matches(text);
    return matches.length === 1 ? matches[0] : undefined;
  }

  #onKeyDown(event) {
    if (event.isComposing) return;
    if (event.key === "Enter" && this.typed) {
      // Otherwise Enter submits the form.
      event.preventDefault();
      this.commitTyped();
    } else if (event.key === "ArrowDown") {
      event.preventDefault();
      this.#chips.querySelector("[aria-pressed=false]")?.focus();
    }
  }

  /** The options not chosen yet that contain `text`. */
  #matches(text) {
    const wanted = text.toLowerCase();
    return this.#options.filter(
      (option) =>
        !this.#chosen.has(option.id) &&
        option.label.toLowerCase().includes(wanted),
    );
  }

  #toggle(option) {
    if (!this.#chosen.delete(option.id)) {
      this.#chosen.set(option.id, option);
      // It takes the place of the text that led to it.
      const others = this.#parts().slice(0, -1);
      this.#input.value = others.map((part) => `${part}, `).join("");
    }
    this.#render();
    this.#onChange();
    this.focus();
  }

  #render() {
    const suggestions = this.#matches(this.#parts().at(-1)).slice(
      0,
      Picker.#suggestionCount,
    );
    this.#chips.replaceChildren(
      ...[...this.#chosen.values()].map((option) => this.#chip(option, true)),
      ...suggestions.map((option) => this.#chip(option, false)),
    );
  }

  #chip(option, isChosen) {
    const chip = document.createElement("button");
    chip.type = "button";
    chip.className = "chip";
    chip.textContent = (this.#isForTags ? "#" : "") + option.label;
    chip.setAttribute("aria-pressed", String(isChosen));
    chip.addEventListener("click", () => this.#toggle(option));
    return chip;
  }
}
