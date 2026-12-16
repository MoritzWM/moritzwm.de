{ config, lib, pkgs, ... }:
{
  # CrowdSec engine: reads logs, detects attacks, makes ban decisions.
  services.crowdsec = {
    enable = true;
    autoUpdateService = true; # daily `cscli hub update`

    hub.collections = [
      "crowdsecurity/linux"
      "crowdsecurity/sshd"
      "crowdsecurity/traefik"
      "crowdsecurity/base-http-scenarios"
      "crowdsecurity/http-cve"
      "LePresidente/authelia" # authelia-logs parser + authelia-bf brute-force scenario
    ];

    # Allow reading Traefik's access log (owned by the traefik group).
    extraGroups = [ "traefik" ];
    readOnlyPaths = [ "/var/log/traefik" ];

    settings = {
      # Overriding acquisitions replaces the module default, so sshd is listed again.
      acquisitions = [
        {
          source = "journalctl";
          journalctl_filter = [ "_SYSTEMD_UNIT=sshd.service" ];
          labels.type = "syslog";
        }
        {
          source = "file";
          filenames = [ "/var/log/traefik/access.log" ];
          labels.type = "traefik";
        }
        {
          # Authelia runs in the `authelia` NixOS container; read its journal from
          # the host. Filters are passed straight to journalctl, so --directory works.
          source = "journalctl";
          journalctl_filter = [
            "--directory=/var/lib/nixos-containers/authelia/var/log/journal"
            "_SYSTEMD_UNIT=authelia-main.service"
          ];
          labels.type = "syslog";
        }
      ];

      # Register with the Central API: shares signals and pulls the community blocklist.
      config.api.server.online_client.credentials_path =
        "${config.services.crowdsec.settings.config.config_paths.data_dir}/online_api_credentials.yaml";
    };
  };

  # Bouncer: turns decisions into firewall drops (iptables/ipset, IPv4 + IPv6).
  # Registers itself with the local CrowdSec API automatically.
  services.crowdsec-firewall-bouncer.enable = true;
}
