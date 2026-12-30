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
