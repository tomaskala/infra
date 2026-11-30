{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.infra.jellyfin;
  domain = "${cfg.subdomain}.${cfg.hostDomain}";
in
{
  options.infra.jellyfin = {
    enable = lib.mkEnableOption "jellyfin";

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
  };

  config = lib.mkIf cfg.enable {
    services = {
      jellyfin = {
        enable = true;
        openFirewall = false;
        forceEncodingConfig = true;

        hardwareAcceleration = {
          enable = true;
          type = "qsv";
          device = "/dev/dri/renderD128";
        };

        transcoding = {
          threadCount = null;
          enableSubtitleExtraction = true;
          enableToneMapping = true;
          enableHardwareEncoding = true;

          hardwareEncodingCodecs.hevc = true;

          hardwareDecodingCodecs = {
            av1 = true;
            vc1 = true;
            vp8 = true;
            vp9 = true;
            h264 = true;
            hevc = true;
            mpeg2 = true;
            hevc10bit = true;
            hevcRExt10bit = true;
            hevcRExt12bit = true;
          };
        };
      };

      caddy = {
        enable = true;

        virtualHosts.${domain} = {
          useACMEHost = cfg.hostDomain;
          extraConfig = ''
            reverse_proxy unix//run/jellyfin/jellyfin.sock
          '';
        };
      };
    };

    systemd.services.jellyfin = {
      serviceConfig.RuntimeDirectory = "jellyfin";

      environment = {
        LIBVA_DRIVER_NAME = "iHD";
        JELLYFIN_kestrel__socket = "true";
        JELLYFIN_kestrel__socketPath = "/run/jellyfin/jellyfin.sock";
        JELLYFIN_kestrel__socketPermissions = "0660";
      };
    };

    users.users.${config.services.caddy.user}.extraGroups = [ config.services.jellyfin.group ];

    hardware.graphics = {
      enable = true;

      extraPackages = with pkgs; [
        intel-media-driver
        libva-vdpau-driver
        intel-compute-runtime
        vpl-gpu-rt
        intel-ocl
      ];
    };
  };
}
