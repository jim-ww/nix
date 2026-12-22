{ pkgs, ... }: {
  stylix.targets.librewolf.profileNames = [ "default" ];

  programs.librewolf = {
    enable = true;
    package = pkgs.wrapFirefox pkgs.librewolf-unwrapped {
      inherit (pkgs.librewolf-unwrapped) extraPrefsFiles extraPoliciesFiles;
      libName = "librewolf";
      cfg.speechSynthesisSupport = false;
    };
    profiles.default = {
      storeId = "1de2ad7b";
      extensions.packages = with pkgs.nur.repos.rycee.firefox-addons; [
        ublock-origin
        keepassxc-browser
        single-file
        darkreader
        decentraleyes
        vim-vixen
        istilldontcareaboutcookies
        yomitan
        # Japanese
        # proton-vpn
        # disabled:
        #ipfs-companion
        # violentmonkey
        # mullvad
        # istilldontcareaboutcookies
        # vimium
        # libredirect
        # privacy-badger
        # proton-vpn
        # youtube-shorts-block
        # re-enable-right-click
        # user-agent-string-switcher
        # localcdn
        # react-devtools
        # reduxdevtools
        # vue-js-devtools
        # unpaywall
        # immersive-translate # proprietary
        # tunnelbear-vpn-firefox # proprietary

        # missing:
        # alpinejs-devtools
        # 10ten-ja-reader
        # new-tab-same-group
        # lighthouse
      ];
      search = {
        force = true;
        default = "shiraberu"; # "ddg";
        engines = {
          "shiraberu" = {
            urls = [
              {
                template = "http://localhost:7777/search";
                params = [
                  {
                    name = "q";
                    value = "{searchTerms}";
                  }
                ];
              }
            ];
            icon = "http://localhost:7777/favicon.svg";
            definedAliases = [ "@sh" ];
          };
          "google".metaData.hidden = true;
          "amazondotcom-us".metaData.hidden = true;
          "bing".metaData.hidden = true;
          "ebay".metaData.hidden = true;
          "wikipedia".metaData.hidden = true; # alias = "@w";
          "Presearch" = {
            urls = [
              {
                template = "https://presearch.com/";
                params = [
                  {
                    name = "q";
                    value = "{searchTerms}";
                  }
                ];
              }
            ];
            definedAliases = [ "@pr" ];
          };
          "Mullvad" = {
            urls = [
              {
                template = "https://leta.mullvad.net/";
                params = [
                  {
                    name = "q";
                    value = "{searchTerms}";
                  }
                ];
              }
            ];
            definedAliases = [ "@mv" ];
          };

          "GitHub" = {
            urls = [
              {
                template = "https://github.com/search";
                params = [
                  {
                    name = "q";
                    value = "{searchTerms}";
                  }
                ];
              }
            ];
            definedAliases = [ "@gh" ];
          };

          "Nix" = {
            urls = [
              {
                template = "https://search.nixos.org/packages";
                params = [
                  {
                    name = "channel";
                    value = "unstable";
                  }
                  {
                    name = "query";
                    value = "{searchTerms}";
                  }
                ];
              }
            ];
            # icon = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg";
            definedAliases = [ "@np" ];
          };
          "Home Manager" = {
            urls = [
              {
                template = "https://home-manager-options.extranix.com/";
                params = [
                  {
                    name = "query";
                    value = "{searchTerms}";
                  }
                  {
                    name = "release";
                    value = "master";
                  }
                ];
              }
            ];
            definedAliases = [ "@hm" ];
          };
          "Nixpkgs Issues" = {
            urls = [
              {
                template = "https://github.com/NixOS/nixpkgs/issues";
                params = [
                  {
                    name = "q";
                    value = "{searchTerms}";
                  }
                ];
              }
            ];
            definedAliases = [ "@ni" ];
          };
          "Python packages" = {
            urls = [
              {
                template = "https://pypi.org/search/";
                params = [
                  {
                    name = "q";
                    value = "{searchTerms}";
                  }
                ];
              }
            ];
          };
          "AI Chat" = {
            urls = [
              {
                template = "https://duckduckgo.com/?q=!chat+{searchTerms}";
              }
            ];
            definedAliases = [ "@ai" ];
          };
        };
      };
      #userChrome = "";
      #userContent = "";
    };
    settings = {
      "webgl.disabled" = false;
      "dom.webgpu.enabled" = true;
      "privacy.resistFingerprinting" = false;
      # "privacy.resistFingerprinting.letterboxing" = false;
      "dom.security.https_only_mode" = false;
      "fission.autostart" = true;
      "media.peerconnection.enabled" = false;
      "network.IDN_show_punycode" = true;
      "image.jxl.enabled" = true;

      "layout.css.prefers-color-scheme.content-override" = 0; # Dark mode

      "privacy.clearOnShutdown.history" = false;
      "privacy.clearOnShutdown.cookies" = false;
      "privacy.clearOnShutdown.openWindows" = false;
      "privacy.clearOnShutdown.sessions" = false;
      "privacy.clearOnShutdown.downloads" = false;
      "privacy.clearOnShutdown.formdata" = true;
      "privacy.clearOnShutdown_v2.formdata" = true;
      "privacy.sanitize.sanitizeOnShutdown" = false;
      "privacy.clearOnShutdown_v2.cookiesAndStorage" = false;
      "privacy.clearOnShutdown_v2.cache" = false;
      "privacy.clearSiteData.formdata" = true;

      "network.cookie.lifetimePolicy" = 0;
      "browser.startup.page" = 3;
      "browser.aboutwelcome.enabled" = false;
      "browser.discovery.enabled" = false;
      "browser.aboutConfig.showWarning" = false;

      # Firefox Sync
      "identity.fxaccounts.enabled" = false;
      "signon.rememberSignons" = false;
      "extensions.formautofill.addresses.enabled" = false;
      "extensions.formautofill.creditCards.enabled" = false;

      "browser.bookmarks.addedImportButton" = false;
      "browser.bookmarks.showMobileBookmarks" = true;

      "browser.download.useDownloadDir" = true;
      # "browser.download.dir" = config.xdg.userDirs.download;
      "browser.download.always_ask_before_handling_new_types" = false;

      "browser.fullscreen.autohide" = false;
      "browser.toolbars.bookmarks.visibility" = "never"; # "always";
      "browser.quitShortcut.disabled" = true;

      "ui.use_activity_cursor" = true;
      "findbar.highlightAll" = true;

      # Don't allow websites to prevent use of right-click, clipboard
      "dom.event.contextmenu.enabled" = true;
      "dom.event.clipboardevents.enabled" = true;

      "browser.ctrlTab.sortByRecentlyUsed" = false;

      # new tab page, shortcuts
      "browser.newtabpage.enabled" = false;
      "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;

      "sidebar.revamp" = true;
      "sidebar.verticalTabs" = true;
      "sidebar.main.tools" = ""; # "aichat,history";
      "sidebar.visibility" = "expand-on-hover"; # "always-show"; #"hide-sidebar";
      "sidebar.expandOnHover" = true;
      "sidebar.animation.enabled" = false;
      "sidebar.animation.expand-on-hover.delay-duration-ms" = 0; # def: 200
      "sidebar.animation.expand-on-hover.duration-ms" = 0; # ? def: 400
      "browser.engagement.sidebar-button.has-used" = true; # ???
      "sidebar.new-sidebar.has-used" = true;
      "browser.toolbarbuttons.introduced.sidebar-button" = true; # ???
      "sidebar.verticalTabs.dragToPinPromo.dismissed" = true;
      #"sidebar.backupState" = ''{"command":"","panelOpen":false,"panelWidth":215,"launcherWidth":0,"expandedLauncherWidth":139,"launcherExpanded":false,"launcherVisible":false}'';

      "svg.context-properties.content.enabled" = true; # for simple tab groups extension to use dark mode

      # Scroll speed
      "mousewheel.min_line_scroll_amount" = 30; # def 5

      # Translations
      "browser.translations.enable" = true;
      "browser.translations.automaticallyPopup" = true;
      "browser.translations.mostRecentTargetLanguages" = "en";
      "browser.translations.neverTranslateLanguages" = "ru";
      "browser.translations.alwaysTranslateLanguages" = "ja";
      "browser.translations.newSettingsUI.enable" = true;

      # "browser.newtabpage.activity-stream.feeds.topsites" = false; # disable shortcuts at all
      #"browser.newtabpage.blocked" =
      # "{\"eV8/WsSLxHadrTL1gAxhug==\":1,\"T9nJot5PurhJSy8n038xGA==\":1,\"gLv0ja2RYVgxKdp0I5qwvA==\":1,\"4gPpjkxgZzXPVtuEoAL9Ig==\":1}"; # disable only wiki, twitter, facebook, etc

      /*
        "browser.uiCustomization.state" =
        "{\"placements\":{\"widget-overflow-fixed-list\":[],\"unified-extensions-area\":[\"idcac-pub_guus_ninja-browser-action\",\"_a6c4a591-f1b2-4f03-b3ff-767e5bedf4e7_-browser-action\",\"_b86e4813-687a-43e6-ab65-0bde4ab75758_-browser-action\"],\"nav-bar\":[\"back-button\",\"forward-button\",\"stop-reload-button\",\"customizableui-special-spring1\",\"vertical-spacer\",\"urlbar-container\",\"customizableui-special-spring2\",\"save-to-pocket-button\",\"downloads-button\",\"fxa-toolbar-menu-button\",\"unified-extensions-button\",\"_278b0ae0-da9d-4cc6-be81-5aa7f3202672_-browser-action\",\"ublock0_raymondhill_net-browser-action\",\"jid1-mnnxcxisbpnsxq_jetpack-browser-action\",\"keepassxc-browser_keepassxc_org-browser-action\",\"addon_darkreader_org-browser-action\"],\"toolbar-menubar\":[\"menubar-items\"],\"TabsToolbar\":[\"firefox-view-button\",\"tabbrowser-tabs\",\"new-tab-button\",\"alltabs-button\"],\"vertical-tabs\":[],\"PersonalToolbar\":[\"import-button\",\"personal-bookmarks\"]},\"seen\":[\"developer-button\",\"_278b0ae0-da9d-4cc6-be81-5aa7f3202672_-browser-action\",\"idcac-pub_guus_ninja-browser-action\",\"addon_darkreader_org-browser-action\",\"ublock0_raymondhill_net-browser-action\",\"keepassxc-browser_keepassxc_org-browser-action\",\"_a6c4a591-f1b2-4f03-b3ff-767e5bedf4e7_-browser-action\",\"jid1-mnnxcxisbpnsxq_jetpack-browser-action\",\"_b86e4813-687a-43e6-ab65-0bde4ab75758_-browser-action\"],\"dirtyAreaCache\":[\"nav-bar\",\"vertical-tabs\",\"unified-extensions-area\",\"PersonalToolbar\"],\"currentVersion\":21,\"newElementCount\":2}";
      */
      # Theme
      # "browser.display.background_color" = config.lib.stylix.colors.base01;
      # "browser.display.foreground_color" = config.lib.stylix.colors.base04;
      # "browser.display.use_system_colors" = true;
    };
    #nativeMessagingHosts = [];
    # policies = {};
  };
}
