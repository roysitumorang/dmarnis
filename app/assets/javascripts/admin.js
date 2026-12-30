document.addEventListener("submit", (event) => {
  const source = event.submitter?.dataset.confirm || event.target.dataset.confirm;
  if (source && !confirm(source)) event.preventDefault();
});

document.querySelectorAll(".sortable").forEach((list) => {
  let dragged;

  const save = async () => {
    const body = new FormData();
    [...list.children].forEach((item) => body.append("ids[]", item.dataset.id));
    const response = await fetch(list.dataset.sortUrl, {
      method: "POST", body, headers: { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content ?? "" },
    }).catch(() => null);
    if (!response?.ok) alert("The new order couldn't be saved. Reload the page and try again.");
  };

  list.addEventListener("dragstart", (event) => { dragged = event.target.closest("li"); });
  list.addEventListener("dragover", (event) => {
    const over = event.target.closest("li");
    if (!dragged || !over || over === dragged) return;
    event.preventDefault();
    const box = over.getBoundingClientRect();
    over[event.clientY > box.top + box.height / 2 ? "after" : "before"](dragged);
  });
  list.addEventListener("dragend", () => { if (dragged) save(); dragged = null; });

  list.addEventListener("click", (event) => {
    const button = event.target.closest("[data-move]");
    if (!button) return;
    const item = button.closest("li");
    const other = button.dataset.move < 0 ? item.previousElementSibling : item.nextElementSibling;
    if (!other) return;
    other[button.dataset.move < 0 ? "before" : "after"](item);
    button.focus();
    save();
  });
});

// Keeps a copy of the article form on the server while someone is writing.
document.querySelectorAll("form[data-autosave]").forEach((form) => {
  const url = form.elements.autosave_id.dataset.url;
  const status = form.querySelector("[data-autosave-status]");
  const token = document.querySelector("meta[name=csrf-token]")?.content ?? "";
  const read = () => new URLSearchParams([...new FormData(form)].filter(([name]) => name.startsWith("article["))).toString();
  let saved = read();
  let timer, request;
  let leaving = false;

  const save = async (keepalive = false) => {
    clearTimeout(timer);
    const body = read();
    if (leaving || body === saved) return;
    request?.abort();
    const current = (request = new AbortController());
    try {
      const response = await fetch(url, {
        method: "PUT", body, keepalive, redirect: "manual", signal: current.signal,
        headers: { "X-CSRF-Token": token, "Content-Type": "application/x-www-form-urlencoded" },
      });
      if (!response.ok) throw new Error(response.status);
      saved = body;
      status.textContent = `Unsaved copy kept at ${new Date().toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}.`;
    } catch (error) {
      if (error.name === "AbortError") return;
      status.textContent = "Couldn't keep a copy of your changes. Save the article before closing this tab.";
      timer = setTimeout(save, 15000);
    }
  };

  form.addEventListener("input", () => { clearTimeout(timer); timer = setTimeout(save, 2000); });
  form.addEventListener("submit", () => { leaving = true; clearTimeout(timer); request?.abort(); });
  document.addEventListener("visibilitychange", () => {
    // Browsers limit requests that outlive the page to 64 KB.
    if (document.visibilityState === "hidden") save(read().length < 60000);
  });
  window.addEventListener("beforeunload", (event) => { if (!leaving && read() !== saved) event.preventDefault(); });
});
