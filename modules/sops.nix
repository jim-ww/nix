{ config, ... }: {
  sops.defaultSopsFile = ../secrets.yaml;
  sops.age.keyFile = "/persistent/etc/sops/age/keys.txt";

  sops.secrets = {
    lastfm_password.owner = config.user;
    server-sig.owner = config.user;
    transmission-rpc-addr.owner = config.user;
    transmission-rpc-user.owner = config.user;
    transmission-rpc-pass.owner = config.user;
    ngrok-token.owner = config.user;
    ngrok-url.owner = config.user;
    gh-token = { };
    cloudflare-token = { };
    cloudflare-account-id = { };
    auth-payments-micro-priv-key = { };
    hcloud-token = { };
    oa-server.owner = config.user;
    oa-domains.owner = config.user;
    oa-xmpp-jid.owner = config.user;
    oa-xmpp-passw.owner = config.user;
    oa-readyz-key.owner = config.user; # TODO: check if needed
    oa-db-url = { };
    bookmarks.owner = config.user;
    wallhaven-api-key.owner = config.user;
    xmr-daemon.owner = config.user;
    xmr-wallet.owner = config.user;
    restic-repo-password = { };
    shardic-key.owner = config.user;
    shardic-providers.owner = config.user;
    tailscale-boomer.owner = config.user;
    kage-key.owner = config.user;
    kage-acc.owner = config.user;
    kage-acc-passw.owner = config.user;
    kage-acc1.owner = config.user;
    kage-acc1-passw.owner = config.user;
    kage-acc2-passw.owner = config.user;
    kage-acc3.owner = config.user;
    kage-acc3-passw.owner = config.user;
  };
}
