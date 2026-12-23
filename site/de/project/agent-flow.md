# Übergabe zwischen den Agenten

Arbeit im Lab wandert zwischen Kiro, Claude Code und dem Nutzer über ein Issue und drei Felder des Projekts „nixlab backlog“, nicht über Labels oder Chat. Diese Seite zeigt den Ablauf als Bild; verbindlich sind die Regeln in `AGENTS.md` („Division of work between agents“), die Einzelheiten des Dispatchers stehen in `scripts/kiro-dispatch/README.md`, Kiros Grenzen und Übergabeschritte in [#617](https://github.com/admin/nixlab/issues/617), der Hintergrund in [#1337](https://github.com/admin/nixlab/issues/1337).

## Überblick

Jeder Kasten zeigt den Step, wer handelt (Agent) und was dort geschieht; seine Farbe sagt, wer handelt. Ein Klick auf einen Kasten führt zu seinem Abschnitt weiter unten, anderswo vergrößert er das Diagramm. Die Feldwerte sind die englischen des Boards.

<figure class="nx-diagram">
<svg viewBox="0 0 680 770" role="img" aria-label="Die Übergabe eines Issues zwischen Kiro, Claude Code und dem Nutzer: Ready, In progress, PR open, Merge, Deploy pending, Check pending und Done, mit den Nebenwegen für eine Frage, die Nacharbeit an einem PR, den Status Waiting und das Aufräumen am Ende eines Laufs" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-purple rect{fill:#eeedfe;stroke:#534ab7}.nx-purple .nx-t{fill:#26215c}.nx-purple .nx-s{fill:#534ab7}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<path class="nx-line" d="M160 76 V110"/><path class="nx-line" d="M156 104 L160 110 L164 104"/>
<path class="nx-line" d="M160 166 V200"/><path class="nx-line" d="M156 194 L160 200 L164 194"/>
<text class="nx-s" x="168" y="187">kiro-dispatch holt es ab</text>
<path class="nx-line" d="M160 256 V290"/><path class="nx-line" d="M156 284 L160 290 L164 284"/>
<text class="nx-s" x="168" y="277">PR gepusht</text>
<path class="nx-line" d="M160 346 V380"/><path class="nx-line" d="M156 374 L160 380 L164 374"/>
<text class="nx-s" x="168" y="367">Review fertig</text>
<path class="nx-line" d="M160 436 V470"/><path class="nx-line" d="M156 464 L160 470 L164 464"/>
<text class="nx-s" x="168" y="457">gemergt</text>
<path class="nx-line" d="M160 526 V560"/><path class="nx-line" d="M156 554 L160 560 L164 554"/>
<text class="nx-s" x="168" y="547">deployt</text>
<path class="nx-line" d="M160 616 V650"/><path class="nx-line" d="M156 644 L160 650 L164 644"/>
<text class="nx-s" x="168" y="637">Funktion bestätigt</text>
<path class="nx-line" d="M300 228 H380"/><path class="nx-line" d="M374 224 L380 228 L374 232"/>
<text class="nx-s" x="340" y="222" text-anchor="middle">Frage</text>
<path class="nx-line" d="M520 200 V166"/><path class="nx-line" d="M516 172 L520 166 L524 172"/>
<text class="nx-s" x="528" y="187">Claude Code fragt</text>
<path class="nx-line" d="M380 138 H300"/><path class="nx-line" d="M306 134 L300 138 L306 142"/>
<text class="nx-s" x="340" y="132" text-anchor="middle">Antwort</text>
<path class="nx-line" d="M300 308 H380"/><path class="nx-line" d="M374 304 L380 308 L374 312"/>
<text class="nx-s" x="340" y="302" text-anchor="middle">Änderungen</text>
<path class="nx-line" d="M380 328 H300"/><path class="nx-line" d="M306 324 L300 328 L306 332"/>
<text class="nx-s" x="340" y="344" text-anchor="middle">gepusht</text>
<a data-target="fields" tabindex="0" role="link" class="nx-gray"><rect x="20" y="20" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="44" text-anchor="middle">Issue (agent-task)</text><text class="nx-s" x="160" y="62" text-anchor="middle">Claude Code, nach dem OK des Nutzers</text></a>
<a data-target="pick-up" tabindex="0" role="link" class="nx-purple"><rect x="20" y="110" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="134" text-anchor="middle">Step Ready</text><text class="nx-s" x="160" y="152" text-anchor="middle">Agent Kiro · Status Ready</text></a>
<a data-target="pick-up" tabindex="0" role="link" class="nx-purple"><rect x="20" y="200" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="224" text-anchor="middle">Step In progress</text><text class="nx-s" x="160" y="242" text-anchor="middle">Agent Kiro · ein Lauf ohne Chat</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-teal"><rect x="20" y="290" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="314" text-anchor="middle">Step PR open</text><text class="nx-s" x="160" y="332" text-anchor="middle">Agent Claude · /agent-review</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-coral"><rect x="20" y="380" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="404" text-anchor="middle">Merge</text><text class="nx-s" x="160" y="422" text-anchor="middle">der Nutzer entscheidet</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-teal"><rect x="20" y="470" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="494" text-anchor="middle">Step Deploy pending</text><text class="nx-s" x="160" y="512" text-anchor="middle">Claude oder User · Deploy</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-teal"><rect x="20" y="560" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="584" text-anchor="middle">Step Check pending</text><text class="nx-s" x="160" y="602" text-anchor="middle">Claude oder User · Live-Prüfung</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-gray"><rect x="20" y="650" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="674" text-anchor="middle">Status Done</text><text class="nx-s" x="160" y="692" text-anchor="middle">Issue zu, mit Kommentar</text></a>
<a data-target="questions" tabindex="0" role="link" class="nx-coral"><rect x="380" y="110" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="134" text-anchor="middle">Nutzer antwortet</text><text class="nx-s" x="520" y="152" text-anchor="middle">zurück an Kiro: Ready oder PR open</text></a>
<a data-target="questions" tabindex="0" role="link" class="nx-teal"><rect x="380" y="200" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="224" text-anchor="middle">Step Question</text><text class="nx-s" x="520" y="242" text-anchor="middle">Agent Claude · nummeriert im Issue</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-purple"><rect x="380" y="290" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="314" text-anchor="middle">Nacharbeit</text><text class="nx-s" x="520" y="332" text-anchor="middle">Agent Kiro · PR open, gleicher Branch</text></a>
<a data-target="fields" tabindex="0" role="link" class="nx-gray"><rect x="380" y="470" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="494" text-anchor="middle">Status Waiting</text><text class="nx-s" x="520" y="512" text-anchor="middle">nur für Upstream oder einen Termin</text></a>
<a data-target="cleanup" tabindex="0" role="link" class="nx-gray"><rect x="380" y="560" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="584" text-anchor="middle">Ende eines Laufs</text><text class="nx-s" x="520" y="602" text-anchor="middle">aufräumen, den Rest in #1405 listen</text></a>
<g class="nx-purple"><rect x="20" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="42" y="743">Kiro handelt</text>
<g class="nx-teal"><rect x="140" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="162" y="743">Claude Code handelt</text>
<g class="nx-coral"><rect x="300" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="322" y="743">der Nutzer handelt</text>
<g class="nx-gray"><rect x="450" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="472" y="743">Anfang, Ende, Hinweise</text>
</svg>
</figure>

## Felder { #fields }

Das Projekt „nixlab backlog“ (Nummer 1) hält den Stand jedes Eintrags in drei Einzelauswahl-Feldern und seinem Status:

| Feld | Werte | Sagt |
| --- | --- | --- |
| Agent | `Kiro`, `Claude`, `Claude worker`, `User` | wer als Nächstes handelt. `Claude` ist immer eine interaktive Sitzung von Claude Code, `Claude worker` die ohne Chat ([#1563](https://github.com/admin/nixlab/issues/1563)). |
| Step | `Ready` → `In progress` → `PR open` → `Deploy pending` → `Check pending`, dazu `Question` | wo die Arbeit steht; `Question`, solange eine Frage auf Antwort wartet |
| Priority | `High`, `Normal`, `Low` | wie eilig; leer gilt als `Normal`, `High` soll selten sein |
| Status | `Ready`, `In progress`, `Done`, `Waiting` | `Ready` bis zum Start, `In progress` von der Abholung bis zur bestätigten Prüfung, `Done` danach. `Waiting` nur für etwas außerhalb: Upstream oder einen Wiedervorlage-Termin. |

Wartet etwas auf den Nutzer, heißt das `Agent = User`, nicht Status `Waiting`. Ein Issue wird erst geschlossen, wenn seine Funktion bestätigt ist; Commits und PRs schreiben deshalb `refs #n`, nie `fixes #n`. GitHub schließt bei jeder Form von `close`, `fix` oder `resolve` direkt vor einer Issue-Nummer, auch verneint; deshalb enthält kein PR-Titel, PR-Text und keine Commit-Message diese Wendung, und `/agent-review` meldet sie.

Claude Code schlägt jede Übergabe erst dem Nutzer vor und legt das Issue (Vorlage `agent-task`) erst nach seinem OK an, mit `Agent = Kiro` und `Step = Ready`. Gemischte Aufgaben werden geteilt: Kiro bekommt den Teil, den es kann, Claude Code den Rest.

## Abholung { #pick-up }

`kiro-dispatch` läuft auf dem Arbeits-Mac alle 15 Minuten und startet Kiro von selbst, ohne Chat und in einer Sandbox:

- Es nimmt Einträge mit `Agent = Kiro` und `Step = Ready`, oder `Step = PR open` für die Nacharbeit an Kiros eigenem PR. Reihenfolge: erst Priority, dann Nacharbeit vor neuer Arbeit, dann die Warteschlange in [#1405](https://github.com/admin/nixlab/issues/1405), dann die Issue-Nummer.
- Drei Grenzen (seit [#2150](https://github.com/admin/nixlab/issues/2150)). Build-Lane: höchstens 12 offene PR-Plätze von Kiro (einer je Issue, `PR_SLOT_LIMIT`); ist sie voll, startet kein neuer Build-Lauf, und ein Eintrag mit `High` darf einen dreizehnten Platz nehmen. In progress: höchstens 2 Einträge `Agent = Kiro` in `In progress` (`IN_PROGRESS_LIMIT`), der laufende und einer, den ein Absturz zurückgelassen hat. Plan-Lane: solange die Build-Lane voll ist, startet der Dispatcher einen reinen Planlauf für den nächsten `Ready`-Eintrag ohne Plan. Er legt keinen Branch, keinen Commit und keinen PR an, schreibt einen Plan-Kommentar mit der Markierung `<!-- kiro-plan -->` und höchstens 4 nummerierten Fragen (`<!-- kiro-plan: more -->`, wenn weitere Punkte auf eine spätere Runde warten) und setzt `Agent = Claude, Step = Question`; ein Thema ohne Entscheidung bekommt einen kurzen Plan und bleibt `Kiro / Ready`. Solange 15 Issues mit einem Kiro-Plan in `Question` warten, startet kein Planlauf (`OPEN_QUESTION_LIMIT`). Einträge von Claude Code oder dem Nutzer und Einträge mit Status `Waiting` zählen nicht. Nacharbeit startet an jeder Grenze, weil sie keinen Eintrag hinzufügt.
- Beim Abholen setzt es `Step` und Status auf `In progress`. Ein Lauf bearbeitet ein Issue, in einem eigenen Worktree. Kiro erledigt sofort jeden Teil, den es kann; eine Frage hält nur den Teil auf, um den es geht.
- Der Worker kann das Projekt nicht schreiben: Er nennt die gewünschten Felder in einer Ergebnisdatei, der Dispatcher setzt sie und liest sie zurück (nie `Agent = Kiro`, nie einen Status).

Für die Dauer eines Laufs schalten beide Dispatcher [Clamshell](https://clamshell.dev/) scharf, wenn es aus ist, damit das Zuklappen des Deckels den Worker nicht anhält, und danach wieder ab; eine Sitzung, die jemand anderes scharf geschaltet hat, bleibt. Der Ausschalter und die Fehlerfälle stehen in [`scripts/kiro-dispatch/README.md`](https://github.com/admin/nixlab/blob/main/scripts/kiro-dispatch/README.md).

Zum Debuggen und Steuern des Dispatchers von gusto aus siehe [Dispatch-Mailbox](dispatch-mailbox.md).

Der Claude-Worker ohne Chat (`kiro-dispatch --backend claude`, auf gusto) arbeitet genauso für Einträge mit `Agent = Claude worker`, mit einer Grenze von 1 eigenen Eintrag; solange der Modus in [#1405](https://github.com/admin/nixlab/issues/1405) `kiro-over-budget` ist, nimmt er auch Kiros `Ready`-Einträge.

## Modus { #mode }

Wird bei einem Agenten die Kapazität knapp, übernimmt der andere bereite Arbeit, immer mit der Wahl des Nutzers bei jedem Wechsel. Der Modus ist die Zeile `Mode: normal | kiro-over-budget | claude-near-limit (date, …)` am Anfang von [#1405](https://github.com/admin/nixlab/issues/1405), nur von `/rebalance` geschrieben; eine Zeile, die älter als 2 Tage ist, gilt als `normal`.

- **`kiro-over-budget`** (Kiro über 100 % seiner Plan-Credits): bereite Kiro-Einträge können auf `Agent = Claude` gehen, und der Claude-Worker nimmt Kiros `Ready`-Einträge selbst. Kiros Dispatcher macht dann nur noch Nacharbeit. Nimmt der Nutzer die Überschreitung hin, steht `overage accepted` in der Zeile, und der Modus zählt als `normal`, bis Kiro wieder in seinem Plan liegt.
- **`claude-near-limit`** (Claude bei 80 % der Woche oder mehr, mehr als ein Tag bis zum Reset): Einträge, die nicht nur Claude kann, gehen zurück an Kiro. Gelten beide Modi, gewinnt `claude-near-limit`.
- **Startbedingung des Claude-Workers:** Ein Lauf beginnt nur, solange Claudes Wochenlimit in einer höchstens 6 h alten Messung unter 60 % liegt. Nur im Burn-Modus, einem lokalen Schalter auf gusto, den allein der Nutzer setzt, hat er kein WIP-Limit, startet unter 95 % und nimmt Kiros `Ready`-Einträge vom Ende der Warteschlange.

## Fragen { #questions }

Kiro fragt den Nutzer nie direkt, in keinem Chat und nicht über `Agent = User`:

1. Ein Plan für eine große Änderung, ein unklarer Punkt oder jede andere Frage kommt als Kommentar ins Issue, die Fragen nummeriert, jede mit den Optionen, die Kiro sieht.
2. Der Eintrag geht auf `Agent = Claude, Step = Question`.
3. Claude Code bringt die Fragen zum Nutzer (auf Deutsch, Optionen 1a/1b) und schreibt die Antworten zurück ins Issue.
4. Es gibt zurück mit `Agent = Kiro` und `Step = Ready`, oder `PR open` für Nacharbeit an seinem offenen PR. Nie `In progress`: Der Dispatcher nimmt einen solchen Eintrag nicht auf, und er blockiert einen von Kiros zwei Plätzen.

## Review und Nacharbeit { #review }

Mit offenem PR (Titel `Kiro: …`, `refs #n`, ein Abschnitt `## Claude steps`) steht der Eintrag auf `Agent = Claude, Step = PR open`. Claude Code prüft ihn zuerst (`/agent-review`), dann entscheidet der Nutzer:

- **Änderungen nötig:** Das Review kommt in den PR, der Eintrag zurück auf `Agent = Kiro, Step = PR open`. Der Dispatcher behandelt das als Nacharbeit: Er merget `origin/main` in den Branch des PRs, Kiro arbeitet die Kommentare auf diesem Branch ein und pusht ohne Force, und der Eintrag kehrt auf `Agent = Claude, Step = PR open` zurück.
- **PRs des Claude-Workers:** Titel `Claude worker: …`, Branch `claudew-*`, mit `refs #n` und `## Claude steps` wie bei Kiro. Sie werden mit `/agent-review --claude` geprüft; die Nacharbeit geht zurück auf `Agent = Claude worker, Step = PR open`.
- **Öffentliche Repos** (`public: true`): Kein PR nennt einen Agenten. Der Branch heißt `task-<n>-<slug>`, der Titel ist konventionell (`docs:`, `fix:`, `feat:`), und der Abschnitt heißt `## Maintainer steps` mit demselben Inhalt. Dispatcher, `/agent-inbox` und `/agent-review` finden diese PRs am Branch-Präfix und am Board-Eintrag, nicht am Titel.
- **Automatische Rückgaben:** Bevor der Nutzer einen PR sieht, gehen zwei Fälle ohne Rückfrage an den Worker zurück (nicht in öffentlichen Repos): ein PR mit Konflikt zu `main` (der Nacharbeitslauf merged `main`) und Punkte, die der Worker ändern muss, höchstens zweimal je PR; danach entscheidet der Nutzer.
- **Merge:** Der Nutzer merget. Sonst merget niemand, und kein Agent pusht nach `main`.

## Merge, Deploy und Prüfung { #deploy }

Nach dem Merge steht der Eintrag auf `Agent = Claude, Step = Deploy pending`, oder `Agent = User`, wo nur der Nutzer handeln kann (zum Beispiel `install.sh` auf dem Arbeits-Mac). Claude Code führt das Deploy aus (`just try-confirm`, `just mac-switch`) und die Schritte unter `## Claude steps`, dann `Step = Check pending`, bis die Funktion bestätigt ist. Erst dann bekommt das Issue den Status `Done` und wird geschlossen, mit einem Kommentar, der sagt, was geprüft wurde. Lässt sie sich noch nicht bestätigen, bleibt das Issue offen und hält die ausstehende Prüfung fest.

## Aufräumen { #cleanup }

Am Ende eines Laufs entfernt der Dispatcher ohne Nachfrage nur, was dieser Lauf angelegt hat und nicht mehr braucht: seinen Worktree, sobald der Branch gepusht und der Baum sauber ist, und lokale Branches, die er angelegt hat und deren PR mit genau diesem Commit gemergt ist. Nie automatisch entfernt: nicht committete oder nicht gepushte Arbeit, alles auf Lab-Hosts, alles, was ein anderer Lauf oder eine andere Sitzung noch brauchen kann, und jedes endgültige Löschen. Das steht in Kiros Koordinations-Issue, [#1405](https://github.com/admin/nixlab/issues/1405); Claude Code prüft diese Liste zu Beginn jeder Sitzung und wöchentlich und fragt den Nutzer.
