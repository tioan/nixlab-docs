# Prose checks

The pages under `docs/site` and the blog drafts under `docs/blog-drafts` get two offline text checks: Vale blocks clear house-style violations, LanguageTool gives advice on grammar and spelling. Nothing is sent to a third-party service.

## What blocks { #blocks }

The flake check `prose-style` runs [Vale](https://vale.sh/) over the Markdown under `docs/site` and `docs/blog-drafts`. `just merge` builds it on the merge result, so a violation stops the merge before the push.

```sh
nix build .#checks.$(nix config show system).prose-style
```

Vale skips front matter, code blocks, code spans and URLs. The house style lives in `docs/prose/vale/` (`.vale.ini` and `styles/Lab/*.yml`) and has no dependency on the rest of the repository, so another repository can take it over unchanged.

Current rule: write "Hackspace" and "Makespace", never `Hackerspace`, `Makerspace` or `Hacker/Maker`. The message names the file and line and suggests the replacement, lower case in the middle of a sentence.

## What is advice { #advice }

`just prose` runs `ltex-cli-plus` (LanguageTool) and prints hints. It never fails because of them. The language comes from the path: `/en/` is checked as `en-US`, `/de/` as `de-DE`.

```sh
just prose                              # pages changed against origin/main
just prose docs/site/en/operate/how-to/hotfix.md
```

`just merge` prints the same hints for the files of the branch and goes on. Cached data goes under `$XDG_CACHE_HOME/ltex`.

Rules that only produced false positives on these pages are switched off in `docs/prose/prose.sh` (`UPPERCASE_SENTENCE_START`, `PREPOSITION_VERB`, `ZWISCHEN_BISSTRICH`, `LEERZEICHEN_NACH_VOR_ANFUEHRUNGSZEICHEN`, `DE_CASE`). Heading attribute lists such as `{ #id }` are stripped before checking.

## Add a word { #word }

One word list feeds the checker. Host, provider and service names come from `inventory.json` (with the German genitive `s`, for example `ursalias`). Product and project names go into `docs/prose/words.txt`, one per line.

## Add a rule { #rule }

1. Add a file `docs/prose/vale/styles/Lab/<Name>.yml`. A `substitution` rule with `level: error` blocks.
2. Add a test line to a docs page, run the check and confirm it fails with file and line.
3. Remove the test line and fix real hits in the same pull request.

Only rules without false positives get `level: error`. Anything uncertain belongs in the advisory part.
