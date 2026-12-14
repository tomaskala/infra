{
  config,
  pkgs,
  inputs,
  ...
}:

let
  hostName = "bob";
  hostDomain = "${hostName}.the-great-northern.com";
  mediaDir = "/mnt/media";
in
{
  imports = [
    ./disko-config.nix
    ./hardware-configuration.nix
    ../../modules/nix.nix
    ../../modules/programs.nix
    ../../modules/nixos-server/audiobookshelf.nix
    ../../modules/nixos-server/authelia.nix
    ../../modules/nixos-server/forgejo.nix
    ../../modules/nixos-server/healthchecks.nix
    ../../modules/nixos-server/homepage.nix
    ../../modules/nixos-server/jellyfin.nix
    ../../modules/nixos-server/monitoring.nix
    ../../modules/nixos-server/navidrome.nix
    ../../modules/nixos-server/paperless.nix
    ../../modules/nixos-server/readeck.nix
    ../../modules/nixos-server/tailscale.nix
  ];

  config = {
    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };

    system.stateVersion = "26.11";
    nixpkgs.config.allowUnfree = true;
    hardware.enableAllFirmware = true;

    fileSystems.${mediaDir} = {
      device = "//10.0.50.11/Media";
      fsType = "cifs";
      options =
        let
          automount = [
            "x-systemd.automount" # Automatically mount upon first access.
            "noauto" # Do not mount when the machine starts.
            "x-systemd.idle-timeout=3600" # Automatically disconnect after being idle.
            "x-systemd.device-timeout=30s" # Wait for this long for the device to show up.
            "x-systemd.mount-timeout=30s" # Wait for this long for the mount command to finish.
            "ro" # Mount as a read-only filesystem.
          ];

          security = [
            "credentials=${config.sops.secrets."nas/smb-credentials".path}"
            "seal" # Use encryption (requires at least SMB 3.0).
            "nosuid" # Ignore setuid/setgid bits and file capabilities from the share.
            "nodev" # Ignore device nodes on the share, so crafted files can't access hardware.
            "noexec" # Block executing files directly from the share.
            "vers=3.1.1" # Require SMBv3.1.1.
          ];
        in
        [
          (builtins.concatStringsSep "," (automount ++ security))
        ];
    };

    sops = {
      defaultSopsFile = ./secrets.yaml;
      age.keyFile = "/etc/sops/sops-nix.key";

      secrets = {
        "users/tomas".neededForUsers = true;
        "users/root".neededForUsers = true;

        "acme/env" = { };
        "nas/smb-credentials" = { };
        "prometheus/snmp-env" = { };
      };
    };

    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      extraSpecialArgs = { inherit inputs; };
      users.tomas = ./tomas.nix;
    };

    users = {
      mutableUsers = false;

      users = {
        root.hashedPasswordFile = config.sops.secrets."users/root".path;

        tomas = {
          isNormalUser = true;
          hashedPasswordFile = config.sops.secrets."users/tomas".path;
          extraGroups = [ "wheel" ];
          openssh.authorizedKeys.keys = [
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBviQmhfUXTCnR5q/OFMfsbRNoYrbODXGo+ddvFZsp5K tomas@blacklodge"
            "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAMDiwqQ5VBlmFwyj36hLtilsjtWuLrpgujBsU6Dednqi+EiyVCvvgEMdoJ0VbInSES2Uzlmp0J8xJkjUZ0kIyyNDcIu78SyN9Sz7gAY/wo1CMvNIhX2m4dnXRY9i7o6nCodzlG9CjCVElDNwXPGjAw8meHBCgxgoINJ34BGWGP0n5Y3SaBbJ1+WkgcbSOxWvV8gWYwM5NtddXtckThlBeWvwbsbtiF1NkWu+JY1cEYG+2RSw1P6ztUDubSlRV3h0grJgJk2D5Ie0Sesrv72hRsbExTZ+kC4pMIrDJYaKlVtmk10KnnBEZS7WmnV/PIjvXIV+sEa4zSZhkQxl27MabhaE4zOIYIKJxqz57WEAu4t1d8quWHCcs+UnelJrNJ1E3A9RyNYjyJP3JFW8IG7JdNf7OSeymkWrwZdlknpaO62ZUbW5eaDddqBDSn3SkL1yDtt6uwHBLGF1IvwVct7fJEQXGIze1tGPEs+qKrFlp4pHMbaNV2GoSCzak44jITkEo7UxkaGZ7CW/Jam/AW9saWe1CHgy9l8drikkvkFqbnKtzOlZ33ZlR22LGOs1Fn9+7Fr2pddjCgvH469vCmrYH2U+1ySr7O/PVhC0Mn5CHWKL/Smy+MeTLhDrstV6WZh/HOuXi3Sl78+DVLzzGmGe7/kyEhzS1SeOy6C06yIxBedTDJ1YEsDYfvCZEWiDobu80zTEtAlRBVFRD7O3dLWVT0u9FGjRrrWBzoqGWYHN8CpzfP6DfLWK5v2et5z/BUZ8gPskRH3d1H6IQ5ZVWmE2ghI0vwI1SZQLd8DV25/2FiPEf+aiZyGzQxDhxdm3LFOG3ssXGaUWpoH3DBFK4GQcbxDHpCdH9VLAy4KP1Oxg3ZZqHojwkstquVEQw+97ahA3/dPRCY/S1h5ca2z/4oEfUCGIl5LJwR8DFl55Q8klulNMRTTz2FmOYcfyUSHOWofXQtiqztyjEZzNt27/G0TQSRV1kDNwjWSvn0ks4Q2IJxPJiTKxjdw7sMnWqRuAKu+825iSX3h/zfer+e3p2TpckZkSyIPwwube1EZwaFP/H5SnImr4FuC1wB8Z7OTnVXCExUP/iAkLL5Sd5L+1Cgp0yF8K9tI4MCoX5pnD8UWmGNIBm6NEQMw7YYiIzj+02Cn4bdkcL3LUXBVYqCRistB7/R2AiJerWlqHjms88oa8BBINVGhqMfKoeN2d7TvNllLx1IiCdFNdqbLMWp3rZQ91DidP6tAUL7Wrnj2Cb96mrZTsOCagGmSjnhbKAXzT66wDRBHBr2duo9iyPOZbKXuB/tWEY8kRiHSbQuDuHaghJjHNadbMT1SoaVuwLIWQVTFkV/SzrzNCgJtYKQRn5jGDhllwGOpIC0yYs8qUOV2kP+oGQjLjCuDHQybm6nJnp/0QnUVyG03lj70dK61lwx6nEyNHneDVXxeOTUSqefGzfg7WWZsHsh/UAxnVccBYA8PM7F76z/FlyiUCeClj8vzMk5QBg+MGO8M2/fOMdz4g4qdaRBoDHIZ05w94E55IA9M1+tA90oCj3M0qy/4q6bJwALRe52Hl6vOlmu3z9nR3Kfot5krm1LYPuic7vkqOWVK0vHdsb2Rxczy5wUk54hEepOIUafc2Fqhy7LPDIaPjwUAYbaU3YqulQ5f5RWd5nZmXjwU52t1wZE9o4jVJp5YQlbkRQv7Eiqj742uygabdNSMi9W122RJWOG1OV6mPsS3ZEDSKoBu7DVvJd5njXV5o4hIV5nVW8R30U3sPhE2mv9tDCT3MdjRGH45DGPjMz3Rc3 tomas@gordon"
          ];
        };
      };
    };

    time.timeZone = "Europe/Prague";
    i18n.defaultLocale = "en_US.UTF-8";

    programs = {
      git.enable = true;
      htop.enable = true;

      tmux = {
        enable = true;
        baseIndex = 1;
        clock24 = true;

        extraConfigBeforePlugins = ''
          # ============================================= #
          # Start with defaults from the Sensible plugin  #
          # --------------------------------------------- #
          run-shell ${pkgs.tmuxPlugins.sensible.rtp}
          # ============================================= #
        '';
      };

      neovim = {
        enable = true;
        defaultEditor = true;
        vimAlias = true;
        withNodeJs = false;
        withPython3 = false;
        withRuby = false;
      };
    };

    environment = {
      enableAllTerminfo = true;

      systemPackages = with pkgs; [
        cifs-utils # Needed for mounting NAS using SMB.
      ];
    };

    networking = {
      inherit hostName;
      hostId = "527acb68";

      firewall.enable = true;
      nftables.enable = true;
    };

    security = {
      sudo = {
        enable = true;
        execWheelOnly = true;
      };

      acme = {
        acceptTerms = true;
        defaults.email = "public+acme@tomaskala.com";

        certs.${hostDomain} = {
          dnsProvider = "cloudflare";
          environmentFile = config.sops.secrets."acme/env".path;
          extraDomainNames = [ "*.${hostDomain}" ];
        };
      };
    };

    services = {
      caddy = {
        openFirewall = true;
        enableReload = false;

        globalConfig = ''
          admin off
        '';
      };

      chrony = {
        enable = true;
        enableNTS = true;

        servers = [
          "time.cloudflare.com"
          "1.ntp.ubuntu.com"
          "2.ntp.ubuntu.com"
          "3.ntp.ubuntu.com"
          "4.ntp.ubuntu.com"
        ];
      };

      fwupd.enable = true;

      openssh = {
        enable = true;
        openFirewall = true;

        settings = {
          X11Forwarding = false;
          GatewayPorts = "no";
          PermitRootLogin = "no";
          KbdInteractiveAuthentication = false;
          PasswordAuthentication = false;
        };
      };

      prometheus = {
        exporters = {
          node = {
            enable = true;
            listenAddress = "127.0.0.1";
          };

          snmp = {
            enable = true;
            listenAddress = "127.0.0.1";
            configurationPath = ./snmp.yml;
            environmentFile = config.sops.secrets."prometheus/snmp-env".path;
          };

          smartctl = {
            enable = true;
            listenAddress = "127.0.0.1";
          };
        };

        scrapeConfigs = [
          {
            job_name = "node";
            static_configs = [
              {
                targets = [
                  "127.0.0.1:${builtins.toString config.services.prometheus.exporters.node.port}"
                ];
              }
            ];
          }
          {
            job_name = "snmp";
            static_configs = [
              {
                targets = [ "10.0.50.11" ];
              }
            ];
            metrics_path = "/snmp";
            params = {
              auth = [ "synology" ];
              module = [ "synology" ];
            };
            relabel_configs = [
              {
                source_labels = [ "__address__" ];
                target_label = "__param_target";
              }
              {
                source_labels = [ "__param_target" ];
                target_label = "instance";
              }
              {
                target_label = "__address__";
                replacement = "127.0.0.1:${builtins.toString config.services.prometheus.exporters.snmp.port}";
              }
            ];
          }
          {
            job_name = "smartctl";
            static_configs = [
              {
                targets = [
                  "127.0.0.1:${builtins.toString config.services.prometheus.exporters.smartctl.port}"
                ];
              }
            ];
          }
        ];
      };

      thermald.enable = true;
    };

    infra = {
      audiobookshelf = {
        enable = true;
        inherit hostDomain;
        subdomain = "audiobookshelf";
        booksDir = "${mediaDir}/ebooks";
      };

      authelia = {
        enable = true;
        inherit hostDomain;
        subdomain = "auth";
      };

      forgejo = {
        enable = true;
        inherit hostDomain;
        subdomain = "forgejo";
      };

      healthchecks.enable = true;

      homepage = {
        enable = true;
        inherit hostDomain;

        groups = [
          {
            name = "Management";
            description = "Boring software related to server management";
            services = [
              {
                name = "Grafana";
                description = "Monitor the server for abnormalities";
                inherit (config.infra.monitoring) url;
              }
            ];
          }
          {
            name = "Development";
            description = "Stuff usable for developers";
            services = [
              {
                name = "Forgejo";
                description = "Find home for your code here";
                inherit (config.infra.forgejo) url;
              }
            ];
          }
          {
            name = "Archive";
            description = "Document management";
            services = [
              {
                name = "Readeck";
                description = "Put your pile of bookmarks here and read through them later";
                inherit (config.infra.readeck) url;
              }
              {
                name = "Paperless";
                description = "Archive and tag your documents";
                inherit (config.infra.paperless) url;
              }
            ];
          }
          {
            name = "Media";
            description = "Media stash";
            services = [
              {
                name = "audiobookshelf";
                description = "Read some of our ebooks or listen to audiobooks";
                inherit (config.infra.audiobookshelf) url;
              }
              {
                name = "Navidrome";
                description = "Listen to our extensive music collection";
                inherit (config.infra.navidrome) url;
              }
              {
                name = "Jellyfin";
                description = "Watch films and series in this barely functioning media player";
                inherit (config.infra.jellyfin) url;
              }
            ];
          }
        ];
      };

      jellyfin = {
        enable = true;
        inherit hostDomain;
        subdomain = "jellyfin";
      };

      monitoring = {
        enable = true;
        inherit hostDomain;
        subdomain = "monitoring";
      };

      navidrome = {
        enable = true;
        inherit hostDomain;
        subdomain = "navidrome";

        musicDir = {
          source = "${mediaDir}/music/";
          destination = "/media/music/";
        };
      };

      paperless = {
        enable = true;
        inherit hostDomain;
        subdomain = "paperless";
      };

      readeck = {
        enable = true;
        inherit hostDomain;
        subdomain = "readeck";
      };

      tailscale.enable = true;
    };
  };
}
