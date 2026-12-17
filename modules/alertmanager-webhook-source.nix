# The path of a webhook receiver script in a store directory that also holds
# alertmanager_webhook.py, which it imports.
{ lib }:
script:
"${
  lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      (./. + "/${script}")
      ./alertmanager_webhook.py
    ];
  }
}/${script}"
