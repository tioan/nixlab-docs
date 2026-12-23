# Ghostty's prompt marks (OSC 133) for bash and zsh on every host:
# Cmd+triple-click in Ghostty (gusto, hosts/gusto/home.nix) then selects one
# command's output over SSH too, and Cmd+Up/Down jump between prompts. The
# scripts are small files of their own (ghostty-osc133.bash, .zsh) so they
# can be run in a real shell without Nix (scripts/ghostty-osc133). Ghostty's
# own integration is not used: it ships in the ghostty package, which on
# Linux pulls in GTK; modules/base.nix takes only the terminfo output.
#
# programs.bash and programs.zsh, not environment.interactiveShellInit: the
# latter is sourced by both shells, and each script is for one of them. The
# zsh line does nothing on a host without programs.zsh.enable.
{ ... }:
{
  programs.bash.interactiveShellInit = builtins.readFile ./ghostty-osc133.bash;
  programs.zsh.interactiveShellInit = builtins.readFile ./ghostty-osc133.zsh;
}
