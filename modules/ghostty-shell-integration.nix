# Ghostty's prompt marks (OSC 133) for bash on every host: Cmd+triple-click
# in Ghostty (gusto, hosts/gusto/home.nix) then selects one command's output
# over SSH too, and Cmd+Up/Down jump between prompts. The script is a small
# file of its own (ghostty-osc133.bash) so it can be run in a real bash
# without Nix. Ghostty's own integration is not used: it ships in the
# ghostty package, which on Linux pulls in GTK; modules/base.nix takes only
# the terminfo output.
#
# programs.bash, not environment.interactiveShellInit: the latter is
# sourced by zsh as well, and the script is bash.
{ ... }:
{
  programs.bash.interactiveShellInit = builtins.readFile ./ghostty-osc133.bash;
}
