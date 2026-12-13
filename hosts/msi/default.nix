{ pkgs, ... }:
{
  imports = [
    ./system.nix
    ../../modules/nixos/sddm.nix
    ../../modules/nixos/home-manager.nix
  ];
  services.desktopManager.plasma6.enable = true;
  environment.systemPackages = with pkgs.kdePackages; [
    discover
    kcalc
    kcharselect
    kclock
    kcolorchooser
    kolourpaint
    ksystemlog
    sddm-kcm
    isoimagewriter
    partitionmanager
  ];
  home-manager.users.nixos =
    {
      pkgs,
      inputs,
      ...
    }:
    {
      imports = [
        ../../home/desktop.nix
        inputs.plasma-manager.homeModules.plasma-manager
        inputs.hermes-agent.homeManagerModules.default
      ];

      programs.hermes-agent = {
        enable = true;
        desktop.enable = true;
      };

      services.hermes-agent = {
        enable = true;
        settings = {
          model = {
            default = "qwen3.8-flash-next-coder-iq1_m";
            provider = "strata";
            base_url = "http://127.0.0.1:8080/v1";
          };
          providers.strata = {
            name = "Strata";
            api = "http://127.0.0.1:8080/v1";
            transport = "chat_completions";
            default_model = "qwen3.8-flash-next-coder-iq1_m";
            models."qwen3.8-flash-next-coder-iq1_m" = { };
            discover_models = false;
            context_length = 131072;
          };
          providers.strata-qwen4 = {
            name = "Strata Qwen4";
            api = "http://127.0.0.1:8080/v1";
            transport = "chat_completions";
            default_model = "qwen4-35b-a3b-compact";
            models."qwen4-35b-a3b-compact" = { };
            discover_models = false;
            context_length = 131072;
          };
        };
        environment.HERMES_API_TIMEOUT = "1800";
      };

      home.file.".config/hints/config.json".source =
        (pkgs.formats.json { }).generate "hints-config.json"
          {
            window_system = "plasmashell";
          };

      programs.plasma = {
        enable = true;
        overrideConfig = false;
        hotkeys.commands = {
          hints = {
            name = "Hints";
            key = "Meta+F";
            command = "hints";
          };
          hints-scroll = {
            name = "Hints scroll";
            key = "Meta+Shift+F";
            command = "hints -m scroll";
          };
        };
      };
    };
}
