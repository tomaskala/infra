{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # System utilities
    coreutils
    diffutils
    gawk
    gnugrep
    gnused
    gnutar
    jq
    ripgrep
    rsync
    tree

    # Networking
    ldns
    nmap
    openssl
    whois
  ];
}
