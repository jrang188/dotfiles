_: {
  ## MUST SET ZSH AS DEFAULT SHELL
  programs.zsh = {
    enable = true;
    autocd = true;

    oh-my-zsh = {
      enable = true;
      plugins = [
        "git"
        "fnm"
        "bun"
        "kubectl"
        "helm"
        "terraform"
        "aws"
        "uv"
        "direnv"
        "tmux"
      ];
    };

    syntaxHighlighting.enable = true;
    autosuggestion.enable = true;

    initContent = ''
      [[ -f "$HOME/.config/op/plugins.sh" ]] && source "$HOME/.config/op/plugins.sh"
    '';
  };

  # `~/.local/bin` keeps its old precedence (first on PATH). The Go entries used
  # to be *appended* after the system PATH; they are now declared here instead,
  # which puts them ahead of it. Observably identical today: /usr/local/go does
  # not exist on either host and `go` is the nixpkgs one, so nothing was being
  # shadowed — but the order is now explicit rather than implied by shell code.
  home.sessionPath = [
    "$HOME/.local/bin"
    "/usr/local/go/bin"
    "$HOME/go/bin"
  ];
  home.sessionVariables.GOPATH = "$HOME/go";
}
