{ config, ... }:
{
  programs.kage = {
    enable = true;
    systemd.enable = true;
    settings = {
      keyring_disabled = true;
      debug = true;
      storage.password_cmd = "cat /run/secrets/kage-key";
      media.attachments_dir = "${config.xdg.configHome}/kage/attachments";
      encryption.gpg_disabled = true;
      # chats.link_previews = true;
    };
    accounts = [
      {
        alias = "main";
        jidFile = "/run/secrets/kage-acc1";
        passwordFile = "/run/secrets/kage-acc1-passw";
      }
      {
        alias = "second";
        jidFile = "/run/secrets/kage-acc";
        passwordFile = "/run/secrets/kage-acc-passw";
      }
      {
        alias = "oa";
        jidFile = "/run/secrets/oa-xmpp-jid";
        passwordFile = "/run/secrets/oa-xmpp-passw";
      }
      {
        alias = "backup";
        jidFile = "/run/secrets/kage-acc3";
        passwordFile = "/run/secrets/kage-acc3-passw";
      }
    ];
  };
}
