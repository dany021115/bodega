# Spec · dialogs

## KA8 · Escape closes Add app when nothing is installing

**The rule:** Add app is dismissible by Escape and by a click outside in every step but `installing`. While an installer runs, only its own buttons close it, as today.

**Scenarios:**
- On the form step, Escape closes the dialog, and the result is null.
- During `installing`, Escape leaves it open.
- A click outside does the same as Escape in both cases.

## KA9 · Escape on the update dialog means Not now

**The rule:** while the update is only `available`, Escape or a click outside closes the dialog and sends `UpdateEvent.dismiss()`, exactly as the "Not now" button. While `downloading` or `installing` (`isBusy`), neither closes it.

**Scenarios:**
- Phase `available`, Escape: the dialog closes, and the bloc receives `dismiss` once.
- Phase `downloading`, Escape: the dialog stays, and the bloc receives nothing.

## KA10 · Unsaved edits are not lost silently

**The dialogs:** Edit app, Run with options, Bottle variables, Report, Rename bottle and Windows user.

**The rule:**
- When any field differs from the value it opened with, a close by Escape, a click outside or the close × first asks "¿Descartar los cambios?" / "Discard changes?".
- **The answers:** "Descartar" / "Discard" closes the dialog without saving. "Seguir editando" / "Keep editing" goes back to it, with the text intact.
- With nothing changed, it closes at once, as today.
- **Saving and Cancel** never ask: Cancel is the user's explicit choice to drop the edits.

**Scenarios, for each of the six:**
- Open, type a character, Escape: the confirmation shows. "Seguir editando": the dialog is still open, with the character. Escape, then "Descartar": the dialog closes, and nothing is saved (the repository's save is not called).
- Open, Escape with no change: it closes, and no confirmation shows.
- Open, type, press the dialog's Cancel: it closes without asking.

## KA11 · Texts

New ARB keys, in en and es, with descriptions:

| Purpose | en | es |
|---|---|---|
| Discard title | Discard changes? | ¿Descartar los cambios? |
| Discard body | What you typed here is not saved. | Lo que escribiste aquí no se guarda. |
| Discard button | Discard | Descartar |
| Keep button | Keep editing | Seguir editando |
| Empty bottle button | Add the first app | Agregar la primera app |
| Setup engine button | Choose the engine file… | Elegir el archivo del motor… |
| Setup libraries button | Choose the libraries file… | Elegir el archivo de las librerías… |
| The bottle's Games section, as read (added in apply) | Games in this bottle | Juegos de esta botella |

Labels for icon-only controls reuse their tooltip's existing key. A new key is added only where a control had none.
