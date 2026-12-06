# macOS preferences, ported from the old run_onchange_darwin-macos-settings.sh.
# Left out on purpose because the MDM profile owns them: sleep and display sleep
# timers, screen lock password, firewall, software updates.
# Also left out: TextEdit and QuickTime settings. Those apps are sandboxed and
# macOS blocks writing into their containers without Full Disk Access, which
# isn't worth granting for this. Set them once by hand in each app.
{ ... }:
{
  system.startup.chime = false;

  system.defaults = {
    NSGlobalDomain = {
      NSTableViewDefaultSizeMode = 2;
      AppleShowScrollBars = "Always";
      NSWindowResizeTime = 0.001;
      NSNavPanelExpandedStateForSaveMode = true;
      NSNavPanelExpandedStateForSaveMode2 = true;
      PMPrintingExpandedStateForPrint = true;
      PMPrintingExpandedStateForPrint2 = true;
      NSDocumentSaveNewDocumentsToCloud = false;
      NSTextShowsControlCharacters = true;
      NSDisableAutomaticTermination = true;

      # No autocorrect or smart punctuation
      NSAutomaticCapitalizationEnabled = false;
      NSAutomaticDashSubstitutionEnabled = false;
      NSAutomaticPeriodSubstitutionEnabled = false;
      NSAutomaticQuoteSubstitutionEnabled = false;
      NSAutomaticSpellingCorrectionEnabled = false;

      # Input
      "com.apple.mouse.tapBehavior" = 1;
      "com.apple.swipescrolldirection" = false;
      AppleKeyboardUIMode = 3;
      ApplePressAndHoldEnabled = false;
      KeyRepeat = 1;
      InitialKeyRepeat = 10;

      AppleMeasurementUnits = "Centimeters";
      AppleMetricUnits = 1;
      AppleShowAllExtensions = true;

      "com.apple.springing.enabled" = true;
      "com.apple.springing.delay" = 0.0;
    };

    # No "downloaded from the internet" prompt
    LaunchServices.LSQuarantine = false;

    trackpad.Clicking = true;

    screencapture = {
      location = "~/Desktop";
      type = "png";
      disable-shadow = true;
    };

    finder = {
      QuitMenuItem = true;
      NewWindowTarget = "Desktop";
      ShowExternalHardDrivesOnDesktop = true;
      ShowMountedServersOnDesktop = true;
      ShowRemovableMediaOnDesktop = true;
      ShowStatusBar = true;
      ShowPathbar = true;
      _FXShowPosixPathInTitle = true;
      _FXSortFoldersFirst = true;
      FXDefaultSearchScope = "SCcf";
      FXEnableExtensionChangeWarning = false;
      FXPreferredViewStyle = "Nlsv";
    };

    dock = {
      mouse-over-hilite-stack = true;
      tilesize = 48;
      mineffect = "scale";
      minimize-to-application = true;
      enable-spring-load-actions-on-all-items = true;
      expose-animation-duration = 0.1;
      expose-group-apps = false;
      mru-spaces = false;
      autohide-delay = 0.0;
      autohide = true;
      showhidden = true;
      show-recents = false;
    };

    ActivityMonitor = {
      OpenMainWindow = true;
      IconType = 5;
      ShowCategory = 100; # all processes
      SortColumn = "CPUUsage";
      SortDirection = 0;
    };

    # Anything without a typed nix-darwin option
    CustomUserPreferences = {
      NSGlobalDomain = {
        AppleLanguages = [
          "en"
          "pl"
          "de"
        ];
        AppleLocale = "de_DE";
      };
      "com.apple.print.PrintingPrefs"."Quit When Finished" = true;
      "com.apple.finder" = {
        DisableAllAnimations = true;
        NewWindowTargetPath = "file:///Users/xxczaki/Desktop/";
        WarnOnEmptyTrash = false;
        OpenWindowForNewRemovableDisk = true;
        FXInfoPanesExpanded = {
          General = true;
          OpenWith = true;
          Privileges = true;
        };
      };
      "com.apple.desktopservices" = {
        DSDontWriteNetworkStores = true;
        DSDontWriteUSBStores = true;
      };
      "com.apple.frameworks.diskimages" = {
        skip-verify = true;
        skip-verify-locked = true;
        skip-verify-remote = true;
        auto-open-ro-root = true;
        auto-open-rw-root = true;
      };
      "com.apple.TimeMachine".DoNotOfferNewDisksForBackup = true;
      "com.apple.DiskUtility".advanced-image-options = true;
      "com.apple.ImageCapture".disableHotPlug = true;
      "com.google.Chrome" = {
        AppleEnableSwipeNavigateWithScrolls = false;
        AppleEnableMouseSwipeNavigateWithScrolls = false;
        DisablePrintPreview = true;
        PMPrintingExpandedStateForPrint2 = true;
      };
    };

    CustomSystemPreferences = {
      # Hostname/IP/OS version when clicking the clock on the login window
      "/Library/Preferences/com.apple.loginwindow" = {
        AdminHostInfo = "HostName";
        showInputMenu = true;
      };
      # App Store apps update themselves
      "/Library/Preferences/com.apple.commerce".AutoUpdate = true;
    };
  };

  # Things `defaults` can't express
  system.activationScripts.postActivation.text = ''
    pmset -a lidwake 1
    pmset -a hibernatemode 3
    chflags nohidden /Volumes

    # Desktop icon view: item info on the right, snap to grid, spacing 100, size 80
    finder_plist=/Users/xxczaki/Library/Preferences/com.apple.finder.plist
    for view in DesktopViewSettings FK_StandardViewSettings StandardViewSettings; do
      sudo -u xxczaki /usr/libexec/PlistBuddy -c "Set :$view:IconViewSettings:showItemInfo true" "$finder_plist" 2>/dev/null || true
      sudo -u xxczaki /usr/libexec/PlistBuddy -c "Set :$view:IconViewSettings:arrangeBy grid" "$finder_plist" 2>/dev/null || true
      sudo -u xxczaki /usr/libexec/PlistBuddy -c "Set :$view:IconViewSettings:gridSpacing 100" "$finder_plist" 2>/dev/null || true
      sudo -u xxczaki /usr/libexec/PlistBuddy -c "Set :$view:IconViewSettings:iconSize 80" "$finder_plist" 2>/dev/null || true
    done
    sudo -u xxczaki /usr/libexec/PlistBuddy -c "Set :DesktopViewSettings:IconViewSettings:labelOnBottom false" "$finder_plist" 2>/dev/null || true
  '';
}
