{ config, lib, ... }:

let
  cfg = config.infra.navidrome;
  domain = "${cfg.subdomain}.${cfg.hostDomain}";

  user = "musicsync";
  group = "musicsync";
in
{
  options.infra.navidrome = {
    enable = lib.mkEnableOption "navidrome";

    hostDomain = lib.mkOption {
      type = lib.types.str;
      description = "Domain of this host";
    };

    subdomain = lib.mkOption {
      type = lib.types.str;
      description = "Subdomain of this service";
    };

    url = lib.mkOption {
      type = lib.types.str;
      description = "URL of this service";
      default = "https://${domain}";
      readOnly = true;
    };

    musicDir = lib.mkOption {
      type = lib.types.submodule {
        options = {
          source = lib.mkOption {
            type = lib.types.path;
            description = "Directory where music is stored";
          };

          destination = lib.mkOption {
            type = lib.types.path;
            description = "Directory where music is periodically rsynced";
          };
        };
      };
    };
  };

  config = lib.mkIf cfg.enable {
    sops.secrets = {
      "navidrome/env" = { };
    };

    services = {
      navidrome = {
        enable = true;
        openFirewall = false;
        environmentFile = config.sops.secrets."navidrome/env".path;

        settings = {
          Address = "unix:/run/navidrome/navidrome.sock";
          MusicFolder = cfg.musicDir.destination;
          AutoImportPlaylists = false;

          EnableArtworkUpload = false;
          EnableCoverAnimation = false;
          EnableGravatar = false;
          EnableInsightsCollector = false;
          EnableSharing = false;
          EnableStarRating = false;
          EnableTranscodingConfig = false;

          # Scan every day at 04:00 to run after sync.
          ScanSchedule = "0 4 * * *";
          EnforceNonRootUser = true;

          "ExtAuth.TrustedSources" = lib.mkIf config.infra.authelia.enable "@";
          "Subsonic.AppendAlbumVersion" = false;
          "Transcoding.MaxConcurrent" = 4;
          "Transcoding.MaxConcurrentPerUser" = 2;
        };
      };

      caddy = {
        enable = true;

        virtualHosts.${domain} = {
          useACMEHost = cfg.hostDomain;
          extraConfig = ''
            # Enable subsonic clients.
            ${lib.optionalString config.infra.authelia.enable "@protected not path /rest/*"}
            ${lib.optionalString config.infra.authelia.enable "import auth @protected"}
            reverse_proxy unix//run/navidrome/navidrome.sock
          '';
        };
      };

      rsync = {
        enable = true;

        jobs.music = {
          inherit user group;
          sources = [ cfg.musicDir.source ];
          inherit (cfg.musicDir) destination;

          settings = {
            archive = true;
            chmod = "D0755,F0644";
            human-readable = true;
            omit-dir-times = true;
            verbose = true;
          };

          timerConfig = {
            # Sync every day at 02:00 to run before scan.
            OnCalendar = "*-*-* 02:00:00";
            Persistent = true;
          };
        };
      };
    };

    users = {
      users = {
        ${user} = {
          inherit group;
          isSystemUser = true;
        };

        ${config.services.caddy.user}.extraGroups = [ config.services.navidrome.group ];
      };
      groups.${group} = { };
    };

    systemd.tmpfiles.settings.music.${cfg.musicDir.destination}.d = {
      inherit user group;
    };
  };
}
