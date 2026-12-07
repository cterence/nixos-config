{
  inputs,
  self,
  lib,
  ...
}:
{
  flake-file.inputs = {
    sofka = {
      url = "github:nklmilojevic/sofka";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };
    tailcat = {
      url = "github:tailscale/tailcat";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  flake.aspects.cli-tools = {
    generic =
      { pkgs, ... }:
      {
        environment.systemPackages = [
          # upstream TestLocalDERPMode is flaky (timeout waiting for addr file)
          (inputs.tailcat.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs {
            doCheck = false;
          })
        ]
        ++ (
          with pkgs;
          [
            curl
            dig
            file
            gcc
            git
            gnumake
            killall
            lsof
            nano
            net-tools
            nix-output-monitor
            openssl
            ripgrep
            tcpdump
            tmux
            tree
            usbutils
            vim
            wget
            whois
            yt-dlp
          ]
          ++ lib.optional pkgs.stdenv.hostPlatform.isLinux ghostty.terminfo
        );
      };

    nixos =
      { pkgs, ... }:
      {
        imports = [
          self.modules.generic.cli-tools
        ];

        environment.systemPackages = with pkgs; [
          cryptsetup
          dmidecode
          efibootmgr
          exfatprogs
          gptfdisk
          libva-utils
          lm_sensors
          mlocate
          nftables
          nvtop
          parted
          pciutils
        ];

        programs.nh = {
          enable = true;
          clean = {
            enable = true;
            extraArgs = "--keep-since 4d --keep 3";
          };
        };
      };

    darwin = {
      imports = [
        self.modules.generic.cli-tools
      ];
    };

    homeManager =
      {
        pkgs,
        config,
        ...
      }:
      {
        sops = {
          secrets = {
            garage-terraform-states-access-key = {
              mode = "0440";
              sopsFile = "${inputs.secrets}/shared.yaml";
            };
            garage-terraform-states-secret-key = {
              mode = "0440";
              sopsFile = "${inputs.secrets}/shared.yaml";
            };
          };
          # credential_process JSON; placeholders must stay quote-free
          templates.garage-terraform-states-credentials.content = ''
            {"Version":1,"AccessKeyId":"${config.sops.placeholder.garage-terraform-states-access-key}","SecretAccessKey":"${config.sops.placeholder.garage-terraform-states-secret-key}"}
          '';
        };

        home = {
          packages =
            with pkgs;
            [
              age
              argocd
              bat
              btop
              cilium-cli
              cmctl
              comma
              docker-buildx
              dust
              entr
              eza
              f3
              fastfetch
              fd
              ffmpeg
              gh-dash
              golangci-lint
              google-cloud-sdk
              go-tools
              gopls
              glab
              gum
              gws
              hubble
              htop
              ipcalc
              jq
              jqp
              kind
              kopia
              krew
              kubectl
              kubernetes-helm
              manix
              nil
              nix-init
              nix-inspect
              nix-prefetch
              nix-update
              nixd
              nixfmt
              nmap
              nurl
              p7zip
              postgresql
              pv-migrate
              qrencode
              rclone
              skopeo
              socat
              sops
              tenv
              tfautomv
              tig
              unzip
              velero
              wireguard-tools
              yq-go
              zip
            ]
            ++ lib.optional pkgs.stdenv.hostPlatform.isLinux garage_2
            ++ lib.optional pkgs.stdenv.hostPlatform.isDarwin mole-cleaner
            ++ [ inputs.sofka.packages.${pkgs.stdenv.hostPlatform.system}.default ];
        };

        programs = {
          awscli = {
            enable = true;
            # .aws/config file
            settings = {
              "default" = {
                output = "json";
              };
              "profile default" = {
                region = "eu-west-3";
                sso_region = "eu-west-3";
                sso_start_url = "https://terencech.awsapps.com/start";
                sso_account_name = "terence";
                sso_account_id = "964066691632";
                sso_role_name = "AdministratorAccess";
              };
              "profile garage-terraform-states" = {
                region = "us-east-1";
                endpoint_url = "http://garage.snow-delta.ts.net:3900";
                credential_process = "${pkgs.coreutils}/bin/cat ${config.sops.templates.garage-terraform-states-credentials.path}";
              };
            };
          };

          k9s = {
            enable = true;
            aliases = {
              aliases = {
                dp = "deployments";
                sec = "v1/secrets";
                jo = "jobs";
                cr = "clusterroles";
                crb = "clusterrolebindings";
                ro = "roles";
                rb = "rolebindings";
                np = "networkpolicies";
              };
            };
            settings = {
              k9s = {
                liveViewAutoRefresh = false;
                refreshRate = 2;
                maxConnRetry = 5;
                readOnly = false;
                noExitOnCtrlC = false;
                ui = {
                  enableMouse = false;
                  headless = true;
                  logoless = true;
                  crumbsless = false;
                  reactive = false;
                  noIcons = false;
                };
                skipLatestRevCheck = true;
                disablePodCounting = false;
                shellPod = {
                  image = "busybox";
                  namespace = "default";
                  limits = {
                    cpu = "100m";
                    memory = "100Mi";
                  };
                  tty = true;
                };
                imageScans = {
                  enable = false;
                  exclusions = {
                    namespaces = [ ];
                    labels = { };
                  };
                };
                logger = {
                  tail = 100;
                  buffer = 5000;
                  sinceSeconds = 300;
                  fullScreen = false;
                  textWrap = true;
                  showTime = false;
                };
                thresholds = {
                  cpu = {
                    critical = 90;
                    warn = 70;
                  };
                  memory = {
                    critical = 90;
                    warn = 70;
                  };
                };
              };
            };
          };

          nh = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
            enable = true;
          };
        };

        home.file = {
          k9s-plugins-darwin = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
            target = "${config.home.homeDirectory}/Library/Application Support/k9s/plugins.yaml";
            source = "${inputs.dotfiles}/k9s-plugins.yaml";
          };
          k9s-plugins-linux = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
            target = "${config.home.homeDirectory}/.config/k9s/plugins.yaml";
            source = "${inputs.dotfiles}/k9s-plugins.yaml";
          };
          sofka-k9s-plugins = {
            target = "${config.home.homeDirectory}/.config/sofka/conf.d/00-k9s.yaml";
            source = "${inputs.dotfiles}/sofka/00-k9s.yaml";
          };
          skopeo-config = {
            target = "${config.home.homeDirectory}/.config/containers/policy.json";
            source = "${inputs.dotfiles}/skopeo-policy.json";
          };
          gh-dash-config = {
            target = "${config.home.homeDirectory}/.config/gh-dash/config.yml";
            source = "${inputs.dotfiles}/gh-dash/config.yml";
          };
        };
      };
  };
}
