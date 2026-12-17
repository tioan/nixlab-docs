# About this documentation

> This documentation describes a private repo. The domain and internal addresses are replaced with example values: the domain with `homelab.example` ([RFC 2606](https://www.rfc-editor.org/rfc/rfc2606)), IPv4 per [RFC 5737](https://www.rfc-editor.org/rfc/rfc5737) (`192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`), IPv6 per [RFC 3849](https://www.rfc-editor.org/rfc/rfc3849) (`2001:db8::/32`), the tailnet name with `example-tailnet.ts.net`. The real mesh range is a /22 out of RFC 1918. Modules, documentation and build tooling were written together with Claude (Anthropic). License: [MIT](https://github.com/tioan/nixlab-docs/blob/main/LICENSE).

Audience: people who can read NixOS flakes, sops-nix and Terraform/OpenTofu. The tutorials assume less: they start from a checkout and explain each step.

## How it is organised

One tab per topic (Operate, Network & access, Secrets & keys, Services, Hosts & inventory). Every topic has up to four sections, after [Diátaxis](https://diataxis.fr/):

| Section | Kind of page | Answers |
| --- | --- | --- |
| Learn | tutorial | "Show me, step by step." The tutorials build on each other and run as NixOS VM tests. |
| Do | how-to | "How do I get this one task done?" |
| Understand | explanation | "Why is it built this way?" |
| Look up | reference | "What exactly is there?" |

A section a topic does not have yet is listed as missing on the topic's page, not filled with a placeholder.

## Two languages, two builds

Every page exists in English and German. The site is built twice: a private build with the real values and a few pages that stay private (host names, default subnets, the KVM bridge, the install guides), and a public build with example values instead of the domain and addresses. `nix flake check` checks that no private page and no link to one gets into the public build.

The sources are the Markdown files in `docs/site/<lang>/<topic>/<section>/`; the navigation is in `docs/zensical.<lang>.toml`.

Next: [Repository layout](../reference/repository.md).
